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
test "declaration order controls positional parsing" {
  let cmd = @argparse.Command("demo", positionals=[
    PositionArg("first"),
    PositionArg("second"),
  ])

  let parsed = cmd.parse(argv=["a", "b"], env=empty_env()) catch {
    _ => panic()
  }
  assert_true(parsed.values is { "first": ["a"], "second": ["b"], .. })
}

///|
test "positionals dash handling and separator" {
  let force_cmd = @argparse.Command("demo", positionals=[
    PositionArg("tail", num_args=ValueRange(lower=0), allow_hyphen_values=true),
  ])
  let forced = force_cmd.parse(argv=["a", "--x", "-y"], env=empty_env()) catch {
    _ => panic()
  }
  assert_true(forced.values is { "tail": ["a", "--x", "-y"], .. })

  let dashed = force_cmd.parse(argv=["--", "p", "q"], env=empty_env()) catch {
    _ => panic()
  }
  assert_true(dashed.values is { "tail": ["p", "q"], .. })

  let negative_cmd = @argparse.Command("demo", positionals=[PositionArg("n")])
  let negative = negative_cmd.parse(argv=["-9"], env=empty_env()) catch {
    _ => panic()
  }
  assert_true(negative.values is { "n": ["-9"], .. })

  inspect(
    @test.expect_error(() => {
      negative_cmd.parse(argv=["x", "y"], env=empty_env())
    }),
    content=(
      #|error: unexpected value 'y' for '<n>' found; no more were expected
      #|
      #|Usage: demo [n]
      #|
      #|Arguments:
      #|  n  
      #|
      #|Options:
      #|  -h, --help  Show help information.
      #|
    ),
  )
}

///|
test "variadic positional keeps accepting hyphen values after first token" {
  let cmd = @argparse.Command("demo", positionals=[
    PositionArg("tail", num_args=ValueRange(lower=0), allow_hyphen_values=true),
  ])
  let parsed = cmd.parse(argv=["a", "-b", "--mystery"], env=empty_env()) catch {
    _ => panic()
  }
  assert_true(parsed.values is { "tail": ["a", "-b", "--mystery"], .. })
}

///|
test "allow_hyphen positional yields to a known short flag" {
  let cmd = @argparse.Command("demo", flags=[FlagArg("quiet", short='q')], positionals=[
    PositionArg("input", allow_hyphen_values=true),
  ])
  let flagged = cmd.parse(argv=["-q"], env=empty_env()) catch { _ => panic() }
  assert_true(flagged.flags is { "quiet": true, .. })
  assert_true(flagged.values is { "input"? : None, .. })

  let unknown = cmd.parse(argv=["-z"], env=empty_env()) catch { _ => panic() }
  assert_true(unknown.values is { "input": ["-z"], .. })
  assert_true(unknown.flags is { "quiet"? : None, .. })
}

///|
test "bounded positional does not greedily consume later required values" {
  let cmd = @argparse.Command("demo", positionals=[
    PositionArg("first", num_args=ValueRange(lower=1, upper=2)),
    PositionArg("second", num_args=@argparse.ValueRange::single()),
  ])

  let two = cmd.parse(argv=["a", "b"], env=empty_env()) catch { _ => panic() }
  assert_true(two.values is { "first": ["a"], "second": ["b"], .. })

  let three = cmd.parse(argv=["a", "b", "c"], env=empty_env()) catch {
    _ => panic()
  }
  assert_true(three.values is { "first": ["a", "b"], "second": ["c"], .. })
}

///|
test "indexed non-last positional allows explicit single num_args" {
  let cmd = @argparse.Command("demo", positionals=[
    PositionArg("first", num_args=@argparse.ValueRange::single()),
    PositionArg("second", num_args=@argparse.ValueRange::single()),
  ])

  let parsed = cmd.parse(argv=["a", "b"], env=empty_env()) catch {
    _ => panic()
  }
  assert_true(parsed.values is { "first": ["a"], "second": ["b"], .. })
}

