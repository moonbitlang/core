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
// we currently allow at most 2^16 bytes in a single frame when sending
const MAX_HEADER_SIZE : Int32 = 8 + 8 + 16

///|
const MASK_SIZE : Int32 = 4

///|
priv trait Transport: @io.BinaryReader + @io.BinaryWriter {
  fn close(Self) -> Unit
}

///|
impl Transport for @http.ClientConnection with fn close(self) {
  self.close()
}

///|
impl Transport for @http.ServerConnection with fn close(self) {
  self.close()
}

///|
extend &Transport with @io.BinaryReader::{read_into, read_exactly}

///|
extend &Transport with @io.BinaryWriter::{write}

///|
/// A WebSocket connection
pub struct Conn {
  priv mut closed : WebSocketError?
  priv transport : &Transport

  // =================
  // state for reading
  // =================
  priv reader_ctrl : @io.BinaryReaderController

  // if `read_opcode` is `Some(opcode)`,
  // we are in the middle of a fragmented message,
  // and the last frame (i.e. the frame with `FIN = true`) has not been received yet.
  // if `read_opcode` is `None`,
  // the last frame of current message has been received,
  // but the last frame itself may not be completely consumed yet.
  priv mut read_opcode : OpCode?

  // the number of remaining bytes in the frame being processed.
  priv mut curr_frame_remaining : Int64

  // the message currently being received.
  // If `recv` is called while `curr_message` is present,
  // the current message must be discarded.
  priv mut curr_message : Message?

  // the mask of the frame being processed, if any
  priv mut read_mask : Bytes?

  // when perform masking on the receiving side,
  // user may request data in a non 4-byte aligned manner.
  // In this case, we use `mask_offset` to store current offset in the mask.
  priv mut mask_offset : Int32

  // =================
  // state for writing
  // =================
  text : @io.Utf8Writer
  priv writer_ctrl : @io.BinaryWriterController

  // In general, we require only one writer at any time in `moonbitlang/async`,
  // violating this principle is undefined behavior.
  // However, for WebSocket, the reader may trigger writing as well by:
  //
  // 1. closing the tunnel
  // 2. respond to a received `PING` message
  //
  // And we do allow reader & writer to run in parallel for the same tunnel.
  // So we need a lock to avoid race condition in writing.
  //
  // All modification to existing content of `write_buf`
  // and direct writing to `transport` must be protected by this lock.
  priv write_lock : @semaphore.Semaphore

  // If present, `write_mask` is a random generator used to generate frame masks.
  // If absent, frames will be unmasked.
  priv write_mask : @random.Rand?

  // We reserve some fixed space at the start of `write_buf` for header,
  // `payload_start` is the start offset of message payload in the buffer.
  priv payload_start : Int32

  // The kind of the message currently being sent.
  // If the value is `None`, we are not in the middle of a message.
  priv mut write_opcode : OpCode?

  // Whether we are currently sending the first frame of current message.
  // If `false`, new frames should have op code `CONTINUATION`.
  priv mut is_first_frame : Bool

  // Buffer holding message content to write.
  // We perform auto fragmentation for WebSocket message:
  // as soon as `write_buf` is full,
  // we split the message and send a frame immediately.
  priv write_buf : FixedArray[Byte]

  // the length of *payload* currently buffered in `write_buf`
  priv mut write_len : Int32

  // The set of PING requests that are sent but not yet acknowledged.
  // According to the WebSocket protocol,
  // PING should be replied with a PONG with exactly the same payload,
  // so here we use the payload of PING frames to identify
  // different PING requests.
  priv pings : Map[Bytes, PingWaiter]
}

///|
priv struct PingWaiter {
  mut done : Bool
  mut waiting : Bool
  coro : @coroutine.Coroutine
}

///|
priv enum MessageState {
  Active
  Closed
  Error(Error)
  Interrupted
}

///|
/// A message received from a WebSocket tunnel
pub struct Message {
  kind : MessageKind
  priv mut utf8_state : Utf8State
  text : @io.Utf8Reader
  priv mut state : MessageState
  priv conn : Conn
}

