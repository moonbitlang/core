// Copyright 2026 International Digital Economy Academy
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

///|
#cfg(target="native")
async fn build_ttyd_command() -> Array[String] {
  [@test_util.build_test_program("ttyd")]
}

///|
#cfg(target="wasm")
async fn find_moonrun() -> String {
  if @env.get_env_var("MOONRUN_OVERRIDE") is Some(path) && !path.is_empty() {
    return path
  }
  let (exe, sep, path_sep) = if @async.platform is Windows {
    ("moonrun.exe", "\\", ";")
  } else {
    ("moonrun", "/", ":")
  }
  if @env.get_env_var("MOON_HOME") is Some(home) && !home.is_empty() {
    let candidate = "\{home}\{sep}bin\{sep}\{exe}"
    if @fs.exists(candidate) {
      return candidate
    }
  }
  if @env.get_env_var("PATH") is Some(path_env) {
    for dir in path_env.split(path_sep) {
      if dir.is_empty() {
        continue
      }
      let candidate = "\{dir}\{sep}\{exe}"
      if @fs.exists(candidate) {
        return candidate
      }
    }
  }
  fail("could not locate moonrun; set MOONRUN_OVERRIDE or add moonrun to PATH")
}

///|
#cfg(target="wasm")
async fn build_ttyd_command() -> Array[String] {
  [find_moonrun(), @test_util.build_wasm_test_program("ttyd")]
}

///|
/// `pty` and `ttyd` from `async/test_programs`: each test runs `ttyd` on its
/// own controlling terminal, created by `pty`.
let programs : @async.Lazy[(String, Array[String])] = Lazy() <| () => {
  let pty = @test_util.build_test_program("pty")
  (pty, build_ttyd_command())
}

///|
/// A terminal created by `pty`, see `async/test_programs/pty`.
priv struct Pty(@process.Process)

///|
/// Wait for the `ok` line that `pty` reports on stderr.
async fn Pty::expect_ok(self : Pty) -> Unit {
  guard self.0.stderr.read_until(b"\n") is Some(line) else {
    fail("pty exited: \{@utf8.decode_lossy(self.0.stderr.read_all())}")
  }
  guard line is b"ok" else { fail("pty failed: \{@utf8.decode_lossy(line)}") }
}

///|
/// Wait for the program to exit and return its exit code.
async fn Pty::wait(self : Pty) -> Int32 {
  let process = self.0
  guard process.wait() is 0 else {
    fail("pty failed: \{@utf8.decode_lossy(process.stderr.read_all())}")
  }
  let output = @utf8.decode_lossy(process.stderr.read_all())
  guard output.strip_suffix("\n") is Some(line) &&
    line.strip_prefix("exit ") is Some(code) else {
    fail("pty failed: \{output}")
  }
  @string.parse_int(code)
}

///|
/// Type `bytes` into the terminal.
async fn Pty::write(self : Pty, bytes : Bytes) -> Unit {
  self.0.stdin.write(@utf8.encode("input \{@base64.encode(bytes)}\n"))
}

///|
/// Resize the terminal.
async fn Pty::resize(self : Pty, rows : Int32, cols : Int32) -> Unit {
  self.0.stdin.write(@utf8.encode("resize \{rows} \{cols}\n"))
  self.expect_ok()
}

///|
/// Read the terminal output available, or `None` once the terminal closes.
async fn Pty::read_some(self : Pty) -> Bytes? {
  self.0.stdout.read()
}

///|
/// Read exactly `len` bytes of terminal output.
async fn Pty::read_exactly(self : Pty, len : Int32) -> Bytes {
  self.0.stdout.read_exactly(len)
}

///|
/// A running ttyd. See `main`.
priv struct Ttyd {
  pty : Pty
  rpc : @socket.Tcp
  mut next_id : Int32
}

///|
async fn Ttyd::call(self : Ttyd, name : String, params~ : Json) -> Json {
  let id = self.next_id
  self.next_id += 1
  let request : Json = {
    "jsonrpc": "2.0",
    "id": id,
    "method": name,
    "params": params,
  }
  self.rpc.write(@utf8.encode("\{request.stringify()}\n"))
  guard self.rpc.read_until(b"\n") is Some(line) else {
    fail("ttyd closed the connection")
  }
  match @json.parse(@utf8.decode_lossy(line)) {
    { "id": Number(response_id, ..), "result": result, .. } if response_id ==
      id.to_double() => result
    response => fail("`\{name}` failed: \{response.stringify()}")
  }
}