///|
test "bounded positional can leave later optional positional empty" {
  let parsed = @argparse.Command("demo", positionals=[
    PositionArg("x", num_args=ValueRange(lower=0, upper=2)),
    PositionArg("y"),
  ]).parse(argv=["a"], env=empty_env()) catch {
    _ => panic()
  }
  assert_true(parsed.values is { "x": ["a"], "y"? : None, .. })
}

///|
test "positionals keep declaration order with ranged positional" {
  let cmd = @argparse.Command("demo", positionals=[
    PositionArg("late", num_args=ValueRange(lower=2, upper=2)),
    PositionArg("first"),
    PositionArg("mid"),
  ])

  let parsed = cmd.parse(argv=["a", "b", "c", "d"], env=empty_env()) catch {
    _ => panic()
  }
  assert_true(
    parsed.values is { "late": ["a", "b"], "first": ["c"], "mid": ["d"], .. },
  )
}

///|
test "single positional parses without explicit index metadata" {
  let parsed = @argparse.Command("demo", positionals=[PositionArg("late")]).parse(
    argv=["x"],
    env=empty_env(),
  ) catch {
    _ => panic()
  }
  assert_true(parsed.values is { "late": ["x"], .. })
}

///|
test "positional num_args lower bound rejects missing argv values" {
  let cmd = @argparse.Command("demo", positionals=[
    PositionArg("first", num_args=ValueRange(lower=2, upper=3)),
  ])

  inspect(
    @test.expect_error(() => cmd.parse(argv=[], env=empty_env())),
    content=(
      #|error: 'first' requires at least 2 values but only 0 were provided
      #|
      #|Usage: demo <first...>
      #|
      #|Arguments:
      #|  first...  
      #|
      #|Options:
      #|  -h, --help  Show help information.
      #|
    ),
  )
}

///|
test "positional max clamp leaves trailing value for next positional" {
  let cmd = @argparse.Command("demo", positionals=[
    PositionArg("items", num_args=ValueRange(lower=0, upper=2)),
    PositionArg("tail"),
  ])

  let parsed = cmd.parse(argv=["a", "b", "c"], env=empty_env()) catch {
    _ => panic()
  }
  assert_true(parsed.values is { "items": ["a", "b"], "tail": ["c"], .. })
}

///|
test "allow_hyphen positional treats unknown long token as value" {
  let cmd = @argparse.Command("demo", flags=[FlagArg("known", long="known")], positionals=[
    PositionArg("input", allow_hyphen_values=true),
  ])
  let parsed = cmd.parse(argv=["--mystery"], env=empty_env()) catch {
    _ => panic()
  }
  assert_true(parsed.values is { "input": ["--mystery"], .. })
}

///|
test "non-bmp hyphen token reports unknown argument without panic" {
  let cmd = @argparse.Command("demo", positionals=[PositionArg("value")])
  inspect(
    @test.expect_error(() => cmd.parse(argv=["-🎉"], env=empty_env())),
    content=(
      #|error: unexpected argument '-🎉' found
      #|
      #|Usage: demo [value]
      #|
      #|Arguments:
      #|  value  
      #|
      #|Options:
      #|  -h, --help  Show help information.
      #|
    ),
  )
}

///|
test "positional default values exceeding num_args upper bound are rejected" {
  let cmd = @argparse.Command("demo", positionals=[
    PositionArg("tags", num_args=ValueRange(lower=0, upper=2), default_values=[
      "a", "b", "c",
    ]),
  ])
  inspect(
    @test.expect_error(() => cmd.parse(argv=[], env=empty_env())),
    content=(
      #|error: 'tags' allows at most 2 values but 3 were provided
      #|
      #|Usage: demo [tags...]
      #|
      #|Arguments:
      #|  tags...  [default: a, b, c]
      #|
      #|Options:
      #|  -h, --help  Show help information.
      #|
    ),
  )
}