///|
fn Conn::new(
  transport : &Transport,
  max_frame_size : Int32,
  mask~ : @random.Rand?,
) -> Conn {
  let conn = {
    closed: None,
    transport,
    reader_ctrl: BinaryReaderController(),
    read_opcode: None,
    curr_frame_remaining: 0,
    curr_message: None,
    read_mask: None,
    mask_offset: 0,
    text: @io.Utf8Writer::new_uninitialized(),
    writer_ctrl: BinaryWriterController(),
    write_lock: Semaphore(1),
    write_mask: mask,
    payload_start: if mask is Some(_) {
      MAX_HEADER_SIZE + MASK_SIZE
    } else {
      MAX_HEADER_SIZE
    },
    write_opcode: None,
    is_first_frame: true,
    write_buf: FixedArray::make(max_frame_size, 0),
    write_len: 0,
    pings: Map([]),
  }
  conn.text.set_inner(conn)
  conn
}

///|
fn Conn::wake_pings(self : Conn) -> Unit {
  for _, waiter in self.pings {
    if waiter.waiting {
      waiter.coro.wake()
    }
  }
}

///|
/// Close a WebSocket connection.
/// The underlying HTTP connection will be closed as well.
pub fn Conn::close(self : Conn) -> Unit {
  if self.curr_message is Some(message) {
    message.text.close()
    message.state = Error(ConnectionClosed(Normal, None))
    self.curr_message = None
  }
  if self.closed is None {
    self.closed = Some(ConnectionClosed(Normal, None))
  }
  self.wake_pings()
  self.transport.close()
  self.text.close()
}

///|
/// Initiating the connection closing process of WebSocket.
/// Note that `send_close` merely performs closing at WebSocket protocol level, so:
///
/// - `Conn::close` should be called anyway, even if `send_close` is called
/// - `Conn::send_close` should only be called when everything goes well.
///    For example it should NOT be called when protocol error or network error occurs.
pub async fn Conn::send_close(
  self : Conn,
  code~ : CloseCode = Normal,
  reason? : String,
) -> Unit {
  if self.closed is Some(err) {
    raise err
  } else {
    self.closed = Some(ConnectionClosed(code, reason))
    self.wake_pings()
    self.send_close_unchecked(code, reason?)
  }
}

///|
async fn Conn::flush_frame_unprotected(
  self : Conn,
  op_code : OpCode,
  fin~ : Bool,
) -> Unit {
  // mask the frame if necessary
  let header_end = if self.write_mask is Some(rand) {
    let mask = rand.uint()
    self.write_buf.unsafe_write_uint32_be(self.payload_start - 4, mask)
    let mask_bytes = FixedArray::make(MASK_SIZE, b'\x00')
    mask_bytes.unsafe_write_uint32_be(0, mask)
    mask_payload(
      self.write_buf,
      mask_bytes.unsafe_reinterpret_as_bytes(),
      offset=self.payload_start,
      len=self.write_len,
    )
    self.payload_start - 4
  } else {
    self.payload_start
  }

  // fill header
  let frame_start = if self.write_len > 125 {
    self.write_buf.unsafe_write_uint16_be(
      header_end - 2,
      self.write_len.to_uint16(),
    )
    header_end - 4
  } else {
    header_end - 2
  }
  let frame_end = self.payload_start + self.write_len
  let fin : Byte = if fin { 0x80 } else { 0 }
  let masked : Byte = if self.write_mask is None { 0 } else { 0x80 }
  self.write_buf[frame_start] = fin | op_code.to_byte()
  self.write_buf[frame_start + 1] = masked |
    @cmp.minimum(self.write_len, 126).to_byte()

  // actually send the frame
  let data = self.write_buf.unsafe_reinterpret_as_bytes()[frame_start:frame_end]
  defer {
    self.write_len = 0
  }
  self.transport.write(data)
}

