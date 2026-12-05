/*
 * Copyright 2026 International Digital Economy Academy
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *     http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */

#if defined(__linux__) && !defined(_GNU_SOURCE)
#define _GNU_SOURCE
#endif

#include <stddef.h>
#include <stdint.h>
#include <string.h>
#include "moonbit.h"

#ifdef _WIN32
#include <winsock2.h>
#include <windows.h>
#include <afunix.h>

#pragma comment(lib, "Ws2_32.lib")

#else
#include <errno.h>
#include <fcntl.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <unistd.h>
#endif

#if !defined(_WIN32) && !defined(__linux__)
static int close_on_exec(int fd) {
  if (fd < 0 || fcntl(fd, F_SETFD, FD_CLOEXEC) == 0)
    return fd;
  int saved_errno = errno;
  close(fd);
  errno = saved_errno;
  return -1;
}
#endif

MOONBIT_FFI_EXPORT
#ifdef _WIN32
HANDLE moonbit_rt_async_make_unix_stream_socket(void) {
  SOCKET sock = WSASocketW(
    AF_UNIX,
    SOCK_STREAM,
    0,
    NULL,
    0,
    WSA_FLAG_OVERLAPPED | WSA_FLAG_NO_HANDLE_INHERIT
  );
  if (sock == INVALID_SOCKET)
    return INVALID_HANDLE_VALUE;
  u_long nonblocking = 1;
  if (ioctlsocket(sock, FIONBIO, &nonblocking) == SOCKET_ERROR) {
    int error = WSAGetLastError();
    closesocket(sock);
    WSASetLastError(error);
    return INVALID_HANDLE_VALUE;
  }
  return (HANDLE)sock;
}
#else
int moonbit_rt_async_make_unix_stream_socket(void) {
#ifdef __linux__
  return socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0);
#else
  return close_on_exec(socket(AF_UNIX, SOCK_STREAM, 0));
#endif
}

MOONBIT_FFI_EXPORT
int moonbit_rt_async_accept_unix_stream(int listener) {
#ifdef __linux__
  return accept4(listener, NULL, NULL, SOCK_CLOEXEC);
#else
  return close_on_exec(accept(listener, NULL, NULL));
#endif
}
#endif

MOONBIT_FFI_EXPORT
int32_t moonbit_rt_async_unix_addr_size(int32_t path_length) {
  struct sockaddr_un addr;
  if (path_length <= 0 || path_length >= (int32_t)sizeof(addr.sun_path))
    return -1;
#ifdef _WIN32
  // Winsock's AF_UNIX provider expects the complete sockaddr_un structure.
  return (int32_t)sizeof(addr);
#else
  return (int32_t)(offsetof(struct sockaddr_un, sun_path) + path_length + 1);
#endif
}

MOONBIT_FFI_EXPORT
int32_t moonbit_rt_async_init_unix_addr(
  moonbit_bytes_t addr_bytes,
  moonbit_bytes_t path_bytes
) {
  int32_t addr_len = Moonbit_array_length(addr_bytes);
  int32_t path_len = Moonbit_array_length(path_bytes);
  int32_t required_len = moonbit_rt_async_unix_addr_size(path_len);
  if (required_len < 0 || addr_len < required_len)
    return -1;
  if (memchr(path_bytes, '\0', path_len) != NULL)
    return -1;

  memset(addr_bytes, 0, addr_len);
  struct sockaddr_un *addr = (struct sockaddr_un*)addr_bytes;
  addr->sun_family = AF_UNIX;
  memcpy(addr->sun_path, path_bytes, path_len);
#if defined(__APPLE__)
  addr->sun_len = (uint8_t)required_len;
#endif
  return 0;
}

#ifdef _WIN32

// A Windows AF_UNIX provider does not expose ConnectEx/AcceptEx. Run the
// standard nonblocking calls on the existing worker pool and poll briefly so
// cancellation can be observed without blocking the event-loop thread.
struct unix_connect_job {
  SOCKET sock;
  moonbit_bytes_t addr;
  volatile LONG cancelled;
};

struct unix_accept_job {
  SOCKET sock;
  SOCKET accepted;
  volatile LONG cancelled;
};

MOONBIT_EXPORT void *moonbit_rt_make_job(
  int32_t size,
  void (*free)(void*),
  int32_t (*worker)(void*, int32_t*),
  int32_t (*cancel_handler)(void*)
);

static int32_t unix_connect_job_cancel(void *payload) {
  struct unix_connect_job *job = (struct unix_connect_job*)payload;
  InterlockedExchange(&job->cancelled, 1);
  return 1;
}

static int32_t unix_accept_job_cancel(void *payload) {
  struct unix_accept_job *job = (struct unix_accept_job*)payload;
  InterlockedExchange(&job->cancelled, 1);
  return 1;
}

static int32_t is_cancelled(volatile LONG *cancelled) {
  return InterlockedCompareExchange(cancelled, 0, 0) != 0;
}

