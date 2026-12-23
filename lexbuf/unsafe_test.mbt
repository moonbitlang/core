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
#warnings("+unsafe_operation")
test "lexbuf __unsafe_* methods with #trust_unsafe" {
  // Safety: every lexbuf is refilled before indexing position 0, and every
  // scanner cursor is within bounds and on a UTF-16 character boundary.
  let mut s_pulled = false
  let lb = @lexbuf.Lexbuf(fn() {
    if s_pulled {
      None
    } else {
      s_pulled = true
      Some("AB")
    }
  })
  lb.__refill()
  #trust_unsafe
  inspect(lb.__unsafe_code_unit_at(0), content="65")
  let mut b_pulled = false
  let blb = @lexbuf.BytesLexbuf(fn() {
    if b_pulled {
      None
    } else {
      b_pulled = true
      Some(b"AB")
    }
  })
  blb.__refill()
  #trust_unsafe
  inspect(blb.__unsafe_code_unit_at(1), content="66")
  let sc = @lexbuf.StringScanner("AB")
  #trust_unsafe
  sc.__unsafe_set_cursor(1)
  inspect(sc.cursor, content="1")
  let bsc = @lexbuf.BytesScanner(b"AB")
  #trust_unsafe
  bsc.__unsafe_set_cursor(2)
  inspect(bsc.cursor, content="2")
  let scheduler = LexbufTestScheduler::new()
  scheduler.run_async(async fn() {
    let mut as_pulled = false
    let alb = @lexbuf.AsyncLexbuf(async fn() noraise {
      scheduler.pause()
      if as_pulled {
        None
      } else {
        as_pulled = true
        Some("AB")
      }
    })
    alb.__refill()
    #trust_unsafe
    inspect(alb.__unsafe_code_unit_at(0), content="65")
    let mut ab_pulled = false
    let ablb = @lexbuf.AsyncBytesLexbuf(async fn() noraise {
      scheduler.pause()
      if ab_pulled {
        None
      } else {
        ab_pulled = true
        Some(b"AB")
      }
    })
    ablb.__refill()
    #trust_unsafe
    inspect(ablb.__unsafe_code_unit_at(1), content="66")
  })
}