///|
async fn Conn::send_close_unchecked(
  self : Conn,
  code : CloseCode,
  reason? : String,
) -> Unit {
  let reason_bytes = @utf8.encode(reason.unwrap_or(""))
  if reason_bytes.length() > 123 {
    // Close reason too long
    // TODO: should we close the connection anyway?
    fail("Close reason too long")
  }
  let len = 2 + reason_bytes.length()
  let payload_start = if self.write_mask is Some(_) { 2 + MASK_SIZE } else { 2 }
  let frame = FixedArray::make(payload_start + len, b'\x00')
  frame[0] = 0x88
  frame[1] = if self.write_mask is Some(_) {
    0x80 | len.to_byte()
  } else {
    len.to_byte()
  }
  frame.unsafe_write_uint16_be(payload_start, code.to_uint16())
  frame.blit_from_bytes(
    payload_start + 2,
    reason_bytes,
    0,
    reason_bytes.length(),
  )
  if self.write_mask is Some(rand) {
    frame.unsafe_write_uint32_be(2, rand.uint())
    let mask = frame.unsafe_reinterpret_as_bytes()[2:2 + MASK_SIZE]
    mask_payload(frame, mask, offset=payload_start, len~)
  }
  self.write_lock.acquire()
  defer self.write_lock.release()
  self.transport.write(frame.unsafe_reinterpret_as_bytes())
}

///|
async fn[X] Conn::protocol_error(
  self : Conn,
  reason : String,
  code~ : CloseCode = ProtocolError,
) -> X {
  let err : WebSocketError = ProtocolError(reason)
  if self.closed is None {
    self.closed = Some(err)
    self.wake_pings()
    self.send_close_unchecked(code, reason~)
  }
  raise err
}

///|
async fn Conn::recv_frame_header(self : Conn) -> FrameHeader {
  if self.closed is Some(err) {
    raise err
  }

  // Read first two bytes
  guard! self.transport.read_exactly(2)
    is [
      u1be(fin),
      u1be(rsv1),
      u1be(rsv2),
      u1be(rsv3),
      u4be(opcode),
      u1be(masked),
      u7be(payload_len),
    ]
  guard OpCode::from_byte(opcode.to_byte()) is Some(opcode) else {
    self.protocol_error("Invalid OP code \{opcode}")
  }
  let mut payload_len = payload_len.to_int64()

  // No extensions supported, rejecting frames with RSV bits set
  if rsv1 != 0 || rsv2 != 0 || rsv3 != 0 {
    self.protocol_error("Reserved bits are not zero", code=MissingExtension)
  }

  // Validate payload length according to RFC 6455 Section 5.5
  if opcode is (Close | Ping | Pong) {
    if fin == 0 {
      self.protocol_error("Control frames must not be fragmented")
    }
    if payload_len > 125L {
      self.protocol_error("Control frame too long", code=MessageTooBig)
    }
  }

  // Validate payload length according to RFC 6455 Section 5.2
  if payload_len == 126L {
    guard! self.transport.read_exactly(2) is [u16be(len)]
    payload_len = len.to_int64()
    if payload_len < 126L {
      self.protocol_error("Invalid payload length format")
    }
  } else if payload_len == 127L {
    guard! self.transport.read_exactly(8) is [u64be(len)]
    payload_len = len.reinterpret_as_int64()
    if payload_len < 0L {
      self.protocol_error("Invalid payload length format")
    }
    if payload_len < 65536L {
      self.protocol_error("Invalid payload length format")
    }
  }
  // RFC 6455 section 5.1: clients mask every frame and servers never do.
  // We are a client exactly when we mask our own frames.
  if (masked != 0) == (self.write_mask is Some(_)) {
    self.protocol_error(
      if masked != 0 {
        "Frames from a server must not be masked"
      } else {
        "Frames from a client must be masked"
      },
    )
  }
  self.read_mask = if masked != 0 {
    self.mask_offset = 0
    Some(self.transport.read_exactly(4))
  } else {
    None
  }
  { opcode, fin: fin != 0, payload_len, }
}