///|
async fn Ttyd::enter_raw_mode(self : Ttyd, translate_newline? : Bool) -> Unit {
  let params : Json = match translate_newline {
    None => {}
    Some(translate_newline) => { "translate_newline": Json(translate_newline) }
  }
  self.call("enter_raw_mode", params~) |> ignore()
}

///|
async fn Ttyd::set_echo(self : Ttyd, enabled : Bool) -> Bool {
  guard self.call("set_echo", params={ "enabled": Json(enabled) })
    is (True | False as was_enabled) else {
    fail("unexpected `set_echo` result")
  }
  was_enabled is True
}

///|
/// `@tty.Tty::size` in `ttyd`.
async fn Ttyd::size(self : Ttyd) -> (Int32, Int32) {
  guard self.call("size", params={}) is [Number(rows, ..), Number(cols, ..)] else {
    fail("unexpected `size` result")
  }
  (rows.to_int(), cols.to_int())
}

///|
/// `Tty::read` in `ttyd`, or `read_into` a `max_len`-byte
/// buffer. Raise `Resized` when `wait_resize` reports a resize.
///
/// With `timeout`, the read is cancelled inside `ttyd` after `timeout`
/// milliseconds and `Timeout` is raised. The timeout must not be applied
/// here with `@async.with_timeout`: cancelling the call would leave the
/// late response on the connection, to be taken by the next call.
async fn Ttyd::read(self : Ttyd, max_len? : Int32, timeout? : Int32) -> Bytes? {
  let params : Map[String, Json] = Map([])
  if max_len is Some(max_len) {
    params["max_len"] = Json(max_len)
  }
  if timeout is Some(timeout) {
    params["timeout"] = Json(timeout)
  }
  read_result("read", self.call("read", params=Json(params)))
}

///|
/// `Tty::read_exactly` on the terminal.
async fn Ttyd::read_exactly(self : Ttyd, len : Int32) -> Bytes {
  let result = self.call("read_exactly", params={ "len": len })
  guard read_result("read_exactly", result) is Some(bytes) else {
    fail("unexpected EOF from `read_exactly`")
  }
  bytes
}

///|
fn read_result(name : String, result : Json) -> Bytes? raise {
  match result {
    { "type": "input", "bytes": String(bytes), .. } =>
      Some(@base64.decode(bytes))
    { "type": "resize", .. } => raise Resized
    { "type": "eof", .. } => None
    { "type": "timeout", .. } => raise Timeout
    _ => fail("unexpected `\{name}` result: \{result.stringify()}")
  }
}

///|
/// Raised by `Ttyd::read` when its `timeout` expires.
#derive(Debug)
priv suberror Timeout

///|
/// Raised by the reads of `Ttyd` for the `Resize` event.
#derive(Debug)
priv suberror Resized

///|
/// Run the read `f`, which should raise `Resized`.
async fn expect_resize(f : async () -> Unit) -> Unit {
  try f() catch {
    Resized => ()
    error => raise error
  } noraise {
    _ => fail("expect the read to raise Resized")
  }
}

///|
/// Read with `timeout`, which should expire.
async fn expect_read_to_timeout(ttyd : Ttyd, timeout~ : Int32) -> Unit {
  try ttyd.read(timeout~) catch {
    Timeout => ()
    error => raise error
  } noraise {
    bytes => fail("expect read to timeout, got: \{@debug.Repr(bytes)}")
  }
}

///|
/// `@io.Writer::write` on the `@tty.Tty` in `ttyd`.
async fn Ttyd::write(self : Ttyd, bytes : Bytes) -> Unit {
  self.call("write", params={ "bytes": @base64.encode(bytes) }) |> ignore
}

///|
async fn Ttyd::send_input(self : Ttyd, bytes : Bytes) -> Unit {
  self.pty.write(bytes)
}

///|
async fn Ttyd::resize(self : Ttyd, rows : Int32, cols : Int32) -> Unit {
  self.pty.resize(rows, cols)
}

///|
/// ConPTY emits screen initialization and cursor controls. Discard output until
/// quiet before testing whether new input echoes; do not mistake setup for echo.
async fn Ttyd::drain_output(self : Ttyd) -> Unit {
  while @async.with_timeout_opt(100, () => self.pty.read_some())
        is Some(Some(_)) {
    ()
  }
}