///|
test "earlier variadic positional reserves values for a later required one" {
  let cmd = @argparse.Command("demo", positionals=[
    PositionArg("head", num_args=ValueRange(lower=0)),
    PositionArg("tail", num_args=ValueRange(lower=2)),
  ])
  inspect(
    @test.expect_error(() => cmd.parse(argv=["only"], env=empty_env())),
    content=(
      #|error: 'tail' requires at least 2 values but only 1 were provided
      #|
      #|Usage: demo [head...] <tail...>
      #|
      #|Arguments:
      #|  head...  
      #|  tail...  
      #|
      #|Options:
      #|  -h, --help  Show help information.
      #|
    ),
  )
}

///|
test "extra values past a bounded variadic positional report the variadic label" {
  let cmd = @argparse.Command("demo", positionals=[
    PositionArg("items", num_args=ValueRange(lower=0, upper=2)),
  ])
  let ok = cmd.parse(argv=["a", "b"], env=empty_env()) catch { _ => panic() }
  assert_true(ok.values is { "items": ["a", "b"], .. })
  inspect(
    @test.expect_error(() => cmd.parse(argv=["a", "b", "c"], env=empty_env())),
    content=(
      #|error: unexpected value 'c' for '<items...>' found; no more were expected
      #|
      #|Usage: demo [items...]
      #|
      #|Arguments:
      #|  items...  
      #|
      #|Options:
      #|  -h, --help  Show help information.
      #|
    ),
  )
}

///|
test "bounded variadic positional stops accepting hyphen tokens once full" {
  let cmd = @argparse.Command("demo", positionals=[
    PositionArg(
      "items",
      num_args=ValueRange(lower=0, upper=2),
      allow_hyphen_values=true,
    ),
  ])
  inspect(
    @test.expect_error(() => cmd.parse(argv=["a", "b", "-c"], env=empty_env())),
    content=(
      #|error: unexpected argument '-c' found
      #|
      #|Usage: demo [items...]
      #|
      #|Arguments:
      #|  items...  
      #|
      #|Options:
      #|  -h, --help  Show help information.
      #|
    ),
  )
}

///|
// A leading variadic positional must reserve enough trailing tokens for a later
// positional with a minimum count, so a hyphen token is not mistaken for one of
// its values when the trailing slot still needs filling.
test "hyphen token is rejected while a later positional still needs values" {
  let cmd = @argparse.Command("demo", positionals=[
    PositionArg("head", num_args=ValueRange(lower=0), allow_hyphen_values=true),
    PositionArg("tail", num_args=ValueRange(lower=2)),
  ])
  inspect(
    @test.expect_error(() => cmd.parse(argv=["-x"], env=empty_env())),
    content=(
      #|error: unexpected argument '-x' found
      #|
      #|Usage: demo [head...] <tail...>
      #|
      #|Arguments:
      #|  head...  
      #|  tail...  
      #|
      #|Options:
      #|  -h, --help  Show help information.
      #|
    ),
  )
}

///|
/// Parse `argv` and summarise the outcome on one line: the parsed flags and
/// values on success, or the first line of the error message on failure.
fn hyphen_positional_outcome(
  cmd : @argparse.Command,
  argv : Array[String],
) -> String {
  try cmd.parse(argv~, env=empty_env()) catch {
    err => err.to_string().split("\n").next().unwrap_or("").to_owned()
  } noraise {
    m => "ok \{@debug.to_string((m.flags, m.values))}"
  }
}