///|
/// reply `PING` frame with a `PONG` frame
async fn Conn::handle_ping(self : Conn, frame : FrameHeader) -> Unit {
  // the protocol requires `payload_len <= 125`
  let len = frame.payload_len.to_int()
  let payload_start = if self.write_mask is Some(_) { 2 + MASK_SIZE } else { 2 }
  let pong_message = FixedArray::make(payload_start + len, b'\x00')
  pong_message[0] = 0x8a
  pong_message[1] = if self.write_mask is Some(_) {
    0x80 | len.to_byte()
  } else {
    len.to_byte()
  }
  for received = 0; received < len; {
    let n = self.transport.read_into(
      pong_message.mut_view(
        start=payload_start + received,
        end=payload_start + len,
      ),
    )
    guard n > 0 else { self.protocol_error("Unexpected EOF") }
    continue received + n
  }
  if self.read_mask is Some(mask) {
    mask_payload(pong_message, mask, offset=payload_start, len~)
  }
  if self.write_mask is Some(rand) {
    pong_message.unsafe_write_uint32_be(2, rand.uint())
    let mask = pong_message.unsafe_reinterpret_as_bytes()[2:2 + MASK_SIZE]
    mask_payload(pong_message, mask, offset=payload_start, len~)
  }
  self.write_lock.acquire()
  defer self.write_lock.release()
  if self.closed is Some(err) {
    raise err
  }
  self.transport.write(pong_message.unsafe_reinterpret_as_bytes())
}

///|
async fn Conn::handle_pong(self : Conn, frame : FrameHeader) -> Unit {
  // the protocol requires `payload_len <= 125`
  let len = frame.payload_len.to_int()
  let msg = FixedArray::make(len, b'\x00')
  for received = 0; received < len; {
    let n = self.transport.read_into(msg.mut_view(start=received, end=len))
    guard n > 0 else { self.protocol_error("Unexpected EOF") }
    continue received + n
  }
  if self.read_mask is Some(mask) {
    mask_payload(msg, mask, offset=0, len~)
  }
  let msg = msg.unsafe_reinterpret_as_bytes()
  if self.pings.get(msg) is Some(waiter) {
    waiter.done = true
    self.pings.remove(msg)
    if waiter.waiting {
      waiter.coro.wake()
    }
  }
}

///|
async fn Conn::handle_close(self : Conn, frame : FrameHeader) -> Unit {
  guard self.closed is None else {
    // we are the one who initiate the close, ignore the server's response
    ()
  }
  let len = frame.payload_len.to_int()
  let payload_start = if self.write_mask is Some(_) { 2 + MASK_SIZE } else { 2 }
  let reply = FixedArray::make(payload_start + len, b'\x00')
  reply[0] = 0x88
  reply[1] = if self.write_mask is Some(_) {
    0x80 | len.to_byte()
  } else {
    len.to_byte()
  }
  for received = 0; received < len; {
    let n = self.transport.read_into(
      reply.mut_view(start=payload_start + received, end=payload_start + len),
    )
    guard n > 0 else { self.protocol_error("Unexpected EOF") }
    continue received + n
  }
  if self.read_mask is Some(mask) {
    mask_payload(reply, mask, offset=payload_start, len~)
  }
  let payload = reply.unsafe_reinterpret_as_bytes()[payload_start:]
  let (close_code, reason) = if payload is [u16be(code), .. reason] {
    let reason = @utf8.decode(reason) catch {
      _ =>
        self.protocol_error(
          "Invalid UTF8 in close reason",
          code=InvalidFramePayload,
        )
    }
    let reason = if reason.length() is 0 { None } else { Some(reason) }
    (CloseCode::from_uint(code), reason)
  } else {
    // the `close` packet we receive is empty
    (Normal, None)
  }
  guard self.closed is None else { return }
  self.closed = Some(ConnectionClosed(close_code, reason))
  self.wake_pings()
  if self.write_mask is Some(rand) {
    reply.unsafe_write_uint32_be(2, rand.uint())
    let mask = reply.unsafe_reinterpret_as_bytes()[2:2 + MASK_SIZE]
    mask_payload(reply, mask, offset=payload_start, len~)
  }
  self.write_lock.acquire()
  defer self.write_lock.release()
  self.transport.write(reply.unsafe_reinterpret_as_bytes())
}

