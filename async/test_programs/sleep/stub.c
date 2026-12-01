/*
 * Copyright 2025 International Digital Economy Academy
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

#include <stdint.h>
#include <stdio.h>
#include <moonbit.h>

static int32_t swallow_cancel_signal = 0;

static int32_t use_stderr = 0;

static int32_t report_signal = 0;

MOONBIT_FFI_EXPORT
void set_use_stderr() {
  use_stderr = 1;
}

MOONBIT_FFI_EXPORT
void set_swallow_cancel_signal() {
  swallow_cancel_signal = 1;
}

MOONBIT_FFI_EXPORT
void set_report_signal() {
  report_signal = 1;
}

#ifdef _WIN32

#include <windows.h>

BOOL WINAPI handler(DWORD ctrl_type) {
  FILE *output = use_stderr ? stderr : stdout;
  if (report_signal) {
    switch (ctrl_type) {
      case CTRL_BREAK_EVENT:
        fprintf(output, "SIGBREAK\n");
        break;
      case CTRL_C_EVENT:
        fprintf(output, "SIGINT\n");
        break;
      case CTRL_CLOSE_EVENT:
        fprintf(output, "SIGHUP\n");
        break;
      default:
        fprintf(output, "UNKNOWN\n");
        break;
    }
    fflush(output);
    if (!swallow_cancel_signal)
      ExitProcess(0);
    return TRUE;
  }
  switch (ctrl_type) {
    case CTRL_BREAK_EVENT:
      fprintf(output, "received termination signal\n");
      fflush(output);
      if (!swallow_cancel_signal)
        ExitProcess(1);
      break;
    default:
      fprintf(output, "received other signal\n");
      fflush(output);
      break;
  }
  return TRUE;
}

MOONBIT_FFI_EXPORT
void register_termination_handler() {
  SetConsoleCtrlHandler(&handler, TRUE);
}

#else

#include <signal.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

void handler(int s) {
  if (report_signal) {
    const char *msg = "UNKNOWN\n";
    switch (s) {
      case SIGINT:
        msg = "SIGINT\n";
        break;
      case SIGTERM:
        msg = "SIGTERM\n";
        break;
      case SIGHUP:
        msg = "SIGHUP\n";
        break;
    }
    int fd = use_stderr ? STDERR_FILENO : STDOUT_FILENO;
    ssize_t unused = write(fd, msg, strlen(msg));
    (void)unused;
    if (!swallow_cancel_signal)
      _exit(0);
    return;
  }
  FILE *output = use_stderr ? stderr : stdout;
  switch (s) {
    case SIGTERM:
      fprintf(output, "received termination signal\n");
      fflush(output);
      if (!swallow_cancel_signal)
        exit(1);
      break;
    default:
      fprintf(output, "received other signal\n");
      fflush(output);
      break;
  }
}

void register_termination_handler() {
  signal(SIGTERM, &handler);
  signal(SIGINT, &handler);
  if (report_signal) {
    signal(SIGHUP, &handler);
  }
}

#endif
