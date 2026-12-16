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
test "unknown argument keeps suggestion in final message" {
  let cmd = @argparse.Command("demo", flags=[FlagArg("verbose", long="verbose")])

  inspect(
    @test.expect_error(() => cmd.parse(argv=["--verbse"], env=empty_env())),
    content=(
      #|error: unexpected argument '--verbse' found
      #|
      #|  tip: a similar argument exists: '--verbose'
      #|
      #|Usage: demo [options]
      #|
      #|Options:
      #|  -h, --help  Show help information.
      #|  --verbose   
      #|
    ),
  )
}

///|
test "parse error show is readable" {
  let cmd = @argparse.Command(
    "demo",
    flags=[FlagArg("verbose", long="verbose")],
    positionals=[PositionArg("name")],
  )

  inspect(
    @test.expect_error(() => cmd.parse(argv=["--verbse"], env=empty_env())),
    content=(
      #|error: unexpected argument '--verbse' found
      #|
      #|  tip: a similar argument exists: '--verbose'
      #|
      #|Usage: demo [options] [name]
      #|
      #|Arguments:
      #|  name  
      #|
      #|Options:
      #|  -h, --help  Show help information.
      #|  --verbose   
      #|
    ),
  )

  inspect(
    @test.expect_error(() => cmd.parse(argv=["alice", "bob"], env=empty_env())),
    content=(
      #|error: unexpected value 'bob' for '<name>' found; no more were expected
      #|
      #|Usage: demo [options] [name]
      #|
      #|Arguments:
      #|  name  
      #|
      #|Options:
      #|  -h, --help  Show help information.
      #|  --verbose   
      #|
    ),
  )
}

///|
test "unknown argument suggestions are exposed" {
  let cmd = @argparse.Command("demo", flags=[
    FlagArg("verbose", short='v', long="verbose"),
  ])

  inspect(
    @test.expect_error(() => cmd.parse(argv=["--verbse"], env=empty_env())),
    content=(
      #|error: unexpected argument '--verbse' found
      #|
      #|  tip: a similar argument exists: '--verbose'
      #|
      #|Usage: demo [options]
      #|
      #|Options:
      #|  -h, --help     Show help information.
      #|  -v, --verbose  
      #|
    ),
  )

  inspect(
    @test.expect_error(() => cmd.parse(argv=["-x"], env=empty_env())),
    content=(
      #|error: unexpected argument '-x' found
      #|
      #|  tip: a similar argument exists: '-v'
      #|
      #|Usage: demo [options]
      #|
      #|Options:
      #|  -h, --help     Show help information.
      #|  -v, --verbose  
      #|
    ),
  )

  inspect(
    @test.expect_error(() => cmd.parse(argv=["--zzzzzzzzzz"], env=empty_env())),
    content=(
      #|error: unexpected argument '--zzzzzzzzzz' found
      #|
      #|Usage: demo [options]
      #|
      #|Options:
      #|  -h, --help     Show help information.
      #|  -v, --verbose  
      #|
    ),
  )
}

///|
test "unified error message formatting remains stable" {
  let cmd = @argparse.Command("demo", options=[OptionArg("tag", long="tag")])

  inspect(
    @test.expect_error(() => cmd.parse(argv=["--oops"], env=empty_env())),
    content=(
      #|error: unexpected argument '--oops' found
      #|
      #|Usage: demo [options]
      #|
      #|Options:
      #|  -h, --help   Show help information.
      #|  --tag <tag>  
      #|
    ),
  )

  inspect(
    @test.expect_error(() => cmd.parse(argv=["--tag"], env=empty_env())),
    content=(
      #|error: a value is required for '--tag' but none was supplied
      #|
      #|Usage: demo [options]
      #|
      #|Options:
      #|  -h, --help   Show help information.
      #|  --tag <tag>  
      #|
    ),
  )
}

///|
test "unknown short suggestion can be absent" {
  let cmd = @argparse.Command("demo", disable_help_flag=true, options=[
    OptionArg("name", long="name"),
  ])

  inspect(
    @test.expect_error(() => cmd.parse(argv=["-x"], env=empty_env())),
    content=(
      #|error: unexpected argument '-x' found
      #|
      #|Usage: demo [options]
      #|
      #|Options:
      #|  --name <name>  
      #|
    ),
  )
}

///|
test "Debug for argparse enums" {
  @debug.debug_inspect(@argparse.FlagAction::SetTrue, content="SetTrue")
  @debug.debug_inspect(@argparse.FlagAction::Count, content="Count")
  @debug.debug_inspect(@argparse.OptionAction::Set, content="Set")
  @debug.debug_inspect(@argparse.OptionAction::Append, content="Append")
}

