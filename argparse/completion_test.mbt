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
test "completion lists argv spellings, kinds and per-occurrence counts" {
  let cmd = @argparse.Command(
    "demo",
    about="A demo",
    version="1.2",
    disable_help_flag=true,
    disable_version_flag=true,
    flags=[
      FlagArg("paint", short='c', long="color", negatable=true),
      FlagArg("quiet", short='q', long="", required=true),
      FlagArg("trace", hidden=true),
    ],
    options=[
      OptionArg(
        "config",
        short='f',
        long="file",
        about="Settings",
        action=Append,
        value_hint=FilePath,
        required=true,
      ),
      OptionArg("format"),
      OptionArg("token", long="", env="TOKEN"),
    ],
  )
  let spec = cmd.completion_spec()
  guard spec
    is { name: "demo", about: Some("A demo"), version: Some("1.2"), .. } else {
    fail("missing command metadata")
  }
  guard spec.args is [paint, quiet, config, format] else {
    fail("expected only visible argv arguments")
  }
  inspect(paint.spellings.join(" "), content="-c --color --no-color")
  assert_true(
    paint
    is {
      kind: Flag,
      required: false,
      min_values: 0,
      max_values: Some(0),
      value_hint: Unspecified,
      ..
    },
  )
  inspect(quiet.spellings.join(" "), content="-q")
  assert_true(quiet.required)
  inspect(config.spellings.join(" "), content="-f --file")
  assert_true(
    config
    is {
      name: "config",
      kind: Option,
      about: Some("Settings"),
      required: true,
      min_values: 1,
      max_values: Some(1),
      value_hint: FilePath,
      ..
    },
  )
  assert_true(format.value_hint is Unspecified)
  let parsed = cmd.parse(argv=["-q", "-f", "a", "--file=b", "--no-color"])
  assert_true(parsed.values is { "config": ["a", "b"], .. })
  assert_true(parsed.flags is { "paint": false, .. })
}

///|
test "completion preserves positional order and distinguishes implicit and open ranges" {
  let cmd = @argparse.Command("demo", disable_help_flag=true, positionals=[
    PositionArg("maybe"),
    PositionArg("internal", hidden=true),
    PositionArg(
      "dest",
      num_args=@argparse.ValueRange::single(),
      value_hint=Directory,
    ),
    PositionArg(
      "files",
      num_args=ValueRange(lower=1, upper=3),
      value_hint=AnyPath,
    ),
    PositionArg("tail", num_args=ValueRange(), value_hint=NoCompletion),
  ])
  let args = cmd.completion_spec().args
  assert_true(
    args.all(arg => arg.kind is Positional && arg.spellings.is_empty()),
  )
  @debug.debug_inspect(
    [
      for arg in args => {
        (arg.name, arg.required, arg.min_values, arg.max_values, arg.value_hint)
      }
    ],
    content=(
      #|[
      #|  ("maybe", false, 0, Some(1), Unspecified),
      #|  ("dest", true, 1, Some(1), Directory),
      #|  ("files", true, 1, Some(3), AnyPath),
      #|  ("tail", false, 0, None, NoCompletion),
      #|]
    ),
  )
}

///|
test "completion inherits globals through visible commands and respects builtin collisions" {
  let cmd = @argparse.Command(
    "demo",
    flags=[
      FlagArg("host", short='h', global=true),
      FlagArg("local"),
      FlagArg("internal", long="version", global=true, hidden=true),
    ],
    options=[OptionArg("dir", global=true, value_hint=Directory)],
    subcommands=[
      Command("secret", hidden=true),
      Command(
        "run",
        version="2",
        about="Run it",
        subcommands=[Command("task", disable_help_flag=true)],
        disable_help_subcommand=true,
      ),
    ],
  )
  let spec = cmd.completion_spec()
  inspect(spec.subcommands.map(sub => sub.name).join(" "), content="run help")
  let run = spec.subcommands[0]
  assert_true(run is { about: Some("Run it"), version: Some("2"), .. })
  inspect(
    run.args.map(arg => arg.spellings.join(" ")).join(" "),
    content="-h --host --dir --help -V",
  )
  guard run.subcommands is [{ name: "task", args: [host, dir], .. }] else {
    fail("expected only globals at task")
  }
  inspect(host.name, content="host")
  assert_true(dir is { name: "dir", value_hint: Directory, .. })
  let help = spec.subcommands[1]
  guard help.subcommands is [{ name: "run", subcommands: [target], .. }] else {
    fail("expected the visible help path")
  }
  inspect(target.name, content="task")
  inspect(
    target.args.map(arg => arg.spellings.join(" ")).join(" "),
    content="--help",
  )
  assert_true(
    cmd.parse_outcome(argv=["help", "run", "task", "--help"]) is Help(_),
  )
}

///|
test "completion keeps accepted aliases only at the override level" {
  let cmd = @argparse.Command(
    "demo",
    options=[OptionArg("out", short='o', long="output", global=true)],
    flags=[
      FlagArg("paint", short='c', long="color", negatable=true, global=true),
    ],
    subcommands=[
      Command(
        "run",
        disable_help_flag=true,
        disable_help_subcommand=true,
        options=[OptionArg("out", short='o', global=true, value_hint=Directory)],
        flags=[
          FlagArg(
            "paint",
            short='c',
            long="paint",
            global=true,
            negatable=true,
            hidden=true,
          ),
        ],
        subcommands=[Command("task", disable_help_flag=true)],
      ),
    ],
  )
  let run = cmd.completion_spec().subcommands[0]
  guard run.args is [color, out] else {
    fail("expected the unshadowed color spellings and one output option")
  }
  inspect(color.spellings.join(" "), content="--color --no-color")
  inspect(out.spellings.join(" "), content="-o --out --output")
  assert_true(out.value_hint is Directory)
  guard run.subcommands[0].args is [task_out] else {
    fail("expected only the overriding option")
  }
  inspect(task_out.spellings.join(" "), content="-o --out")
  let parsed = cmd.parse(argv=["run", "--no-color", "--output", "dest"])
  assert_true(parsed.values is { "out": ["dest"], .. })
  assert_true(parsed.flags is { "paint": false, .. })
}

///|
test "completion includes unclaimed builtin spellings and validates ranges" {
  let cmd = @argparse.Command("demo", version="1")
  let spec = cmd.completion_spec()
  inspect(
    spec.args.map(arg => arg.spellings.join(" ")).join(" "),
    content="-h --help -V --version",
  )
  assert_true(spec.subcommands.is_empty())
  let invalid = @argparse.Command("bad", positionals=[
    PositionArg("input", num_args=ValueRange(lower=2, upper=1)),
  ])
  inspect(
    @test.expect_error(() => invalid.completion_spec()),
    content=(
      #|error: command definition validation failed: max values must be >= min values
    ),
  )
}

///|
test "completion reports the same definition error as parsing even for hidden children" {
  let cmd = @argparse.Command("demo", flags=[FlagArg("config", global=true)], subcommands=[
    Command("hidden", hidden=true, options=[OptionArg("file", long="config")]),
  ])
  let err = @test.expect_error(() => cmd.completion_spec())
  inspect(
    err,
    content=(
      #|error: command definition validation failed: arg 'file' long option --config conflicts with inherited global 'config'
    ),
  )
  guard cmd.parse_outcome(argv=[]) is Failed(parse_err) else {
    fail("expected a definition error")
  }
  assert_eq(err.to_string(), parse_err.to_string())
}