///|
test "allow_hyphen positional yields to a negated flag" {
  let cmd = @argparse.Command(
    "demo",
    flags=[
      FlagArg("verbose", long="verbose", negatable=true),
      FlagArg("quiet", long="quiet"),
    ],
    positionals=[
      PositionArg(
        "rest",
        num_args=ValueRange(lower=0),
        allow_hyphen_values=true,
      ),
    ],
  )
  inspect(
    hyphen_positional_outcome(cmd, ["--verbose"]),
    content=(
      #|ok ({ "verbose": true }, {})
    ),
  )
  // `--no-verbose` is the negated flag, not a value for `rest`.
  inspect(
    hyphen_positional_outcome(cmd, ["--no-verbose"]),
    content=(
      #|ok ({ "verbose": false }, {})
    ),
  )
  // Also once `rest` has started collecting values.
  inspect(
    hyphen_positional_outcome(cmd, ["a", "--no-verbose", "b"]),
    content=(
      #|ok ({ "verbose": false }, { "rest": ["a", "b"] })
    ),
  )
  // An inline value is rejected, as for `--verbose=1`.
  inspect(
    hyphen_positional_outcome(cmd, ["--no-verbose=1"]),
    content=(
      #|error: unexpected argument '--no-verbose=1' found
    ),
  )
  inspect(
    hyphen_positional_outcome(cmd, ["--verbose=1"]),
    content=(
      #|error: unexpected argument '--verbose=1' found
    ),
  )
  // `quiet` is not negatable and `mystery` is unknown: both stay values.
  inspect(
    hyphen_positional_outcome(cmd, ["--no-quiet", "--no-mystery"]),
    content=(
      #|ok ({}, { "rest": ["--no-quiet", "--no-mystery"] })
    ),
  )
}

///|
test "allow_hyphen positional in a subcommand yields to a negated global flag" {
  let cmd = @argparse.Command(
    "demo",
    flags=[FlagArg("verbose", long="verbose", negatable=true, global=true)],
    subcommands=[
      Command("run", positionals=[
        PositionArg(
          "rest",
          num_args=ValueRange(lower=0),
          allow_hyphen_values=true,
        ),
      ]),
    ],
  )
  let parsed = cmd.parse(
    argv=["--verbose", "run", "--no-verbose"],
    env=empty_env(),
  ) catch {
    _ => panic()
  }
  guard parsed.subcommand is Some((_, sub)) else { panic() }
  @debug.debug_inspect(
    (parsed.flags, sub.flags, sub.values),
    content=(
      #|({ "verbose": false }, { "verbose": false }, {})
    ),
  )
}

///|
test "optional single positional reserves tokens for later required positional" {
  let implicit_opt = @argparse.Command("demo", positionals=[
    PositionArg("opt"),
    PositionArg("req", num_args=@argparse.ValueRange::single()),
  ])
  let parsed_implicit = implicit_opt.parse(argv=["file.txt"], env=empty_env()) catch {
    _ => panic()
  }
  @debug.debug_inspect(
    parsed_implicit.values,
    content=(
      #|{ "req": ["file.txt"] }
    ),
  )
  let two_implicit = implicit_opt.parse(argv=["a", "file.txt"], env=empty_env()) catch {
    _ => panic()
  }
  @debug.debug_inspect(
    two_implicit.values,
    content=(
      #|{ "opt": ["a"], "req": ["file.txt"] }
    ),
  )

  let explicit_opt = @argparse.Command("demo", positionals=[
    PositionArg("opt", num_args=ValueRange(lower=0, upper=1), default_values=[
      "default_opt",
    ]),
    PositionArg("req", num_args=@argparse.ValueRange::single()),
  ])
  let parsed_explicit = explicit_opt.parse(argv=["file.txt"], env=empty_env()) catch {
    _ => panic()
  }
  @debug.debug_inspect(
    parsed_explicit.values,
    content=(
      #|{ "opt": ["default_opt"], "req": ["file.txt"] }
    ),
  )
  @debug.debug_inspect(
    parsed_explicit.sources,
    content=(
      #|{ "opt": Default, "req": Argv }
    ),
  )

  let opt_then_two = @argparse.Command("demo", positionals=[
    PositionArg("opt"),
    PositionArg("req2", num_args=ValueRange(lower=2)),
  ])
  let two_for_req2 = opt_then_two.parse(argv=["x", "y"], env=empty_env()) catch {
    _ => panic()
  }
  @debug.debug_inspect(
    two_for_req2.values,
    content=(
      #|{ "req2": ["x", "y"] }
    ),
  )

  let multi_opt = @argparse.Command("demo", positionals=[
    PositionArg("first"),
    PositionArg("second"),
    PositionArg("req", num_args=@argparse.ValueRange::single()),
  ])
  let one_tok = multi_opt.parse(argv=["only"], env=empty_env()) catch {
    _ => panic()
  }
  @debug.debug_inspect(
    one_tok.values,
    content=(
      #|{ "req": ["only"] }
    ),
  )
  let two_tok = multi_opt.parse(argv=["a", "only"], env=empty_env()) catch {
    _ => panic()
  }
  @debug.debug_inspect(
    two_tok.values,
    content=(
      #|{ "first": ["a"], "req": ["only"] }
    ),
  )
}