///|
/// ConPTY renders a screen instead of preserving the original output bytes.
/// Text may be split across reads, so accumulate until the expected text appears.
async fn Ttyd::expect_output_text(self : Ttyd, expected : String) -> Unit {
  let output = @buffer.Buffer()
  while !@utf8.decode_lossy(output.to_bytes()).contains(expected) {
    guard self.pty.read_some() is Some(bytes) else {
      fail(
        "terminal closed before displaying \{expected}: \{@utf8.decode_lossy(output.to_bytes())}",
      )
    }
    output.write_bytesview(bytes)
  }
}

///|
async fn with_ttyd(f : async (Ttyd) -> Unit, exit_with~ : Int32 = 0) -> Unit {
  let (pty_path, ttyd_cmd) = programs.wait()
  @async.with_timeout(10000, () => {
    let server = @socket.TcpServer(@socket.Addr::parse("127.0.0.1:0"))
    defer server.close()
    // If the test fails or times out, cancelling `pty` closes the terminal,
    // which kills `ttyd`.
    @async.with_task_group(group => {
      let process = @process.spawn(
        group,
        pty_path,
        ttyd_cmd,
        extra_env={ "TTYD_PORT": server.local_addr().port.to_string() },
        stdin=FeedFromParent,
        stdout=Collect,
        stderr=Collect,
      )
      defer process.stdin.close()
      defer process.stdout.close()
      defer process.stderr.close()
      let pty = Pty(process)
      pty.expect_ok()
      let rpc = server.accept()
      {
        defer rpc.close()
        f({ pty, rpc, next_id: 0, })
      }
      // Keep draining the output: the last close of a terminal waits for
      // unread output, such as echoed input, so ttyd could not exit otherwise.
      group.spawn_bg(no_wait=true, () => {
        while pty.read_some() is Some(_) {
          ()
        }
      })
      let exit_code = pty.wait()
      guard exit_code == exit_with else {
        fail("ttyd exited with \{exit_code}, expecting \{exit_with}")
      }
    })
  })
}

///|
async test "tty can be resized" {
  with_ttyd() <| ttyd => {
    assert_eq(ttyd.size(), (24, 80))
    ttyd.resize(25, 81)
    assert_eq(ttyd.size(), (25, 81))
  }
}

///|
async test "resize can interrupt a pending read" {
  with_ttyd() <| ttyd => {
    ttyd.enter_raw_mode()
    @async.with_task_group() <| group => {
      group.spawn_bg() <| () => { expect_resize(() => ttyd.read() |> ignore) }
      group.spawn_bg() <| () => {
        @async.sleep(100)
        ttyd.resize(25, 81)
      }
    }
  }
}

///|
async test "cooked mode respects line discipline" {
  with_ttyd() <| ttyd => {
    @async.with_task_group(group => {
      ttyd.send_input(b"hello")
      let reading = group.spawn(() => ttyd.read())
      @async.sleep(200)
      assert_true(reading.try_wait() is None)
      let (enter, line) = if @async.platform is Windows {
        (b", world!\r", b"hello, world!\r\n")
      } else {
        (b", world!\n", b"hello, world!\n")
      }
      ttyd.send_input(enter)
      assert_eq(reading.wait(), Some(line))
    })
  }
}

///|
async test "raw mode delivers input without line buffering" {
  with_ttyd() <| ttyd => {
    ttyd.enter_raw_mode()
    let text = b"\x1b[A"
    ttyd.send_input(text)
    assert_eq(ttyd.read_exactly(text.length()), text)
  }
}

///|
async test "read delivers bytes left by read_exactly first" {
  with_ttyd() <| ttyd => {
    ttyd.enter_raw_mode()
    ttyd.send_input(b"abcdef")
    assert_eq(ttyd.read_exactly(3), b"abc")
    assert_eq(ttyd.read(), Some(b"def"))
  }
}

///|
async test "direct read_exactly completes before reporting resize" {
  with_ttyd() <| ttyd => {
    ttyd.enter_raw_mode()
    ttyd.send_input(b"abc")
    @async.with_task_group() <| group => {
      group.spawn_bg() <| () => { assert_eq(ttyd.read_exactly(6), b"abcdef") }
      group.spawn_bg() <| () => {
        @async.sleep(100)
        ttyd.resize(25, 81)
        ttyd.send_input(b"def")
      }
    }
    expect_resize(() => ttyd.read() |> ignore)
  }
}

