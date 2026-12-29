# moonbitlang/core/argparse

Declarative argument parsing for MoonBit.

This package is inspired by [`clap`](https://github.com/clap-rs/clap) and keeps a
small, predictable feature set.

`long` defaults to the argument name. Pass `long=""` to disable long alias.
Argument constructors are named `FlagArg` / `OptionArg` / `PositionArg` to
avoid shadowing built-in types like `Option`.

`parse_outcome` parses an explicit `argv` without reading process state, changing
its inputs, printing, exiting, or raising errors. It returns
`ParseOutcome`: `Parsed(matches)`, `Help(text)`, `Version(text)`, or
`Failed(error)`. Help and version text omit the final
newline used for printing. Environment values come only from the optional `env`
map, which defaults to empty.

Use this entry point in embedded programs and tests that must retain control:

```mbt check
///|
test "version request without process effects" {
  let cmd = @argparse.Command("demo", version="1.0.0")
  match @argparse.parse_outcome(cmd, argv=["--version"]) {
    Version(text) => inspect(text, content="1.0.0")
    _ => fail("expected a version request")
  }
}
```

`parse` is the CLI convenience entry point: it defaults to process arguments,
prints and exits with code `0` for help or version requests, and raises errors.


## Quick Start

For tests, snapshotting the failure message is the recommended way to cover
both the parse error and the full contextual help text.

```mbt check
///|
test "basic option + positional success snapshot" {
  let matches = @argparse.parse(
    Command("demo", options=[OptionArg("name")], positionals=[
      PositionArg("target"),
    ]),
    argv=["--name", "alice", "file.txt"],
    env=Map([]),
  )
  @debug.debug_inspect(
    matches.values,
    content=(
      #|{ "name": ["alice"], "target": ["file.txt"] }
    ),
  )
}

///|
test "basic option + positional failure snapshot" {
  let cmd = @argparse.Command("demo", options=[OptionArg("name")], positionals=[
    PositionArg("target"),
  ])
  try cmd.parse(argv=["--bad"], env=Map([])) catch {
    err =>
      inspect(
        err,
        content=(
          #|error: unexpected argument '--bad' found
          #|
          #|Usage: demo [options] [target]
          #|
          #|Arguments:
          #|  target  
          #|
          #|Options:
          #|  -h, --help     Show help information.
          #|  --name <name>  
          #|
        ),
      )
  } noraise {
    _ => panic()
  }
}
```

### Using it for async CLI

You can call `cmd.parse()` directly inside `async fn main`.
On parse failure, argparse automatically prints the error message with full
contextual help text.

```mbt nocheck
///|
async fn main {
  let cmd = @argparse.Command("demo", options=[@argparse.OptionArg("name")], positionals=[
    @argparse.PositionArg("target"),
  ])
  let _ = cmd.parse()
}
```


## Flags And Negation

`flags` stay as `Map[String, Bool]`, so negated flags preserve explicit `false`
states.

```mbt check
///|
test "negatable flag success snapshot" {
  let cmd = @argparse.Command("demo", flags=[FlagArg("cache", negatable=true)])
  inspect(
    cmd.render_help(),
    content=(
      #|Usage: demo [options]
      #|
      #|Options:
      #|  -h, --help    Show help information.
      #|  --[no-]cache  
      #|
    ),
  )

  let parsed = try! cmd.parse(argv=["--no-cache"], env=Map([]))
  @debug.debug_inspect(
    parsed.flags,
    content=(
      #|{ "cache": false }
    ),
  )
}
```

## Subcommands And Globals

```mbt check
///|
test "global count flag success snapshot" {
  let cmd = @argparse.Command(
    "demo",
    flags=[FlagArg("verbose", short='v', action=Count, global=true)],
    subcommands=[Command("run")],
  )

  let parsed = try! cmd.parse(argv=["-v", "run", "-v"], env=Map([]))
  @debug.debug_inspect(
    parsed.flag_counts,
    content=(
      #|{ "verbose": 2 }
    ),
  )
  guard! parsed.subcommand is Some(("run", child))
  @debug.debug_inspect(
    child.flag_counts,
    content=(
      #|{ "verbose": 2 }
    ),
  )
}

///|
test "subcommand context failure snapshot" {
  let cmd = @argparse.Command(
    "demo",
    flags=[FlagArg("verbose", short='v', action=Count, global=true)],
    subcommands=[Command("run")],
  )
  try cmd.parse(argv=["run", "--oops"], env=Map([])) catch {
    err =>
      inspect(
        err,
        content=(
          #|error: unexpected argument '--oops' found
          #|
          #|Usage: demo run [options]
          #|
          #|Options:
          #|  -h, --help     Show help information.
          #|  -v, --verbose  
          #|
        ),
      )
  } noraise {
    _ => panic()
  }
}
```

## Shell Completion

`Command::completion_spec()` returns a read-only description of the visible
command tree, including inherited globals and enabled built-ins. It checks the
same command definition as parsing, without reading process arguments or the
filesystem. Serialize the result or render shell-specific suggestions in the
consumer.

`value_hint` on an option or positional can request `AnyPath`, `FilePath`,
`Directory`, or `NoCompletion`. The default, `Unspecified`, leaves the choice
to the consumer. Hints do not validate input. Counts are per occurrence:
a flag takes zero values, an option (including `Append`) takes one, and a
positional takes its declared range (default zero or one). An explicit
range without an upper bound gives `max_values=None`.

```mbt check
///|
test "offer directories for the destination" {
  let cmd = @argparse.Command(
    "new",
    options=[OptionArg("template", short='t', value_hint=FilePath)],
    positionals=[
      PositionArg(
        "PATH",
        num_args=@argparse.ValueRange::single(),
        value_hint=Directory,
      ),
    ],
  )
  let spec = cmd.completion_spec()
  let dirs = spec.args.filter(arg => arg.value_hint is Directory)
  inspect(dirs.map(arg => arg.name).join(" "), content="PATH")
}
```

## Value Sources (argv > env > default_values)

Value precedence is `argv > env > default_values`.

```mbt check
///|
test "value source precedence snapshots" {
  let cmd = @argparse.Command("demo", options=[
    OptionArg("level", env="LEVEL", default_values=["1"]),
  ])

  inspect(
    cmd.render_help(),
    content=(
      #|Usage: demo [options]
      #|
      #|Options:
      #|  -h, --help       Show help information.
      #|  --level <level>  [env: LEVEL] [default: 1]
      #|
    ),
  )

  let from_default = try! cmd.parse(argv=[], env=Map([]))
  @debug.debug_inspect(
    from_default.values,
    content=(
      #|{ "level": ["1"] }
    ),
  )
  @debug.debug_inspect(
    from_default.sources,
    content=(
      #|{ "level": Default }
    ),
  )

  let from_env = try! cmd.parse(argv=[], env={ "LEVEL": "2" })
  @debug.debug_inspect(
    from_env.values,
    content=(
      #|{ "level": ["2"] }
    ),
  )
  @debug.debug_inspect(
    from_env.sources,
    content=(
      #|{ "level": Env }
    ),
  )

  let from_argv = try! cmd.parse(argv=["--level", "3"], env={ "LEVEL": "2" })
  @debug.debug_inspect(
    from_argv.values,
    content=(
      #|{ "level": ["3"] }
    ),
  )
  @debug.debug_inspect(
    from_argv.sources,
    content=(
      #|{ "level": Argv }
    ),
  )
}
```

## Input Forms

```mbt check
///|
test "option input forms snapshot" {
  let cmd = @argparse.Command("demo", options=[OptionArg("count", short='c')])

  inspect(
    cmd.render_help(),
    content=(
      #|Usage: demo [options]
      #|
      #|Options:
      #|  -h, --help           Show help information.
      #|  -c, --count <count>  
      #|
    ),
  )

  let long_split = try! cmd.parse(argv=["--count", "2"], env=Map([]))
  @debug.debug_inspect(
    long_split.values,
    content=(
      #|{ "count": ["2"] }
    ),
  )

  let long_inline = try! cmd.parse(argv=["--count=3"], env=Map([]))
  @debug.debug_inspect(
    long_inline.values,
    content=(
      #|{ "count": ["3"] }
    ),
  )

  let short_split = try! cmd.parse(argv=["-c", "4"], env=Map([]))
  @debug.debug_inspect(
    short_split.values,
    content=(
      #|{ "count": ["4"] }
    ),
  )

  let short_attached = try! cmd.parse(argv=["-c5"], env=Map([]))
  @debug.debug_inspect(
    short_attached.values,
    content=(
      #|{ "count": ["5"] }
    ),
  )
}

///|
test "double-dash separator snapshot" {
  let cmd = @argparse.Command("demo", positionals=[
    PositionArg("tail", num_args=ValueRange(lower=0), allow_hyphen_values=true),
  ])
  let parsed = try! cmd.parse(argv=["--", "--x", "-y"], env=Map([]))
  @debug.debug_inspect(
    parsed.values,
    content=(
      #|{ "tail": ["--x", "-y"] }
    ),
  )
}
```

## Constraints And Policies

`parse` raises a single display-ready error string that includes the error and
full contextual help.

```mbt check
///|
test "requires relationship success and failure snapshots" {
  let cmd = @argparse.Command("demo", options=[
    OptionArg("mode", requires=["config"]),
    OptionArg("config"),
  ])

  let ok = try! cmd.parse(
    argv=["--mode", "fast", "--config", "cfg.toml"],
    env=Map([]),
  )
  @debug.debug_inspect(
    ok.values,
    content=(
      #|{ "mode": ["fast"], "config": ["cfg.toml"] }
    ),
  )

  try cmd.parse(argv=["--mode", "fast"], env=Map([])) catch {
    err =>
      inspect(
        err,
        content=(
          #|error: the following required argument was not provided: 'config' (required by 'mode')
          #|
          #|Usage: demo [options]
          #|
          #|Options:
          #|  -h, --help         Show help information.
          #|  --mode <mode>      
          #|  --config <config>  
          #|
        ),
      )
  } noraise {
    _ => panic()
  }
}

///|
test "arg group required and exclusive failure snapshot" {
  let cmd = @argparse.Command(
    "demo",
    groups=[
      ArgGroup("mode", required=true, multiple=false, args=["fast", "slow"]),
    ],
    flags=[FlagArg("fast"), FlagArg("slow")],
  )

  try cmd.parse(argv=[], env=Map([])) catch {
    err =>
      inspect(
        err,
        content=(
          #|error: the following required arguments were not provided:
          #|  <--fast|--slow>
          #|
          #|Usage: demo [options]
          #|
          #|Options:
          #|  -h, --help  Show help information.
          #|  --fast      
          #|  --slow      
          #|
          #|Groups:
          #|  mode [required] [exclusive]  --fast, --slow
          #|
        ),
      )
  } noraise {
    _ => panic()
  }
}

///|
test "subcommand required policy failure snapshot" {
  let cmd = @argparse.Command("demo", subcommand_required=true, subcommands=[
    Command("echo"),
  ])

  try cmd.parse(argv=[], env=Map([])) catch {
    err =>
      inspect(
        err,
        content=(
          #|error: the following required argument was not provided: 'subcommand'
          #|
          #|Usage: demo <command>
          #|
          #|Commands:
          #|  echo  
          #|  help  Print help for the subcommand(s).
          #|
          #|Options:
          #|  -h, --help  Show help information.
          #|
        ),
      )
  } noraise {
    _ => panic()
  }
}
```

```mbt check
///|
test "conflicts_with success and failure snapshots" {
  let cmd = @argparse.Command("demo", flags=[
    FlagArg("verbose", conflicts_with=["quiet"]),
    FlagArg("quiet"),
  ])

  let ok = try! cmd.parse(argv=["--verbose"], env=Map([]))
  @debug.debug_inspect(
    ok.flags,
    content=(
      #|{ "verbose": true }
    ),
  )

  try cmd.parse(argv=["--verbose", "--quiet"], env=Map([])) catch {
    err =>
      inspect(
        err,
        content=(
          #|error: conflicting arguments: verbose and quiet
          #|
          #|Usage: demo [options]
          #|
          #|Options:
          #|  -h, --help  Show help information.
          #|  --verbose   
          #|  --quiet     
          #|
        ),
      )
  } noraise {
    _ => panic()
  }
}
```

## PositionArg Value Ranges

Positionals are parsed in declaration order (no explicit index).

```mbt check
///|
test "bounded non-last positional success snapshot" {
  let cmd = @argparse.Command("demo", positionals=[
    PositionArg("first", num_args=ValueRange(lower=1, upper=2)),
    PositionArg("second", num_args=@argparse.ValueRange::single()),
  ])

  let parsed = try! cmd.parse(argv=["a", "b", "c"], env=Map([]))
  @debug.debug_inspect(
    parsed.values,
    content=(
      #|{ "first": ["a", "b"], "second": ["c"] }
    ),
  )
}

///|
test "bounded non-last positional failure snapshot" {
  let cmd = @argparse.Command("demo", positionals=[
    PositionArg("first", num_args=ValueRange(lower=1, upper=2)),
    PositionArg("second", num_args=@argparse.ValueRange::single()),
  ])
  try cmd.parse(argv=["a", "b", "c", "d"], env=Map([])) catch {
    err =>
      inspect(
        err,
        content=(
          #|error: unexpected value 'd' for '<second>' found; no more were expected
          #|
          #|Usage: demo <first...> <second>
          #|
          #|Arguments:
          #|  first...  
          #|  second    
          #|
          #|Options:
          #|  -h, --help  Show help information.
          #|
        ),
      )
  } noraise {
    _ => panic()
  }
}
```

```mbt check
///|
let cmd : @argparse.Command = Command(
  "wrap",
  options=[OptionArg("config"), OptionArg("mode")],
  positionals=[
    PositionArg(
      "child_argv",
      num_args=ValueRange(lower=0),
      allow_hyphen_values=true,
    ),
  ],
)

///|
test "positional passthrough keeps child argv after double-dash snapshot" {
  let parsed = try! cmd.parse(
    argv=[
      "--config", "cfg.toml", "--", "child", "--mode", "fast", "--", "--flag",
    ],
    env=Map([]),
  )
  @debug.debug_inspect(
    parsed.values,
    content=(
      #|{
      #|  "config": ["cfg.toml"],
      #|  "child_argv": ["child", "--mode", "fast", "--", "--flag"],
      #|}
    ),
  )
}

///|
test "without separator outer parser still consumes its own option names snapshot" {
  let parsed = try! cmd.parse(
    argv=["--config", "cfg.toml", "child", "--mode", "fast"],
    env=Map([]),
  )
  @debug.debug_inspect(
    parsed.values,
    content=(
      #|{ "config": ["cfg.toml"], "mode": ["fast"], "child_argv": ["child"] }
    ),
  )
}
```