///|
/// Receive a new message from a WebSocket connection.
/// Only the header of the message will be received,
/// actual body of the message can be read streamingly through the returned message object.
pub async fn Conn::recv(self : Conn) -> Message {
  if self.curr_message is Some(msg) {
    msg.text.close()
    let _ = msg.drop_all()
    if msg.state is (Active | Closed) {
      msg.state = Interrupted
    }
  }
  let kind : MessageKind = for frame = self.recv_frame_header() {
    match frame.opcode {
      Close => {
        self.handle_close(frame)
        continue self.recv_frame_header()
      }
      Ping => {
        self.handle_ping(frame)
        continue self.recv_frame_header()
      }
      Pong => {
        self.handle_pong(frame)
        continue self.recv_frame_header()
      }
      Continuation => self.protocol_error("Unexpected continuation frame")
      Text => {
        if !frame.fin {
          self.read_opcode = Some(Text)
        }
        self.curr_frame_remaining = frame.payload_len
        break Text
      }
      Binary => {
        if !frame.fin {
          self.read_opcode = Some(Binary)
        }
        self.curr_frame_remaining = frame.payload_len
        break Binary
      }
    }
  }
  let message = {
    kind,
    utf8_state: Complete,
    text: @io.Utf8Reader::new_uninitialized(),
    conn: self,
    state: Active,
  }
  message.text.set_inner(message)
  self.curr_message = Some(message)
  message
}

///|
pub impl @io.BinaryReader for Message

///|
impl @io.BinaryReaderImpl for Message with fn name(_self) {
  "@websocket.Conn"
}

///|
impl @io.BinaryReaderImpl for Message with fn get_controller(self) {
  self.conn.reader_ctrl
}

///|
#warnings("-fragile_catch_all")
impl @io.BinaryReaderImpl for Message with fn raw_read_impl(
  self,
  buf,
  offset~,
  max_len~,
) {
  match self.state {
    Active => ()
    Closed => return 0
    Error(err) => raise err
    Interrupted =>
      abort(
        "A new message is requested before current message is completely read, there is probably a race condition bug in user code",
      )
  }
  let conn = self.conn
  if conn.closed is Some(err) {
    raise err
  }
  while conn.curr_frame_remaining == 0 {
    if conn.read_opcode is None {
      // An empty final continuation can end a message with a partial UTF-8 sequence.
      if !(self.utf8_state is Complete) {
        conn.protocol_error(
          "Text message is not valid UTF8",
          code=InvalidFramePayload,
        )
      }
      self.state = Closed
      if conn.curr_message is Some(message) {
        message.text.close()
      }
      conn.curr_message = None
      return 0
    }

    // receive the continuation frames of a fragmented message
    try {
      let frame = conn.recv_frame_header()
      match frame.opcode {
        Continuation => {
          if frame.fin {
            // inidicate there is no more frame for this message
            conn.read_opcode = None
          }
          // continue with the next frame
          conn.curr_frame_remaining = frame.payload_len
        }
        Text | Binary =>
          // receiving a new message in the middle of
          // a fragmented message is not supported
          conn.protocol_error("New message within a fragmented message")
        Ping => conn.handle_ping(frame)
        Pong => conn.handle_pong(frame)
        Close => conn.handle_close(frame)
      }
    } catch {
      err => {
        self.state = Error(err)
        raise err
      }
    }
  }

  // we have a non-empty frame pending, read from that frame
  let max_len = @cmp.minimum(conn.curr_frame_remaining, max_len.to_int64()).to_int()
  let n = conn.transport.read_into(
    buf.mut_view(start=offset, end=offset + max_len),
  ) catch {
    err => {
      self.state = Error(err)
      raise err
    }
  }
  conn.curr_frame_remaining -= n.to_int64()
  if conn.read_mask is Some(mask) {
    mask_payload(buf, mask, offset~, len=n, mask_offset=conn.mask_offset)
    conn.mask_offset = (conn.mask_offset + n) % 4
  }
  guard self.kind is Text else { return n }
  try
    verify_utf8(
      buf.unsafe_reinterpret_as_bytes()[offset:offset + n],
      state=self.utf8_state,
      at_message_end=conn.curr_frame_remaining == 0 && conn.read_opcode is None,
    )
  catch {
    _ =>
      conn.protocol_error(
        "Text message is not valid UTF8",
        code=InvalidFramePayload,
      )
  } noraise {
    next => {
      self.utf8_state = next
      n
    }
  }
}

