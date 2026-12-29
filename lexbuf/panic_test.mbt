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
#warnings("-deprecated")
#panic
test "Lexbuf rejects an unretained view" {
  let lexbuf = @lexbuf.Lexbuf::from_string("a")
  lexbuf.__get_stringview(0, 1) |> ignore
}

///|
#warnings("-deprecated")
#panic
test "Lexbuf rejects a commit without retention" {
  let lexbuf = @lexbuf.Lexbuf::from_string("a")
  lexbuf.__commit_to(0)
}

///|
#panic
test "Lexbuf rejects refill with unread input" {
  let chunks = [|"a"|]
  let lexbuf = @lexbuf.Lexbuf::from_fn(() => chunks.next())
  lexbuf.__refill()
  lexbuf.__refill()
}

///|
#panic
test "AsyncLexbuf rejects an unretained view" {
  let scheduler = LexbufTestScheduler::new()
  let lexbuf = @lexbuf.AsyncLexbuf::from_fn(async fn() {
    scheduler.pause()
    Some("a")
  })
  lexbuf.__get_stringview(0, 0) |> ignore
}

///|
#panic
test "AsyncLexbuf rejects a commit without retention" {
  let scheduler = LexbufTestScheduler::new()
  let lexbuf = @lexbuf.AsyncLexbuf::from_fn(async fn() {
    scheduler.pause()
    Some("a")
  })
  lexbuf.__commit_to(0)
}

///|
#panic
test "AsyncLexbuf rejects refill with unread input" {
  let scheduler = LexbufTestScheduler::new()
  scheduler.run_async(async fn() {
    let lexbuf = @lexbuf.AsyncLexbuf::from_fn(async fn() {
      scheduler.pause()
      Some("a")
    })
    lexbuf.__refill()
    lexbuf.__refill()
  })
}

///|
#panic
test "StringScanner rejects a negative cursor" {
  @lexbuf.StringScanner("abc", cursor=-1) |> ignore
}

///|
#panic
test "StringScanner rejects a cursor past the end" {
  @lexbuf.StringScanner("abc", cursor=4) |> ignore
}

///|
#panic
test "StringScanner rejects a cursor inside a surrogate pair" {
  @lexbuf.StringScanner("\u{1F600}", cursor=1) |> ignore
}

///|
#panic
test "StringScanner rejects a cursor inside a pair of a sliced view" {
  @lexbuf.StringScanner("\u{1F600}a\u{1F600}b"[2:], cursor=2) |> ignore
}

///|
#panic
test "BytesLexbuf rejects an unretained view" {
  let chunks = [|b"a"|]
  let lexbuf = @lexbuf.BytesLexbuf::from_fn(() => chunks.next())
  lexbuf.__refill()
  lexbuf.__get_bytesview(0, 1) |> ignore
}

///|
#panic
test "BytesLexbuf rejects a commit without retention" {
  let chunks = [|b"a"|]
  let lexbuf = @lexbuf.BytesLexbuf::from_fn(() => chunks.next())
  lexbuf.__refill()
  lexbuf.__commit_to(0)
}

///|
#panic
test "BytesLexbuf rejects refill with unread input" {
  let chunks = [|b"a"|]
  let lexbuf = @lexbuf.BytesLexbuf::from_fn(() => chunks.next())
  lexbuf.__refill()
  lexbuf.__refill()
}

///|
#panic
test "AsyncBytesLexbuf rejects an unretained view" {
  let scheduler = LexbufTestScheduler::new()
  let lexbuf = @lexbuf.AsyncBytesLexbuf::from_fn(async fn() {
    scheduler.pause()
    Some(b"a")
  })
  lexbuf.__get_bytesview(0, 0) |> ignore
}

///|
#panic
test "AsyncBytesLexbuf rejects a commit without retention" {
  let scheduler = LexbufTestScheduler::new()
  let lexbuf = @lexbuf.AsyncBytesLexbuf::from_fn(async fn() {
    scheduler.pause()
    Some(b"a")
  })
  lexbuf.__commit_to(0)
}

///|
#panic
test "AsyncBytesLexbuf rejects refill with unread input" {
  let scheduler = LexbufTestScheduler::new()
  scheduler.run_async(async fn() {
    let lexbuf = @lexbuf.AsyncBytesLexbuf::from_fn(async fn() {
      scheduler.pause()
      Some(b"a")
    })
    lexbuf.__refill()
    lexbuf.__refill()
  })
}

///|
#panic
test "BytesScanner rejects a negative cursor" {
  @lexbuf.BytesScanner(b"abc", cursor=-1) |> ignore
}

///|
#panic
test "BytesScanner rejects a cursor past the end" {
  @lexbuf.BytesScanner(b"abc", cursor=4) |> ignore
}

///|
#panic
test "BytesScanner rejects a cursor past the end of a sliced view" {
  @lexbuf.BytesScanner(b"xxabc"[2:], cursor=4) |> ignore
}