static int32_t wait_socket(
  SOCKET sock,
  int32_t for_write,
  volatile LONG *cancelled,
  int32_t *err_out
) {
  for (;;) {
    if (is_cancelled(cancelled)) {
      *err_out = ERROR_OPERATION_ABORTED;
      return -1;
    }

    fd_set read_set;
    fd_set write_set;
    fd_set except_set;
    FD_ZERO(&read_set);
    FD_ZERO(&write_set);
    FD_ZERO(&except_set);
    if (for_write) {
      FD_SET(sock, &write_set);
      FD_SET(sock, &except_set);
    } else {
      FD_SET(sock, &read_set);
    }
    struct timeval timeout = { 0, 50000 };
    int32_t ready = select(
      0,
      for_write ? NULL : &read_set,
      for_write ? &write_set : NULL,
      for_write ? &except_set : NULL,
      &timeout
    );
    if (ready > 0)
      return 0;
    if (ready == 0)
      continue;

    int32_t error = WSAGetLastError();
    if (error == WSAEINTR)
      continue;
    *err_out = error;
    return -1;
  }
}

static int32_t unix_connect_job_worker(void *payload, int32_t *err_out) {
  struct unix_connect_job *job = (struct unix_connect_job*)payload;
  if (is_cancelled(&job->cancelled)) {
    *err_out = ERROR_OPERATION_ABORTED;
    return -1;
  }

  int32_t result = connect(
    job->sock,
    (struct sockaddr*)job->addr,
    Moonbit_array_length(job->addr)
  );
  if (result == 0)
    return 0;

  int32_t error = WSAGetLastError();
  if (error != WSAEWOULDBLOCK && error != WSAEINPROGRESS && error != WSAEALREADY) {
    *err_out = error;
    return -1;
  }
  if (wait_socket(job->sock, 1, &job->cancelled, err_out) < 0)
    return -1;

  int32_t socket_error = 0;
  int32_t error_len = sizeof(socket_error);
  if (
    getsockopt(
      job->sock,
      SOL_SOCKET,
      SO_ERROR,
      (char*)&socket_error,
      &error_len
    ) == SOCKET_ERROR
  ) {
    *err_out = WSAGetLastError();
    return -1;
  }
  if (socket_error != 0) {
    *err_out = socket_error;
    return -1;
  }
  return 0;
}

static int32_t unix_accept_job_worker(void *payload, int32_t *err_out) {
  struct unix_accept_job *job = (struct unix_accept_job*)payload;
  for (;;) {
    if (wait_socket(job->sock, 0, &job->cancelled, err_out) < 0)
      return -1;

    SOCKET accepted = accept(job->sock, NULL, NULL);
    if (accepted != INVALID_SOCKET) {
      if (!SetHandleInformation((HANDLE)accepted, HANDLE_FLAG_INHERIT, 0)) {
        *err_out = GetLastError();
        closesocket(accepted);
        return -1;
      }
      u_long nonblocking = 1;
      if (ioctlsocket(accepted, FIONBIO, &nonblocking) == SOCKET_ERROR) {
        *err_out = WSAGetLastError();
        closesocket(accepted);
        return -1;
      }
      job->accepted = accepted;
      return 0;
    }
    int32_t error = WSAGetLastError();
    if (error == WSAEWOULDBLOCK || error == WSAEINTR)
      continue;
    *err_out = error;
    return -1;
  }
}

static void free_unix_connect_job(void *payload) {
  struct unix_connect_job *job = (struct unix_connect_job*)payload;
  moonbit_decref(job->addr);
}

static void free_unix_accept_job(void *payload) {
  struct unix_accept_job *job = (struct unix_accept_job*)payload;
  if (job->accepted != INVALID_SOCKET)
    closesocket(job->accepted);
}

MOONBIT_FFI_EXPORT
void *moonbit_rt_make_unix_connect_job(HANDLE handle, moonbit_bytes_t addr) {
  struct unix_connect_job *job = (struct unix_connect_job*)moonbit_rt_make_job(
    sizeof(struct unix_connect_job),
    free_unix_connect_job,
    unix_connect_job_worker,
    unix_connect_job_cancel
  );
  job->sock = (SOCKET)handle;
  job->addr = addr;
  job->cancelled = 0;
  return job;
}

MOONBIT_FFI_EXPORT
void *moonbit_rt_make_unix_accept_job(HANDLE handle) {
  struct unix_accept_job *job = (struct unix_accept_job*)moonbit_rt_make_job(
    sizeof(struct unix_accept_job),
    free_unix_accept_job,
    unix_accept_job_worker,
    unix_accept_job_cancel
  );
  job->sock = (SOCKET)handle;
  job->accepted = INVALID_SOCKET;
  job->cancelled = 0;
  return job;
}

MOONBIT_FFI_EXPORT
HANDLE moonbit_rt_take_unix_accept_result(void *payload) {
  struct unix_accept_job *job = (struct unix_accept_job*)payload;
  SOCKET accepted = job->accepted;
  job->accepted = INVALID_SOCKET;
  return (HANDLE)accepted;
}

#endif