///|
test "allow_hyphen optional single positional does not swallow token needed by required positional" {
  let opt_hyphen_req_plain = @argparse.Command("demo", positionals=[
    PositionArg("opt", allow_hyphen_values=true),
    PositionArg("req", num_args=@argparse.ValueRange::single()),
  ])
  inspect(
    hyphen_positional_outcome(opt_hyphen_req_plain, ["-x"]),
    content=(
      #|error: unexpected argument '-x' found
    ),
  )

  let opt_plain_req_hyphen = @argparse.Command("demo", positionals=[
    PositionArg("opt"),
    PositionArg(
      "req",
      num_args=@argparse.ValueRange::single(),
      allow_hyphen_values=true,
    ),
  ])
  inspect(
    hyphen_positional_outcome(opt_plain_req_hyphen, ["-x"]),
    content=(
      #|ok ({}, { "req": ["-x"] })
    ),
  )

  let both_hyphen = @argparse.Command("demo", positionals=[
    PositionArg("opt", allow_hyphen_values=true),
    PositionArg(
      "req",
      num_args=@argparse.ValueRange::single(),
      allow_hyphen_values=true,
    ),
  ])
  inspect(
    hyphen_positional_outcome(both_hyphen, ["-x"]),
    content=(
      #|ok ({}, { "req": ["-x"] })
    ),
  )
  inspect(
    hyphen_positional_outcome(both_hyphen, ["-x", "-y"]),
    content=(
      #|ok ({}, { "opt": ["-x"], "req": ["-y"] })
    ),
  )
}

///|
test "allow_hyphen positional yields to built-in help and version forms" {
  let cmd = @argparse.Command(
    "demo",
    version="1.2.3",
    flags=[FlagArg("verbose", short='v')],
    positionals=[
      PositionArg(
        "rest",
        num_args=ValueRange(lower=0),
        allow_hyphen_values=true,
      ),
    ],
  )
  inspect(
    hyphen_positional_outcome(cmd, ["--help=1"]),
    content=(
      #|error: unexpected argument '--help=1' found
    ),
  )
  inspect(
    hyphen_positional_outcome(cmd, ["--version=1"]),
    content=(
      #|error: unexpected argument '--version=1' found
    ),
  )
  inspect(
    hyphen_positional_outcome(cmd, ["-h=1"]),
    content=(
      #|error: unexpected argument '-h=1' found
    ),
  )
  inspect(
    hyphen_positional_outcome(cmd, ["-V=1"]),
    content=(
      #|error: unexpected argument '-V=1' found
    ),
  )
  assert_true(cmd.parse_outcome(argv=["-hv"]) is Help(_))
  assert_true(cmd.parse_outcome(argv=["-Vv"]) is Version("1.2.3"))

  let disabled = @argparse.Command(
    "demo",
    disable_help_flag=true,
    disable_version_flag=true,
    version="1.2.3",
    positionals=[
      PositionArg(
        "rest",
        num_args=ValueRange(lower=0),
        allow_hyphen_values=true,
      ),
    ],
  )
  inspect(
    hyphen_positional_outcome(disabled, [
      "--help=1", "--version=1", "-hv", "-Vv",
    ]),
    content=(
      #|ok ({}, { "rest": ["--help=1", "--version=1", "-hv", "-Vv"] })
    ),
  )
}