///|
pub extend Message with @io.BinaryReader::{
  read_into,
  read,
  read_at_least,
  peek,
  peek_at_least,
  read_exactly,
  drop_exactly,
  peek_exactly,
  read_all,
  drop_all,
  read_until,
  peek_until,
}

///|
/// Start sending a new message to the server.
/// The content can then be sent through `self` as an `@io.BinaryWriter`,
/// or through `self.text` as an `@io.TextWriter`.
/// `end_message` must be explicitly called to terminate the message.
///
/// Writing message content is buffered.
/// To ensure immediate delivery of data,
/// split them into multiple messages,
/// and use `end_message` to ensure data is actually sent to the server.
///
/// `start_message` must NOT be called before the last message ends.
pub fn Conn::start_message(self : Conn, kind : MessageKind) -> Unit {
  guard self.write_opcode is None else {
    abort("cannot start a new message before the last message end")
  }
  if self.closed is Some(_) {
    return
  }
  self.write_opcode = Some(
    match kind {
      Text => Text
      Binary => Binary
    },
  )
  self.is_first_frame = true
}

///|
/// End the message currently being sent,
/// flush all buffered data and tell the server the termination of current message.
///
/// `end_message` must be called after the `start_message`.
pub async fn Conn::end_message(self : Conn) -> Unit {
  if self.closed is Some(err) {
    self.write_opcode = None
    raise err
  }
  guard self.write_opcode is Some(opcode) else {
    abort("`end_message` called outside a message")
  }
  self.write_lock.acquire()
  defer self.write_lock.release()
  if self.closed is Some(err) {
    self.write_opcode = None
    raise err
  }
  self.write_opcode = None
  if self.is_first_frame {
    self.flush_frame_unprotected(opcode, fin=true)
  } else {
    self.flush_frame_unprotected(Continuation, fin=true)
  }
}

///|
/// Flush buffered content in current message,
/// ensure that all currently written content are immediately delivered to the peer.
async fn Conn::flush(self : Conn) -> Unit {
  if self.closed is Some(err) {
    raise err
  }
  guard self.write_len > 0 else {  }
  guard self.write_opcode is Some(opcode) else {
    abort("writing to WebSocket outside a message")
  }
  self.write_lock.acquire()
  defer self.write_lock.release()
  if self.closed is Some(err) {
    raise err
  }
  guard self.write_len > 0 else {  }
  if self.is_first_frame {
    self.flush_frame_unprotected(opcode, fin=false)
    self.is_first_frame = false
  } else {
    self.flush_frame_unprotected(Continuation, fin=false)
  }
}

///|
/// Write content to the current message being sent.
/// The message may be fragmented into multiple WebSocket frames automatically.
/// Writing message content is buffered.
/// To ensure immediate delivery of data, call `flush` manually.
pub impl @io.BinaryWriter for Conn

///|
impl @io.BinaryWriterImpl for Conn with fn raw_write_impl(
  self,
  buf,
  offset~,
  len~,
) {
  if self.closed is Some(err) {
    raise err
  }
  if self.payload_start + self.write_len >= self.write_buf.length() {
    self.flush()
  }
  self.write_lock.acquire()
  defer self.write_lock.release()
  if self.closed is Some(err) {
    raise err
  }
  let write_buf_offset = self.payload_start + self.write_len
  let len = @cmp.minimum(len, self.write_buf.length() - write_buf_offset)
  self.write_buf.blit_from_bytes(write_buf_offset, buf, offset, len)
  self.write_len += len
  len
}