///|
async test "resize stays pending until the next wait" {
  with_ttyd() <| ttyd => {
    ttyd.enter_raw_mode()
    ttyd.resize(25, 81)
    expect_resize(() => ttyd.read() |> ignore)
    expect_read_to_timeout(ttyd, timeout=200)
  }
}

///|
async test "cooked mode handles EOF" {
  if @async.platform is Windows {
    return
  }
  with_ttyd() <| ttyd => {
    ttyd.send_input(b"\x04")
    guard ttyd.read() is None else {
      fail("expect read to return None for \\x04 in cooked mode")
    }
  }
}

///|
async test "^C interrupt cooked mode program" {
  let sigint = match @async.platform {
    Windows => -1073741510 // STATUS_CONTROL_C_EXIT (0xC000013A)
    _ => -2 // SIGINT
  }
  with_ttyd(exit_with=sigint) <| ttyd => {
    ttyd.send_input(b"\x03")
    // Wait for `ttyd` to die. Returning right away would close the
    // connection, and `ttyd` could exit normally before `^C` reaches it.
    guard ttyd.rpc.read() is None else {
      fail("expect ttyd to be killed by Ctrl-C")
    }
  }
}

///|
async test "^C does not interrupt raw mode program" {
  with_ttyd() <| ttyd => {
    ttyd.enter_raw_mode()
    ttyd.send_input(b"\x03")
    guard ttyd.read_exactly(1) is b"\x03" else {
      fail("expected to read ^C as \\x03")
    }
  }
}

///|
async test "cooked mode echoes back" {
  with_ttyd() <| ttyd => {
    if @async.platform is Windows {
      ttyd.drain_output()
      @async.with_task_group(group => {
        let reading = group.spawn(() => ttyd.read_exactly(15))
        ttyd.send_input(b"hello, world!\r")
        ttyd.expect_output_text("hello, world!")
        assert_eq(reading.wait(), b"hello, world!\r\n")
      })
    } else {
      ttyd.send_input(b"hello, world!\n")
      assert_eq(ttyd.pty.read_exactly(15), b"hello, world!\r\n")
    }
  }
}

///|
async test "raw mode does not echo back" {
  with_ttyd() <| ttyd => {
    ttyd.enter_raw_mode()
    if @async.platform is Windows {
      ttyd.drain_output()
    }
    let text = b"hello, world!\n"
    ttyd.send_input(text)
    assert_eq(ttyd.read_exactly(text.length()), text)
    let output = @async.with_timeout_opt(200, () => ttyd.pty.read_some())
    if output is Some(output) {
      fail("raw mode echos back something: \{@debug.Repr(output)}")
    }
  }
}

///|
async test "@io.Writer writes bytes as is under raw mode" {
  if @async.platform is Windows {
    return
  }
  with_ttyd() <| ttyd => {
    ttyd.enter_raw_mode()
    let text = b"hello,\nworld!"
    ttyd.write(text)
    guard ttyd.pty.read_exactly(text.length()) == text else {
      fail("@io.Writer fails to write text as is under raw mode")
    }
  }
}

///|
async test "enter_raw_mode(translate_newline=true) translates newlines" {
  with_ttyd() <| ttyd => {
    ttyd.enter_raw_mode(translate_newline=true)
    // Input is still raw: no line buffering.
    let input = b"\x1b[A"
    ttyd.send_input(input)
    assert_eq(ttyd.read_exactly(input.length()), input)
    // Output translates `\n` to `\r\n`.
    ttyd.write(b"hello,\nworld!")
    ttyd.expect_output_text("hello,\r\nworld!")
  }
}

///|
async test "raw mode delivers UTF-8 input" {
  with_ttyd() <| ttyd => {
    ttyd.enter_raw_mode()
    let text = b"\xc3\xa9\xe4\xb8\xad\xf0\x9f\x98\x80"
    ttyd.send_input(text)
    assert_eq(ttyd.read_exactly(text.length()), text)
  }
}

///|
async test "raw mode delivers NUL input from Ctrl+Space" {
  with_ttyd() <| ttyd => {
    ttyd.enter_raw_mode()
    let text = b"\x00a\x00"
    ttyd.send_input(text)
    assert_eq(ttyd.read_exactly(text.length()), text)
  }
}

