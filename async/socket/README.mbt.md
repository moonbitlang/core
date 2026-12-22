# Local stream sockets (`@moonbitlang/core/async/socket`)

`UnixListener` and `UnixStream` provide pathname AF_UNIX stream sockets through
the same event loop and `@io.BinaryReader` / `@io.BinaryWriter` interfaces as
the TCP types. They are intended for local IPC such as daemon control sockets,
service activation, and communication with local databases or supervisors.

The API is available on native Linux and macOS. Windows support uses Winsock
AF_UNIX and requires Windows 10 version 1803 or later; paths are UTF-8 Windows
filesystem paths. WebAssembly and JavaScript targets do not expose this API.

The current API supports pathname stream sockets. It does not support abstract
addresses, datagram or sequenced-packet sockets, `socketpair`, ancillary data,
or passing file descriptors. Closing a listener leaves its filesystem entry in
place, so remove stale socket paths explicitly before rebinding them.

To try the API from a checkout, run:

```bash
moon test async/socket --target native --filter 'Unix stream*'
```

The tests bind an endpoint in a temporary directory, cancel a pending accept,
and exchange bytes between a client and a server on the same listener.