///|
test "error typo suggestions exclude hidden subcommands and flags" {
  let hidden_sub_cmd = @argparse.Command("demo", subcommands=[
    Command("serve", about="serve"),
    Command("secret", about="secret", hidden=true),
  ])
  inspect(
    @test.expect_error(() => {
      hidden_sub_cmd.parse(argv=["secrt"], env=empty_env())
    }),
    content=(
      #|error: unexpected value 'secrt' found; no more were expected
      #|
      #|Usage: demo [command]
      #|
      #|Commands:
      #|  serve  serve
      #|  help   Print help for the subcommand(s).
      #|
      #|Options:
      #|  -h, --help  Show help information.
      #|
    ),
  )

  let hidden_flags_cmd = @argparse.Command(
    "demo",
    disable_help_flag=true,
    flags=[
      FlagArg("verbose", short='v', long="verbose"),
      FlagArg("secret", short='s', long="secret", hidden=true),
    ],
    options=[OptionArg("stealth", long="stealth", hidden=true)],
  )
  inspect(
    @test.expect_error(() => {
      hidden_flags_cmd.parse(argv=["--secrt"], env=empty_env())
    }),
    content=(
      #|error: unexpected argument '--secrt' found
      #|
      #|Usage: demo [options]
      #|
      #|Options:
      #|  -v, --verbose  
      #|
    ),
  )
  inspect(
    @test.expect_error(() => {
      hidden_flags_cmd.parse(argv=["--stealt"], env=empty_env())
    }),
    content=(
      #|error: unexpected argument '--stealt' found
      #|
      #|Usage: demo [options]
      #|
      #|Options:
      #|  -v, --verbose  
      #|
    ),
  )

  let hidden_short_only = @argparse.Command("demo", disable_help_flag=true, flags=[
    FlagArg("secret", short='s', long="", hidden=true),
  ])
  inspect(
    @test.expect_error(() => {
      hidden_short_only.parse(argv=["-x"], env=empty_env())
    }),
    content=(
      #|error: unexpected argument '-x' found
      #|
      #|Usage: demo
      #|
      #|Options:
      #|
    ),
  )

  let hidden_before_visible = @argparse.Command(
    "demo",
    disable_help_flag=true,
    flags=[
      FlagArg("secret", short='s', long="secret", hidden=true),
      FlagArg("secure", short='z', long="secure"),
    ],
  )
  inspect(
    @test.expect_error(() => {
      hidden_before_visible.parse(argv=["--secrex"], env=empty_env())
    }),
    content=(
      #|error: unexpected argument '--secrex' found
      #|
      #|  tip: a similar argument exists: '--secure'
      #|
      #|Usage: demo [options]
      #|
      #|Options:
      #|  -z, --secure  
      #|
    ),
  )
  inspect(
    @test.expect_error(() => {
      hidden_before_visible.parse(argv=["-x"], env=empty_env())
    }),
    content=(
      #|error: unexpected argument '-x' found
      #|
      #|  tip: a similar argument exists: '-z'
      #|
      #|Usage: demo [options]
      #|
      #|Options:
      #|  -z, --secure  
      #|
    ),
  )
}

///|
fn[T : Show] render_via_show_trait(value : T) -> String {
  let sb = StringBuilder()
  Show::output(value, sb)
  sb.to_string()
}

///|
test "Show for FlagAction and OptionAction is publicly exported" {
  let flag_actions : Array[@argparse.FlagAction] = [
    SetTrue,
    SetFalse,
    Count,
    Help,
    Version,
  ]
  inspect(
    flag_actions.map(render_via_show_trait).join(", "),
    content="SetTrue, SetFalse, Count, Help, Version",
  )
  inspect(@argparse.FlagAction::SetTrue, content="SetTrue")
  inspect(@argparse.FlagAction::SetFalse, content="SetFalse")
  inspect(@argparse.FlagAction::Count, content="Count")
  inspect(@argparse.FlagAction::Help, content="Help")
  inspect(@argparse.FlagAction::Version, content="Version")

  let option_actions : Array[@argparse.OptionAction] = [Set, Append]
  inspect(
    option_actions.map(render_via_show_trait).join(", "),
    content="Set, Append",
  )
  inspect(@argparse.OptionAction::Set, content="Set")
  inspect(@argparse.OptionAction::Append, content="Append")
}