///|
/// On Windows, the bytes of one character that do not fit the reader's buffer
/// are kept for the next read.
async test "raw mode delivers a character across small reads" {
  with_ttyd() <| ttyd => {
    ttyd.enter_raw_mode()
    let text = b"\xf0\x9f\x98\x80"
    ttyd.send_input(text)
    for byte in text {
      assert_eq(ttyd.read(max_len=1), Some(Bytes::from_array([byte])))
    }
  }
}

///|
/// Queued ASCII and multibyte input must stay within the reader's small output
/// buffer budget (e.g. `max_len=1`, `2`, `3`) without overflowing the Windows
/// console UTF-8 decoder's pending buffer.
async test "raw mode delivers queued ASCII and multibyte input across small reads" {
  with_ttyd() <| ttyd => {
    ttyd.enter_raw_mode()
    let text = b"abcdefghij\xc3\xa9\xe4\xb8\xad\xf0\x9f\x98\x80klmnop"
    for max_len in [1, 2, 3] {
      ttyd.send_input(text)
      @async.sleep(50)
      let collected = @buffer.Buffer()
      while collected.length() < text.length() {
        guard ttyd.read(max_len~) is Some(chunk) else {
          fail("unexpected EOF while reading with max_len=\{max_len}")
        }
        assert_true(chunk.length() > 0 && chunk.length() <= max_len)
        collected.write_bytesview(chunk)
      }
      assert_eq(collected.to_bytes(), text)
    }
  }
}

///|
async test "cancelling a parked read keeps the terminal usable" {
  with_ttyd() <| ttyd => {
    ttyd.enter_raw_mode()
    for input in [b"a", b"b", b"c"] {
      expect_read_to_timeout(ttyd, timeout=100)
      ttyd.send_input(input)
      assert_eq(ttyd.read(), Some(input))
    }
  }
}

///|
/// TODO: skipped on Windows, where cancelling the cooked console read reports
/// end of input instead of a timeout. Cooked reads use the generic console
/// read, not `@tty`'s own code.
async test "a cooked read can be cancelled" {
  if @async.platform is Windows {
    return
  }
  with_ttyd() <| ttyd => {
    ttyd.send_input(b"partial")
    expect_read_to_timeout(ttyd, timeout=100)
  }
}

///|
async test "writer displays UTF-8 text through ConPTY" {
  if !(@async.platform is Windows) {
    return
  }
  with_ttyd() <| ttyd => {
    ttyd.enter_raw_mode()
    ttyd.drain_output()
    ttyd.write(@utf8.encode("héllo 😀"))
    ttyd.expect_output_text("héllo 😀")
  }
}

///|
async test "cooked console preserves Ctrl-Z as input" {
  if !(@async.platform is Windows) {
    return
  }
  with_ttyd() <| ttyd => {
    // ReadConsoleW does not apply the CRT's Ctrl-Z-to-EOF translation.
    ttyd.send_input(b"\x1a\r")
    assert_eq(ttyd.read(), Some(b"\x1a\r\n"))
  }
}

///|
async test "peek then drop consumes only the peeked prefix" {
  with_ttyd() <| ttyd => {
    ttyd.enter_raw_mode()
    ttyd.send_input(b"abcdef")
    json_inspect(ttyd.call("peek_exactly", params={ "len": 3 }), content={
      "type": "input",
      "bytes": "YWJj",
    })
    json_inspect(ttyd.call("drop_exactly", params={ "len": 3 }), content={
      "type": "dropped",
    })
    assert_eq(ttyd.read_exactly(3), b"def")
  }
}

///|
async test "wait_resize reports resize before read_into" {
  with_ttyd() <| ttyd => {
    ttyd.enter_raw_mode()
    ttyd.resize(25, 81)
    expect_resize(() => ttyd.read(max_len=8) |> ignore)
    ttyd.send_input(b"abc")
    assert_eq(ttyd.read(max_len=8), Some(b"abc"))
  }
}

///|
async test "direct read_until completes before reporting resize" {
  with_ttyd() <| ttyd => {
    ttyd.enter_raw_mode()
    ttyd.send_input(b"abc")
    @async.with_task_group() <| group => {
      group.spawn_bg() <| () => {
        json_inspect(ttyd.call("read_until", params={}), content={
          "type": "input",
          "bytes": "YWJjZGVm",
        })
      }
      group.spawn_bg() <| () => {
        @async.sleep(100)
        ttyd.resize(25, 81)
        ttyd.send_input(b"def\n")
      }
    }
    expect_resize(() => ttyd.read() |> ignore)
  }
}