///|
impl @io.BinaryWriterImpl for Conn with fn name(_self) {
  "@websocket.Conn"
}

///|
impl @io.BinaryWriterImpl for Conn with fn get_controller(self) {
  self.writer_ctrl
}

///|
impl @io.BinaryWriterImpl for Conn with fn flush_partial_data(self) {
  self.flush()
  @io.BinaryWriter::flush_partial_data(self.transport)
}

///|
pub extend Conn with @io.BinaryWriter::{write, write_reader, flush_partial_data}

///|
/// Convenient helper for sending a single text message.
/// To send large message lazily, see `start_message`.
pub async fn Conn::send_text(self : Conn, text : StringView) -> Unit {
  if self.closed is Some(err) {
    raise err
  }
  self.start_message(Text)
  self.text.write(text)
  self.end_message()
}

///|
/// Convenient helper for sending a single binary message.
/// To send large message lazily, see `start_message`.
pub async fn Conn::send_binary(self : Conn, data : BytesView) -> Unit {
  if self.closed is Some(err) {
    raise err
  }
  self..start_message(Binary)..write(data).end_message()
}

///|
/// Send a PING frame to the peer, and wait for PONG reply.
/// If `msg` is provided, its content will become the body of the PING message.
/// Otherwise, `ping()` automatically generate random bytes as message body.
///
/// The PONG reply may not come immediately.
/// In particular, it may arrive after several other messages already on the wire.
/// To avoid data loss and race condition,
/// `.ping()` itself will not wait for the PONG reply directly.
/// User must receive data from the same WebSocket connection somewhere else,
/// in order to get the PONG reply of a PING request.
/// Calling `.ping()` without another task running `.recv()` on parallel
/// WILL RESULT IN DEAD LOCK.
///
/// If a PING request with the same message body is still waiting for reply,
/// `.ping()` will fail immediately with error.
pub async fn Conn::ping(self : Conn, msg? : BytesView) -> Unit {
  if self.closed is Some(err) {
    raise err
  }
  let msg = match msg {
    Some(msg) => msg.to_owned()
    None => @tls_util.rand_bytes(64)
  }
  let len = msg.length()
  guard! len <= 125
  guard !self.pings.contains(msg) else {
    raise Failure::Failure(
      "A PING request with the same payload is already pending",
    )
  }
  let waiter : PingWaiter = {
    done: false,
    waiting: false,
    coro: @coroutine.current_coroutine(),
  }
  self.pings[msg] = waiter
  defer (if self.pings.get(msg) is Some(current) &&
    physical_equal(current, waiter) {
    self.pings.remove(msg)
  })
  let payload_start = if self.write_mask is Some(_) { 2 + MASK_SIZE } else { 2 }
  let frame = FixedArray::make(payload_start + len, b'\x00')
  frame[0] = 0x89
  frame[1] = if self.write_mask is Some(_) {
    0x80 | len.to_byte()
  } else {
    len.to_byte()
  }
  frame.blit_from_bytes(payload_start, msg, 0, len)
  if self.write_mask is Some(rand) {
    frame.unsafe_write_uint32_be(2, rand.uint())
    let mask = frame.unsafe_reinterpret_as_bytes()[2:2 + MASK_SIZE]
    mask_payload(frame, mask, offset=payload_start, len~)
  }
  {
    self.write_lock.acquire()
    defer self.write_lock.release()
    if self.closed is Some(err) {
      raise err
    }
    self.transport.write(frame.unsafe_reinterpret_as_bytes())
  }
  defer {
    waiter.waiting = false
  }
  while !waiter.done {
    if self.closed is Some(err) {
      raise err
    }
    waiter.waiting = true
    @coroutine.suspend()
    waiter.waiting = false
  }
}