///|
async test "exact reads raise io UnexpectedEof" {
  if @async.platform is Windows {
    return
  }
  with_ttyd() <| ttyd => {
    ttyd.send_input(b"\x04")
    json_inspect(ttyd.call("expect_unexpected_eof", params={}), content={
      "type": "unexpected_eof",
    })
  }
}

///|
async test "raw mode entry and exit are idempotent across reopen" {
  with_ttyd() <| ttyd => {
    ttyd.enter_raw_mode()
    ignore(ttyd.call("reopen", params={}))
    ttyd.enter_raw_mode()
    ignore(ttyd.call("leave_raw_mode", params={}))
    ignore(ttyd.call("leave_raw_mode", params={}))
    @async.with_task_group() <| group => {
      ttyd.send_input(b"hello")
      let reading = group.spawn(() => ttyd.read())
      @async.sleep(100)
      assert_true(reading.try_wait() is None)
      let (enter, line) = if @async.platform is Windows {
        (b"\r", b"hello\r\n")
      } else {
        (b"\n", b"hello\n")
      }
      ttyd.send_input(enter)
      assert_eq(reading.wait(), Some(line))
    }
    ttyd.enter_raw_mode()
    ttyd.send_input(b"x")
    assert_eq(ttyd.read_exactly(1), b"x")
  }
}

///|
async test "raw mode is restored when the main task fails" {
  with_ttyd(exit_with=1) <| ttyd => {
    ttyd.enter_raw_mode()
    ttyd.rpc.write(b"{\"jsonrpc\":\"2.0\",\"method\":\"fail\",\"id\":1000}\n")
    guard ttyd.rpc.read() is None else { fail("expected ttyd to exit") }
  }
}

///|
async test "wait_resize reports resize before parsing input" {
  with_ttyd() <| ttyd => {
    ttyd.enter_raw_mode()
    @async.with_task_group() <| group => {
      group.spawn_bg() <| () => {
        json_inspect(ttyd.call("parse_input", params={ "len": 3 }), content={
          "type": "resize",
        })
      }
      group.spawn_bg() <| () => {
        @async.sleep(100)
        ttyd.resize(25, 81)
      }
    }
  }
}

///|
async test "wait_resize peek and drop preserves lookahead for the next wait" {
  with_ttyd() <| ttyd => {
    ttyd.enter_raw_mode()
    ttyd.send_input(b"\x1b\x1b[A")
    json_inspect(
      ttyd.call("parse_input", params={ "len": 1, "lookahead": 1 }),
      content={ "type": "input", "bytes": "Gw==" },
    )
    json_inspect(ttyd.call("parse_input", params={ "len": 3 }), content={
      "type": "input",
      "bytes": "G1tB",
    })
  }
}

///|
async test "wait_resize cancellation retains peeked input" {
  with_ttyd() <| ttyd => {
    ttyd.enter_raw_mode()
    ttyd.send_input(b"\x1b[")
    json_inspect(
      ttyd.call("parse_input", params={ "len": 3, "timeout": 100 }),
      content={ "type": "timeout" },
    )
    ttyd.send_input(b"A")
    json_inspect(ttyd.call("parse_input", params={ "len": 3 }), content={
      "type": "input",
      "bytes": "G1tB",
    })
  }
}

///|
async test "wait_resize retains cooked EOF until read and accepts later input" {
  if @async.platform is Windows {
    return
  }
  with_ttyd() <| ttyd => {
    ttyd.send_input(b"\x04")
    for _ in 0..<2 {
      json_inspect(ttyd.call("wait_resize", params={}), content={
        "type": "input",
      })
    }
    guard ttyd.read() is None else { fail("expected cooked EOF") }
    ttyd.send_input(b"x\n")
    assert_eq(ttyd.read(), Some(b"x\n"))
  }
}

///|
async test "wait_resize can retry after first-input timeout" {
  with_ttyd() <| ttyd => {
    ttyd.enter_raw_mode()
    json_inspect(
      ttyd.call("parse_input", params={ "len": 1, "timeout": 100 }),
      content={ "type": "timeout" },
    )
    ttyd.send_input(b"x")
    json_inspect(ttyd.call("parse_input", params={ "len": 1 }), content={
      "type": "input",
      "bytes": "eA==",
    })
  }
}

///|
async test "set_echo(false) suppresses echo in cooked mode" {
  with_ttyd() <| ttyd => {
    assert_eq(ttyd.set_echo(false), true)
    if @async.platform is Windows {
      ttyd.drain_output()
    }
    @async.with_task_group(group => {
      ttyd.send_input(b"!!!!!!")
      let reading = group.spawn(() => ttyd.read())
      @async.sleep(200)
      assert_true(reading.try_wait() is None)
      let (enter, line) = if @async.platform is Windows {
        (b"\r", b"!!!!!!\r\n")
      } else {
        (b"\n", b"!!!!!!\n")
      }
      ttyd.send_input(enter)
      assert_eq(reading.wait(), Some(line))
    })
    if @async.platform is Windows {
      // ConHost emits the newline on Enter even when ENABLE_ECHO_INPUT is off,
      // so verify that none of the typed marker characters were echoed.
      let output = @buffer.Buffer()
      while @async.with_timeout_opt(200, () => ttyd.pty.read_some())
            is Some(Some(bytes)) {
        output.write_bytesview(bytes)
      }
      let text = @utf8.decode_lossy(output.to_bytes())
      if text.contains("!") {
        fail("set_echo(false) echoed input: \{@debug.Repr(text)}")
      }
    } else {
      let output = @async.with_timeout_opt(200, () => ttyd.pty.read_some())
      if output is Some(output) {
        fail("set_echo(false) echoed something: \{@debug.Repr(output)}")
      }
    }
  }
}

///|
async test "set_echo(true) re-enables echo" {
  with_ttyd() <| ttyd => {
    assert_eq(ttyd.set_echo(false), true)
    assert_eq(ttyd.set_echo(false), false)
    assert_eq(ttyd.set_echo(true), false)
    assert_eq(ttyd.set_echo(true), true)
    if @async.platform is Windows {
      ttyd.drain_output()
      @async.with_task_group(group => {
        let reading = group.spawn(() => ttyd.read_exactly(15))
        ttyd.send_input(b"hello, world!\r")
        ttyd.expect_output_text("hello, world!")
        assert_eq(reading.wait(), b"hello, world!\r\n")
      })
    } else {
      ttyd.send_input(b"hello, world!\n")
      assert_eq(ttyd.pty.read_exactly(15), b"hello, world!\r\n")
    }
  }
}

///|
async test "set_echo(false) preserves ^C in cooked mode" {
  let sigint = match @async.platform {
    Windows => -1073741510 // STATUS_CONTROL_C_EXIT (0xC000013A)
    _ => -2 // SIGINT
  }
  with_ttyd(exit_with=sigint) <| ttyd => {
    assert_eq(ttyd.set_echo(false), true)
    ttyd.send_input(b"\x03")
    guard ttyd.rpc.read() is None else {
      fail("expect ttyd to be killed by Ctrl-C")
    }
  }
}

///|
async test "echo state is restored when the main task fails" {
  with_ttyd(exit_with=1) <| ttyd => {
    assert_eq(ttyd.set_echo(false), true)
    ttyd.rpc.write(b"{\"jsonrpc\":\"2.0\",\"method\":\"fail\",\"id\":1000}\n")
    guard ttyd.rpc.read() is None else { fail("expected ttyd to exit") }
  }
}

///|
async test "set_echo(true) in raw mode passes through to OS" {
  with_ttyd() <| ttyd => {
    ttyd.enter_raw_mode()
    if @async.platform is Windows {
      let id = ttyd.next_id
      ttyd.next_id += 1
      let request : Json = {
        "jsonrpc": "2.0",
        "id": id,
        "method": "set_echo",
        "params": { "enabled": true },
      }
      ttyd.rpc.write(@utf8.encode("\{request.stringify()}\n"))
      guard ttyd.rpc.read_until(b"\n") is Some(line) else {
        fail("ttyd closed the connection")
      }
      guard @json.parse(@utf8.decode_lossy(line))
        is {
          "id": Number(response_id, ..),
          "error": { "code": Number(code, ..), .. },
          ..
        } &&
        response_id == id.to_double() &&
        code == -32000.0 else {
        fail(
          "expected OS error from set_echo(true) in raw mode: \{@utf8.decode_lossy(line)}",
        )
      }
      assert_eq(ttyd.set_echo(false), false)
    } else {
      assert_eq(ttyd.set_echo(true), false)
      ttyd.send_input(b"a")
      assert_eq(ttyd.read_exactly(1), b"a")
      assert_eq(ttyd.pty.read_exactly(1), b"a")
    }
  }
}
