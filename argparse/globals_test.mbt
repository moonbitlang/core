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
test "global option merges parent and child values" {
  let child = @argparse.Command("run")
  let cmd = @argparse.Command(
    "demo",
    options=[
      OptionArg(
        "profile",
        short='p',
        long="profile",
        action=Append,
        global=true,
      ),
    ],
    subcommands=[child],
  )

  let matches = cmd.parse(
    argv=["--profile", "parent", "run", "--profile", "child"],
    env=empty_env(),
  ) catch {
    _ => panic()
  }
  assert_true(matches.values is { "profile": ["parent", "child"], .. })
  assert_true(matches.sources is { "profile": Argv, .. })
  assert_true(
    matches.subcommand is Some(("run", sub)) &&
    sub.values is { "profile": ["parent", "child"], .. },
  )
}

///|
test "global requires is validated after parent-child merge" {
  let cmd = @argparse.Command(
    "demo",
    options=[
      OptionArg("mode", long="mode", requires=["config"], global=true),
      OptionArg("config", long="config", global=true),
    ],
    subcommands=[Command("run")],
  )

  let parsed = cmd.parse(
    argv=["--config", "a.toml", "run", "--mode", "fast"],
    env=empty_env(),
  ) catch {
    _ => panic()
  }
  assert_true(
    parsed.values is { "config": ["a.toml"], "mode": ["fast"], .. } &&
    parsed.subcommand is Some(("run", sub)) &&
    sub.values is { "config": ["a.toml"], "mode": ["fast"], .. },
  )
}

///|
test "global append keeps parent argv over child env/default" {
  let child = @argparse.Command("run")
  let cmd = @argparse.Command(
    "demo",
    options=[
      OptionArg(
        "profile",
        long="profile",
        action=Append,
        env="PROFILE",
        default_values=["def"],
        global=true,
      ),
    ],
    subcommands=[child],
  )

  let matches = cmd.parse(argv=["--profile", "parent", "run"], env={
    "PROFILE": "env",
  }) catch {
    _ => panic()
  }
  assert_true(matches.values is { "profile": ["parent"], .. })
  assert_true(matches.sources is { "profile": Argv, .. })
  assert_true(
    matches.subcommand is Some(("run", sub)) &&
    sub.values is { "profile": ["parent"], .. } &&
    sub.sources is { "profile": Argv, .. },
  )
}

///|
test "global scalar keeps parent argv over child env/default" {
  let child = @argparse.Command("run")
  let cmd = @argparse.Command(
    "demo",
    options=[
      OptionArg(
        "profile",
        long="profile",
        env="PROFILE",
        default_values=["def"],
        global=true,
      ),
    ],
    subcommands=[child],
  )

  let matches = cmd.parse(argv=["--profile", "parent", "run"], env={
    "PROFILE": "env",
  }) catch {
    _ => panic()
  }
  assert_true(matches.values is { "profile": ["parent"], .. })
  assert_true(matches.sources is { "profile": Argv, .. })
  assert_true(
    matches.subcommand is Some(("run", sub)) &&
    sub.values is { "profile": ["parent"], .. } &&
    sub.sources is { "profile": Argv, .. },
  )
}

///|
test "global count merges parent and child occurrences" {
  let child = @argparse.Command("run")
  let cmd = @argparse.Command(
    "demo",
    flags=[FlagArg("verbose", short='v', action=Count, global=true)],
    subcommands=[child],
  )

  let matches = cmd.parse(argv=["-v", "run", "-v", "-v"], env=empty_env()) catch {
    _ => panic()
  }
  assert_true(matches.flag_counts is { "verbose": 3, .. })
  assert_true(
    matches.subcommand is Some(("run", sub)) &&
    sub.flag_counts is { "verbose": 3, .. },
  )
}

///|
test "global count keeps parent argv over child env fallback" {
  let child = @argparse.Command("run")
  let cmd = @argparse.Command(
    "demo",
    flags=[
      FlagArg(
        "verbose",
        short='v',
        long="verbose",
        action=Count,
        env="VERBOSE",
        global=true,
      ),
    ],
    subcommands=[child],
  )

  let matches = cmd.parse(argv=["-v", "run"], env={ "VERBOSE": "1" }) catch {
    _ => panic()
  }
  assert_true(matches.flag_counts is { "verbose": 1, .. })
  assert_true(matches.sources is { "verbose": Argv, .. })
  assert_true(
    matches.subcommand is Some(("run", sub)) &&
    sub.flag_counts is { "verbose": 1, .. } &&
    sub.sources is { "verbose": Argv, .. },
  )
}

///|
test "global flag keeps parent argv over child env fallback" {
  let child = @argparse.Command("run")
  let cmd = @argparse.Command(
    "demo",
    flags=[FlagArg("verbose", long="verbose", env="VERBOSE", global=true)],
    subcommands=[child],
  )

  let matches = cmd.parse(argv=["--verbose", "run"], env={ "VERBOSE": "0" }) catch {
    _ => panic()
  }
  assert_true(matches.flags is { "verbose": true, .. })
  assert_true(matches.sources is { "verbose": Argv, .. })
  assert_true(
    matches.subcommand is Some(("run", sub)) &&
    sub.flags is { "verbose": true, .. } &&
    sub.sources is { "verbose": Argv, .. },
  )
}

///|
test "global count source keeps env across subcommand merge" {
  let child = @argparse.Command("run")
  let cmd = @argparse.Command(
    "demo",
    flags=[
      FlagArg(
        "verbose",
        short='v',
        long="verbose",
        action=Count,
        env="VERBOSE",
        global=true,
      ),
    ],
    subcommands=[child],
  )

  let matches = cmd.parse(argv=["run"], env={ "VERBOSE": "1" }) catch {
    _ => panic()
  }
  assert_true(matches.flags is { "verbose": true, .. })
  assert_true(matches.flag_counts is { "verbose": 1, .. })
  assert_true(matches.sources is { "verbose": Env, .. })
  assert_true(
    matches.subcommand is Some(("run", sub)) &&
    sub.flag_counts is { "verbose": 1, .. } &&
    sub.sources is { "verbose": Env, .. },
  )
}

///|
test "global value from child default is merged back to parent" {
  let cmd = @argparse.Command(
    "demo",
    options=[
      OptionArg("mode", long="mode", default_values=["safe"], global=true),
      OptionArg("unused", long="unused", global=true),
    ],
    subcommands=[Command("run")],
  )

  let parsed = cmd.parse(argv=["run"], env=empty_env()) catch { _ => panic() }
  assert_true(parsed.values is { "mode": ["safe"], "unused"? : None, .. })
  assert_true(parsed.sources is { "mode": Default, .. })
  assert_true(
    parsed.subcommand is Some(("run", sub)) &&
    sub.values is { "mode": ["safe"], .. } &&
    sub.sources is { "mode": Default, .. },
  )
}

///|
test "env-only global is propagated to nested subcommand matches" {
  let cmd = @argparse.Command(
    "demo",
    options=[OptionArg("level", long="", env="LEVEL", global=true)],
    subcommands=[Command("run", subcommands=[Command("leaf")])],
  )

  let parsed = cmd.parse(argv=["run", "leaf"], env={ "LEVEL": "5" }) catch {
    _ => panic()
  }
  assert_true(parsed.values is { "level": ["5"], .. })
  assert_true(parsed.sources is { "level": Env, .. })
  assert_true(
    parsed.subcommand is Some(("run", sub_run)) &&
    sub_run.values is { "level": ["5"], .. } &&
    sub_run.sources is { "level": Env, .. } &&
    sub_run.subcommand is Some(("leaf", sub_leaf)) &&
    sub_leaf.values is { "level": ["5"], .. } &&
    sub_leaf.sources is { "level": Env, .. },
  )
}

///|
test "child global arg with inherited global name updates parent global" {
  let cmd = @argparse.Command(
    "demo",
    options=[
      OptionArg("mode", long="mode", default_values=["safe"], global=true),
    ],
    subcommands=[
      Command("run", options=[OptionArg("mode", long="mode", global=true)]),
    ],
  )

  let parsed = cmd.parse(argv=["run", "--mode", "fast"], env=empty_env()) catch {
    _ => panic()
  }
  assert_true(parsed.values is { "mode": ["fast"], .. })
  assert_true(parsed.sources is { "mode": Argv, .. })
  assert_true(
    parsed.subcommand is Some(("run", sub)) &&
    sub.values is { "mode": ["fast"], .. } &&
    sub.sources is { "mode": Argv, .. },
  )
}

///|
test "child global override env/default win over inherited definition" {
  let cmd = @argparse.Command(
    "demo",
    options=[
      OptionArg(
        "mode",
        long="mode",
        env="ROOT_MODE",
        default_values=["safe"],
        global=true,
      ),
    ],
    subcommands=[
      Command("run", options=[
        OptionArg(
          "mode",
          long="mode",
          env="RUN_MODE",
          default_values=["fast"],
          global=true,
        ),
      ]),
    ],
  )

  let from_env = cmd.parse(argv=["run"], env={
    "ROOT_MODE": "root-env",
    "RUN_MODE": "run-env",
  }) catch {
    _ => panic()
  }
  assert_true(from_env.values is { "mode": ["run-env"], .. })
  assert_true(from_env.sources is { "mode": Env, .. })
  assert_true(
    from_env.subcommand is Some(("run", sub)) &&
    sub.values is { "mode": ["run-env"], .. } &&
    sub.sources is { "mode": Env, .. },
  )

  let from_default = cmd.parse(argv=["run"], env=Map([])) catch { _ => panic() }
  assert_true(from_default.values is { "mode": ["fast"], .. })
  assert_true(from_default.sources is { "mode": Default, .. })
  assert_true(
    from_default.subcommand is Some(("run", sub)) &&
    sub.values is { "mode": ["fast"], .. } &&
    sub.sources is { "mode": Default, .. },
  )
}

///|
test "inherited argv global satisfies child required global override" {
  let cmd = @argparse.Command(
    "demo",
    options=[OptionArg("mode", long="mode", global=true)],
    subcommands=[
      Command("run", options=[
        OptionArg("mode", long="mode", required=true, global=true),
      ]),
    ],
  )

  let parsed = cmd.parse(argv=["--mode", "fast", "run"], env=empty_env()) catch {
    _ => panic()
  }
  assert_true(parsed.values is { "mode": ["fast"], .. })
  assert_true(parsed.sources is { "mode": Argv, .. })
  assert_true(
    parsed.subcommand is Some(("run", sub)) &&
    sub.values is { "mode": ["fast"], .. } &&
    sub.sources is { "mode": Argv, .. },
  )
}

///|
test "global append env value from child is merged back to parent" {
  let cmd = @argparse.Command(
    "demo",
    options=[
      OptionArg("tag", long="tag", action=Append, env="TAG", global=true),
    ],
    subcommands=[Command("run")],
  )

  let parsed = cmd.parse(argv=["run"], env={ "TAG": "env-tag" }) catch {
    _ => panic()
  }
  assert_true(parsed.values is { "tag": ["env-tag"], .. })
  assert_true(parsed.sources is { "tag": Env, .. })
  assert_true(
    parsed.subcommand is Some(("run", sub)) &&
    sub.values is { "tag": ["env-tag"], .. } &&
    sub.sources is { "tag": Env, .. },
  )
}

///|
test "global flag set in child argv is merged back to parent" {
  let cmd = @argparse.Command(
    "demo",
    flags=[FlagArg("verbose", long="verbose", global=true)],
    subcommands=[Command("run")],
  )

  let parsed = cmd.parse(argv=["run", "--verbose"], env=empty_env()) catch {
    _ => panic()
  }
  assert_true(parsed.flags is { "verbose": true, .. })
  assert_true(parsed.sources is { "verbose": Argv, .. })
  assert_true(
    parsed.subcommand is Some(("run", sub)) &&
    sub.flags is { "verbose": true, .. } &&
    sub.sources is { "verbose": Argv, .. },
  )
}

///|
test "global count negation after subcommand resets merged state" {
  let cmd = @argparse.Command(
    "demo",
    flags=[
      FlagArg(
        "verbose",
        long="verbose",
        action=Count,
        negatable=true,
        global=true,
      ),
    ],
    subcommands=[Command("run")],
  )

  let parsed = cmd.parse(
    argv=["--verbose", "run", "--no-verbose"],
    env=empty_env(),
  ) catch {
    _ => panic()
  }
  assert_true(parsed.flags is { "verbose": false, .. })
  assert_true(parsed.flag_counts.get("verbose") is None)
  assert_true(parsed.sources is { "verbose": Argv, .. })
  assert_true(
    parsed.subcommand is Some(("run", sub)) &&
    sub.flags is { "verbose": false, .. } &&
    sub.flag_counts.get("verbose") is None &&
    sub.sources is { "verbose": Argv, .. },
  )
}

///|
test "global set option rejects duplicate occurrences across subcommands" {
  let cmd = @argparse.Command(
    "demo",
    options=[OptionArg("mode", long="mode", global=true)],
    subcommands=[Command("run")],
  )
  inspect(
    @test.expect_error(() => {
      cmd.parse(argv=["--mode", "a", "run", "--mode", "b"], env=empty_env())
    }),
    content=(
      #|error: argument '--mode' cannot be used multiple times
      #|
      #|Usage: demo [options] [command]
      #|
      #|Commands:
      #|  run   
      #|  help  Print help for the subcommand(s).
      #|
      #|Options:
      #|  -h, --help     Show help information.
      #|  --mode <mode>  
      #|
    ),
  )
}

///|
test "nested subcommands inherit finalized globals from ancestors" {
  let leaf = @argparse.Command("leaf")
  let mid = @argparse.Command("mid", subcommands=[leaf])
  let cmd = @argparse.Command(
    "demo",
    flags=[FlagArg("verbose", long="verbose", global=true)],
    subcommands=[mid],
  )

  let parsed = cmd.parse(argv=["--verbose", "mid", "leaf"], env=empty_env()) catch {
    _ => panic()
  }
  assert_true(parsed.flags is { "verbose": true, .. })
  assert_true(
    parsed.subcommand is Some(("mid", mid_matches)) &&
    mid_matches.flags is { "verbose": true, .. } &&
    mid_matches.subcommand is Some(("leaf", leaf_matches)) &&
    leaf_matches.flags is { "verbose": true, .. } &&
    leaf_matches.sources is { "verbose": Argv, .. },
  )
}

///|
test "nested global override deduplicates count merge by name" {
  let leaf = @argparse.Command("leaf")
  let mid = @argparse.Command(
    "mid",
    flags=[FlagArg("verbose", long="verbose", action=Count, global=true)],
    subcommands=[leaf],
  )
  let root = @argparse.Command(
    "root",
    flags=[FlagArg("verbose", long="verbose", action=Count, global=true)],
    subcommands=[mid],
  )

  let parsed = root.parse(argv=["mid", "leaf", "--verbose"], env=empty_env()) catch {
    _ => panic()
  }
  assert_true(parsed.flag_counts is { "verbose": 1, .. })
  assert_true(
    parsed.subcommand is Some(("mid", sub_mid)) &&
    sub_mid.flag_counts is { "verbose": 1, .. } &&
    sub_mid.subcommand is Some(("leaf", sub_leaf)) &&
    sub_leaf.flag_counts is { "verbose": 1, .. },
  )
}

///|
test "nested global override keeps single set value without false duplicate error" {
  let leaf = @argparse.Command("leaf")
  let mid = @argparse.Command(
    "mid",
    options=[OptionArg("mode", long="mode", global=true)],
    subcommands=[leaf],
  )
  let root = @argparse.Command(
    "root",
    options=[OptionArg("mode", long="mode", global=true)],
    subcommands=[mid],
  )

  let parsed = root.parse(
    argv=["mid", "leaf", "--mode", "fast"],
    env=empty_env(),
  ) catch {
    _ => panic()
  }
  assert_true(parsed.values is { "mode": ["fast"], .. })
  assert_true(
    parsed.subcommand is Some(("mid", sub_mid)) &&
    sub_mid.values is { "mode": ["fast"], .. } &&
    sub_mid.subcommand is Some(("leaf", sub_leaf)) &&
    sub_leaf.values is { "mode": ["fast"], .. },
  )
}

///|
test "compatible global flag can be redeclared in a subcommand" {
  let cmd = @argparse.Command(
    "demo",
    flags=[FlagArg("v", short='v', long="", global=true)],
    subcommands=[
      Command("child", flags=[FlagArg("v", short='v', long="", global=true)]),
    ],
  )
  let parsed = cmd.parse(argv=["-v", "child"], env=empty_env()) catch {
    _ => panic()
  }
  assert_true(parsed.flags is { "v": true, .. })
  assert_true(
    parsed.subcommand is Some(("child", sub)) && sub.flags is { "v": true, .. },
  )
}

///|
test "global set option used in both parent and child argv conflicts" {
  let cmd = @argparse.Command(
    "demo",
    options=[OptionArg("mode", short='m', long="", global=true)],
    subcommands=[Command("run")],
  )
  inspect(
    @test.expect_error(() => {
      cmd.parse(argv=["-m", "a", "run", "-m", "b"], env=empty_env())
    }),
    content=(
      #|error: argument '-m' cannot be used multiple times
      #|
      #|Usage: demo [options] [command]
      #|
      #|Commands:
      #|  run   
      #|  help  Print help for the subcommand(s).
      #|
      #|Options:
      #|  -h, --help  Show help information.
      #|  -m <mode>   
      #|
    ),
  )
}

///|
/// Renders the state of global `name` at every matches level, root first.
fn nested_global_levels(
  cmd : @argparse.Command,
  name : String,
  argv : Array[String],
) -> String {
  let parsed = cmd.parse(argv~, env=empty_env()) catch {
    err => return "\{"\{err}".split("\n").next().unwrap_or("")}"
  }
  let levels = []
  let mut current = Some(parsed)
  while current is Some(m) {
    let level = match
      (m.flags.get(name), m.flag_counts.get(name), m.values.get(name)) {
      (Some(flag), None, _) => "\{flag}"
      (Some(flag), Some(count), _) => "\{flag} x\{count}"
      (None, _, Some(values)) => values.join(",")
      (None, _, None) => "-"
    }
    levels.push(level)
    current = match m.subcommand {
      Some((_, sub)) => Some(sub)
      None => None
    }
  }
  levels.join(" | ")
}

///|
/// Parses each row with `root > mid` when it does not mention `leaf`, and with
/// `root > mid > leaf` otherwise; the global is declared on `root` only.
fn nested_global_table(
  name : String,
  rows : Array[Array[String]],
  flags~ : Array[@argparse.FlagArg] = [],
  options~ : Array[@argparse.OptionArg] = [],
) -> String {
  let one_level = @argparse.Command("root", flags~, options~, subcommands=[
    Command("mid"),
  ])
  let two_levels = @argparse.Command("root", flags~, options~, subcommands=[
    Command("mid", subcommands=[Command("leaf")]),
  ])
  let lines = []
  for argv in rows {
    let cmd = if argv.contains("leaf") { two_levels } else { one_level }
    lines.push("\{argv.join(" ")} => \{nested_global_levels(cmd, name, argv)}")
  }
  lines.join("\n")
}

///|
test "global flags merge across one and two subcommand levels" {
  let rows = [
    ["-v", "mid"],
    ["-v", "-v", "mid"],
    ["mid", "-v"],
    ["-v", "mid", "-v"],
    ["-v", "mid", "leaf"],
    ["-v", "-v", "mid", "leaf"],
    ["mid", "-v", "leaf"],
    ["mid", "leaf", "-v"],
    ["-v", "mid", "-v", "leaf"],
    ["-v", "mid", "leaf", "-v"],
    ["mid", "-v", "leaf", "-v"],
    ["-v", "mid", "-v", "leaf", "-v"],
    ["mid", "leaf"],
  ]
  inspect(
    nested_global_table("v", rows, flags=[
      FlagArg("v", short='v', long="", action=Count, global=true),
    ]),
    content=(
      #|-v mid => true x1 | true x1
      #|-v -v mid => true x2 | true x2
      #|mid -v => true x1 | true x1
      #|-v mid -v => true x2 | true x2
      #|-v mid leaf => true x1 | true x1 | true x1
      #|-v -v mid leaf => true x2 | true x2 | true x2
      #|mid -v leaf => true x1 | true x1 | true x1
      #|mid leaf -v => true x1 | true x1 | true x1
      #|-v mid -v leaf => true x2 | true x2 | true x2
      #|-v mid leaf -v => true x2 | true x2 | true x2
      #|mid -v leaf -v => true x2 | true x2 | true x2
      #|-v mid -v leaf -v => true x3 | true x3 | true x3
      #|mid leaf => - | - | -
    ),
  )
  inspect(
    nested_global_table("v", rows, flags=[
      FlagArg("v", short='v', long="", action=SetTrue, global=true),
    ]),
    content=(
      #|-v mid => true | true
      #|-v -v mid => true | true
      #|mid -v => true | true
      #|-v mid -v => true | true
      #|-v mid leaf => true | true | true
      #|-v -v mid leaf => true | true | true
      #|mid -v leaf => true | true | true
      #|mid leaf -v => true | true | true
      #|-v mid -v leaf => true | true | true
      #|-v mid leaf -v => true | true | true
      #|mid -v leaf -v => true | true | true
      #|-v mid -v leaf -v => true | true | true
      #|mid leaf => - | - | -
    ),
  )
  inspect(
    nested_global_table("v", rows, flags=[
      FlagArg("v", short='v', long="", action=SetFalse, global=true),
    ]),
    content=(
      #|-v mid => false | false
      #|-v -v mid => false | false
      #|mid -v => false | false
      #|-v mid -v => false | false
      #|-v mid leaf => false | false | false
      #|-v -v mid leaf => false | false | false
      #|mid -v leaf => false | false | false
      #|mid leaf -v => false | false | false
      #|-v mid -v leaf => false | false | false
      #|-v mid leaf -v => false | false | false
      #|mid -v leaf -v => false | false | false
      #|-v mid -v leaf -v => false | false | false
      #|mid leaf => - | - | -
    ),
  )
}

///|
test "global options merge across one and two subcommand levels" {
  let rows = [
    ["-m", "a", "mid"],
    ["mid", "-m", "b"],
    ["-m", "a", "mid", "-m", "b"],
    ["-m", "a", "mid", "leaf"],
    ["mid", "-m", "b", "leaf"],
    ["mid", "leaf", "-m", "c"],
    ["-m", "a", "mid", "-m", "b", "leaf"],
    ["-m", "a", "mid", "leaf", "-m", "c"],
    ["mid", "-m", "b", "leaf", "-m", "c"],
    ["-m", "a", "mid", "-m", "b", "leaf", "-m", "c"],
    ["mid", "leaf"],
  ]
  inspect(
    nested_global_table("m", rows, options=[
      OptionArg("m", short='m', long="", global=true),
    ]),
    content=(
      #|-m a mid => a | a
      #|mid -m b => b | b
      #|-m a mid -m b => error: argument '-m' cannot be used multiple times
      #|-m a mid leaf => a | a | a
      #|mid -m b leaf => b | b | b
      #|mid leaf -m c => c | c | c
      #|-m a mid -m b leaf => error: argument '-m' cannot be used multiple times
      #|-m a mid leaf -m c => error: argument '-m' cannot be used multiple times
      #|mid -m b leaf -m c => error: argument '-m' cannot be used multiple times
      #|-m a mid -m b leaf -m c => error: argument '-m' cannot be used multiple times
      #|mid leaf => - | - | -
    ),
  )
  inspect(
    nested_global_table("m", rows, options=[
      OptionArg("m", short='m', long="", action=Append, global=true),
    ]),
    content=(
      #|-m a mid => a | a
      #|mid -m b => b | b
      #|-m a mid -m b => a,b | a,b
      #|-m a mid leaf => a | a | a
      #|mid -m b leaf => b | b | b
      #|mid leaf -m c => c | c | c
      #|-m a mid -m b leaf => a,b | a,b | a,b
      #|-m a mid leaf -m c => a,c | a,c | a,c
      #|mid -m b leaf -m c => b,c | b,c | b,c
      #|-m a mid -m b leaf -m c => a,b,c | a,b,c | a,b,c
      #|mid leaf => - | - | -
    ),
  )
}

///|
test "global flag negation followed by occurrences across subcommand levels" {
  let rows = [
    ["-v", "--no-v", "-v", "mid"],
    ["-v", "mid", "--no-v"],
    ["--no-v", "mid", "-v"],
    ["-v", "mid", "--no-v", "-v"],
    ["-v", "mid", "--no-v", "leaf"],
    ["-v", "mid", "leaf", "--no-v"],
    ["--no-v", "mid", "leaf", "-v"],
    ["-v", "mid", "--no-v", "-v", "leaf"],
    ["-v", "mid", "leaf", "--no-v", "-v"],
    ["-v", "-v", "mid", "--no-v", "leaf", "-v"],
    ["-v", "mid", "-v", "leaf", "--no-v", "-v"],
  ]
  inspect(
    nested_global_table("v", rows, flags=[
      FlagArg(
        "v",
        short='v',
        long="v",
        action=Count,
        negatable=true,
        global=true,
      ),
    ]),
    content=(
      #|-v --no-v -v mid => true x1 | true x1
      #|-v mid --no-v => false | false
      #|--no-v mid -v => true x1 | true x1
      #|-v mid --no-v -v => true x1 | true x1
      #|-v mid --no-v leaf => false | false | false
      #|-v mid leaf --no-v => false | false | false
      #|--no-v mid leaf -v => true x1 | true x1 | true x1
      #|-v mid --no-v -v leaf => true x1 | true x1 | true x1
      #|-v mid leaf --no-v -v => true x1 | true x1 | true x1
      #|-v -v mid --no-v leaf -v => true x1 | true x1 | true x1
      #|-v mid -v leaf --no-v -v => true x1 | true x1 | true x1
    ),
  )
  inspect(
    nested_global_table("v", rows, flags=[
      FlagArg(
        "v",
        short='v',
        long="v",
        action=SetTrue,
        negatable=true,
        global=true,
      ),
    ]),
    content=(
      #|-v --no-v -v mid => true | true
      #|-v mid --no-v => false | false
      #|--no-v mid -v => true | true
      #|-v mid --no-v -v => true | true
      #|-v mid --no-v leaf => false | false | false
      #|-v mid leaf --no-v => false | false | false
      #|--no-v mid leaf -v => true | true | true
      #|-v mid --no-v -v leaf => true | true | true
      #|-v mid leaf --no-v -v => true | true | true
      #|-v -v mid --no-v leaf -v => true | true | true
      #|-v mid -v leaf --no-v -v => true | true | true
    ),
  )
  inspect(
    nested_global_table("v", rows, flags=[
      FlagArg(
        "v",
        short='v',
        long="v",
        action=SetFalse,
        negatable=true,
        global=true,
      ),
    ]),
    content=(
      #|-v --no-v -v mid => false | false
      #|-v mid --no-v => true | true
      #|--no-v mid -v => false | false
      #|-v mid --no-v -v => false | false
      #|-v mid --no-v leaf => true | true | true
      #|-v mid leaf --no-v => true | true | true
      #|--no-v mid leaf -v => false | false | false
      #|-v mid --no-v -v leaf => false | false | false
      #|-v mid leaf --no-v -v => false | false | false
      #|-v -v mid --no-v leaf -v => false | false | false
      #|-v mid -v leaf --no-v -v => false | false | false
    ),
  )
}

///|
test "nested global count negation in other command shapes" {
  let count_flag = @argparse.FlagArg(
    "v",
    short='v',
    long="v",
    action=Count,
    negatable=true,
    global=true,
  )
  // Declared global on `mid`, parsed through three levels below the root.
  let mid_global = @argparse.Command("root", subcommands=[
    Command("mid", flags=[count_flag], subcommands=[
      Command("leaf", subcommands=[Command("tip")]),
    ]),
  ])
  inspect(
    nested_global_levels(mid_global, "v", [
      "mid", "-v", "leaf", "--no-v", "-v", "tip", "-v",
    ]),
    content="- | true x2 | true x2 | true x2",
  )
  // Redeclared as a compatible global on `mid`.
  let redeclared = @argparse.Command("root", flags=[count_flag], subcommands=[
    Command("mid", flags=[count_flag], subcommands=[Command("leaf")]),
  ])
  inspect(
    nested_global_levels(redeclared, "v", [
      "-v", "mid", "-v", "leaf", "--no-v", "-v",
    ]),
    content="true x1 | true x1 | true x1",
  )
  // Reached through `mid`'s default subcommand.
  let defaulted = @argparse.Command("root", flags=[count_flag], subcommands=[
    Command("mid", subcommands=[Command("leaf")], default_subcommand="leaf"),
  ])
  inspect(
    nested_global_levels(defaulted, "v", ["-v", "mid"]),
    content="true x1 | true x1 | true x1",
  )
  inspect(
    nested_global_levels(defaulted, "v", ["-v", "mid", "--no-v", "-v"]),
    content="true x1 | true x1 | true x1",
  )
}

///|
test "nested global count keeps argv over env across two levels" {
  let cmd = @argparse.Command(
    "root",
    flags=[
      FlagArg(
        "v",
        short='v',
        long="v",
        action=Count,
        env="V",
        negatable=true,
        global=true,
      ),
    ],
    subcommands=[Command("mid", subcommands=[Command("leaf")])],
  )
  let from_env = cmd.parse(argv=["mid", "leaf"], env={ "V": "3" }) catch {
    _ => panic()
  }
  assert_true(
    from_env.flag_counts is { "v": 3, .. } &&
    from_env.sources is { "v": Env, .. } &&
    from_env.subcommand is Some(("mid", mid)) &&
    mid.flag_counts is { "v": 3, .. } &&
    mid.subcommand is Some(("leaf", leaf)) &&
    leaf.flag_counts is { "v": 3, .. } &&
    leaf.sources is { "v": Env, .. },
  )
  let from_argv = cmd.parse(argv=["-v", "mid", "leaf"], env={ "V": "3" }) catch {
    _ => panic()
  }
  assert_true(
    from_argv.flag_counts is { "v": 1, .. } &&
    from_argv.sources is { "v": Argv, .. } &&
    from_argv.subcommand is Some(("mid", mid)) &&
    mid.flag_counts is { "v": 1, .. } &&
    mid.subcommand is Some(("leaf", leaf)) &&
    leaf.flag_counts is { "v": 1, .. } &&
    leaf.sources is { "v": Argv, .. },
  )
  let negated = cmd.parse(argv=["-v", "mid", "leaf", "--no-v"], env={ "V": "3" }) catch {
    _ => panic()
  }
  assert_true(
    negated.flags is { "v": false, .. } &&
    negated.flag_counts.get("v") is None &&
    negated.sources is { "v": Argv, .. } &&
    negated.subcommand is Some(("mid", mid)) &&
    mid.flags is { "v": false, .. } &&
    mid.subcommand is Some(("leaf", leaf)) &&
    leaf.flags is { "v": false, .. } &&
    leaf.flag_counts.get("v") is None,
  )
}

///|
test "child global override deduplicates help, lookup indexes, and group usage" {
  let cmd = @argparse.Command(
    "app",
    options=[
      OptionArg("format", short='f', long="format", global=true, default_values=[
        "text",
      ]),
      OptionArg("mode", short='r', long="root-mode", global=true),
      OptionArg("root", long="root", global=true, default_values=["."]),
    ],
    subcommands=[
      Command(
        "run",
        groups=[ArgGroup("req_mode", required=true, args=["mode"])],
        options=[
          OptionArg("format", short='F', long="format", global=true, default_values=[
            "json",
          ]),
          OptionArg("mode", short='c', long="child-mode", global=true),
        ],
      ),
    ],
  )

  guard cmd.parse_outcome(argv=["run", "--help"]) is Help(run_help) else {
    fail("expected help")
  }
  inspect(
    run_help,
    content=(
      #|Usage: app run [options]
      #|
      #|Options:
      #|  -h, --help               Show help information.
      #|  --root <root>            [default: .]
      #|  -F, --format <format>    [default: json]
      #|  -c, --child-mode <mode>  
      #|
      #|Groups:
      #|  req_mode [required]  -c, --child-mode <mode>
    ),
  )

  // Stale parent long and short flags for overridden globals are rejected on child.
  inspect(
    @test.expect_error(() => {
      cmd.parse(argv=["run", "--root-mode", "x"], env=empty_env())
    }),
    content=(
      #|error: unexpected argument '--root-mode' found
      #|
      #|Usage: app run [options]
      #|
      #|Options:
      #|  -h, --help               Show help information.
      #|  --root <root>            [default: .]
      #|  -F, --format <format>    [default: json]
      #|  -c, --child-mode <mode>  
      #|
      #|Groups:
      #|  req_mode [required]  -c, --child-mode <mode>
      #|
    ),
  )
  inspect(
    @test.expect_error(() => cmd.parse(argv=["run", "-r", "x"], env=empty_env())),
    content=(
      #|error: unexpected argument '-r' found
      #|
      #|  tip: a similar argument exists: '-F'
      #|
      #|Usage: app run [options]
      #|
      #|Options:
      #|  -h, --help               Show help information.
      #|  --root <root>            [default: .]
      #|  -F, --format <format>    [default: json]
      #|  -c, --child-mode <mode>  
      #|
      #|Groups:
      #|  req_mode [required]  -c, --child-mode <mode>
      #|
    ),
  )
  inspect(
    @test.expect_error(() => {
      cmd.parse(argv=["run", "-f", "yaml"], env=empty_env())
    }),
    content=(
      #|error: unexpected argument '-f' found
      #|
      #|  tip: a similar argument exists: '-F'
      #|
      #|Usage: app run [options]
      #|
      #|Options:
      #|  -h, --help               Show help information.
      #|  --root <root>            [default: .]
      #|  -F, --format <format>    [default: json]
      #|  -c, --child-mode <mode>  
      #|
      #|Groups:
      #|  req_mode [required]  -c, --child-mode <mode>
      #|
    ),
  )

  // Group error uses child's overridden definition rather than parent's.
  inspect(
    @test.expect_error(() => cmd.parse(argv=["run"], env=empty_env())),
    content=(
      #|error: the following required arguments were not provided:
      #|  <--child-mode <mode>>
      #|
      #|Usage: app run [options]
      #|
      #|Options:
      #|  -h, --help               Show help information.
      #|  --root <root>            [default: .]
      #|  -F, --format <format>    [default: json]
      #|  -c, --child-mode <mode>  
      #|
      #|Groups:
      #|  req_mode [required]  -c, --child-mode <mode>
      #|
    ),
  )

  // Child override flags work, and parent spelling before subcommand still works.
  let via_child = cmd.parse(
    argv=["run", "--child-mode", "fast"],
    env=empty_env(),
  ) catch {
    _ => panic()
  }
  assert_true(
    via_child.values is { "mode": ["fast"], "format": ["json"], .. } &&
    via_child.subcommand is Some(("run", sub)) &&
    sub.values is { "mode": ["fast"], "format": ["json"], .. },
  )
  let via_parent = cmd.parse(
    argv=["--root-mode", "safe", "run"],
    env=empty_env(),
  ) catch {
    _ => panic()
  }
  assert_true(
    via_parent.values is { "mode": ["safe"], "format": ["json"], .. } &&
    via_parent.subcommand is Some(("run", sub2)) &&
    sub2.values is { "mode": ["safe"], "format": ["json"], .. },
  )
}

///|
test "child global override updates visibility and restores built-in help" {
  let cmd = @argparse.Command(
    "app",
    flags=[
      FlagArg("secret", short='s', long="secret", global=true),
      FlagArg("custom_help", short='h', long="help", global=true),
    ],
    subcommands=[
      Command("run", flags=[
        FlagArg("secret", short='s', long="secret", hidden=true, global=true),
        FlagArg("custom_help", short='?', long="my-help", global=true),
      ]),
    ],
  )

  // Overriding `--secret` with `hidden=true` hides it from child help while keeping it usable.
  guard cmd.parse_outcome(argv=["run", "--help"]) is Help(run_help) else {
    fail("expected built-in help on run")
  }
  inspect(
    run_help,
    content=(
      #|Usage: app run [options]
      #|
      #|Options:
      #|  -h, --help     Show help information.
      #|  -?, --my-help  
    ),
  )
  assert_true(cmd.parse_outcome(argv=["run", "-h"]) is Help(_))
  let hidden_parsed = cmd.parse(argv=["run", "--secret"], env=empty_env()) catch {
    _ => panic()
  }
  guard hidden_parsed.subcommand is Some(("run", run_secret)) else {
    fail("expected run subcommand")
  }
  @debug.debug_inspect(hidden_parsed.flags.get("secret"), content="Some(true)")
  @debug.debug_inspect(run_secret.flags.get("secret"), content="Some(true)")
}

///|
test "child global override frees long and short flags for sibling reuse" {
  let cmd = @argparse.Command(
    "app",
    flags=[
      FlagArg("verbose", short='v', long="verbose", negatable=true, global=true),
    ],
    options=[
      OptionArg("mode", short='r', long="root-mode", global=true),
      OptionArg("alpha", short='a', long="alpha", global=true),
      OptionArg("beta", short='b', long="beta", global=true),
    ],
    subcommands=[
      Command(
        "run",
        flags=[
          FlagArg(
            "verbose",
            short='d',
            long="loud",
            negatable=true,
            global=true,
          ),
          FlagArg("quiet_check", short='v', long="no-verbose"),
        ],
        options=[
          OptionArg("mode", short='c', long="child-mode", global=true),
          OptionArg("retry", short='r', long="root-mode"),
        ],
      ),
      Command("swap", options=[
        OptionArg("alpha", short='b', long="beta", global=true),
        OptionArg("beta", short='a', long="alpha", global=true),
      ]),
    ],
  )

  guard cmd.parse_outcome(argv=["run", "--help"]) is Help(run_help) else {
    fail("expected help for run")
  }
  inspect(
    run_help,
    content=(
      #|Usage: app run [options]
      #|
      #|Options:
      #|  -h, --help               Show help information.
      #|  -a, --alpha <alpha>      
      #|  -b, --beta <beta>        
      #|  -d, --[no-]loud          
      #|  -v, --no-verbose         
      #|  -c, --child-mode <mode>  
      #|  -r, --root-mode <retry>  
    ),
  )

  let parsed = cmd.parse(
    argv=["run", "-r", "3", "--child-mode", "fast", "-v", "--no-loud"],
    env=empty_env(),
  ) catch {
    _ => panic()
  }
  guard parsed.subcommand is Some(("run", run_matches)) else {
    fail("expected run subcommand")
  }
  @debug.debug_inspect(parsed.values.get("mode"), content="Some([\"fast\"])")
  @debug.debug_inspect(parsed.flags.get("verbose"), content="Some(false)")
  @debug.debug_inspect(parsed.values.get("retry"), content="None")
  @debug.debug_inspect(
    run_matches.values.get("mode"),
    content="Some([\"fast\"])",
  )
  @debug.debug_inspect(run_matches.flags.get("verbose"), content="Some(false)")
  @debug.debug_inspect(run_matches.values.get("retry"), content="Some([\"3\"])")
  @debug.debug_inspect(
    run_matches.flags.get("quiet_check"),
    content="Some(true)",
  )

  let split_scope = cmd.parse(
    argv=[
      "--root-mode", "parent", "--verbose", "run", "--root-mode", "5", "--no-verbose",
    ],
    env=empty_env(),
  ) catch {
    _ => panic()
  }
  guard split_scope.subcommand is Some(("run", split_run)) else {
    fail("expected run subcommand")
  }
  @debug.debug_inspect(
    split_scope.values.get("mode"),
    content="Some([\"parent\"])",
  )
  @debug.debug_inspect(split_scope.flags.get("verbose"), content="Some(true)")
  @debug.debug_inspect(
    split_run.values.get("mode"),
    content="Some([\"parent\"])",
  )
  @debug.debug_inspect(split_run.flags.get("verbose"), content="Some(true)")
  @debug.debug_inspect(split_run.values.get("retry"), content="Some([\"5\"])")
  @debug.debug_inspect(split_run.flags.get("quiet_check"), content="Some(true)")

  let swapped = cmd.parse(
    argv=["swap", "-a", "from-a", "--beta", "from-b"],
    env=empty_env(),
  ) catch {
    _ => panic()
  }
  guard swapped.subcommand is Some(("swap", swap_matches)) else {
    fail("expected swap subcommand")
  }
  @debug.debug_inspect(
    swapped.values.get("alpha"),
    content="Some([\"from-b\"])",
  )
  @debug.debug_inspect(swapped.values.get("beta"), content="Some([\"from-a\"])")
  @debug.debug_inspect(
    swap_matches.values.get("alpha"),
    content="Some([\"from-b\"])",
  )
  @debug.debug_inspect(
    swap_matches.values.get("beta"),
    content="Some([\"from-a\"])",
  )
}

///|
test "child global override off -h lets sibling local flag reuse -h" {
  let cmd = @argparse.Command(
    "app",
    flags=[FlagArg("custom_help", short='h', long="help", global=true)],
    subcommands=[
      Command("run", flags=[
        FlagArg("custom_help", short='?', long="my-help", global=true),
        FlagArg("human", short='h', long="human"),
      ]),
    ],
  )

  guard cmd.parse_outcome(argv=["run", "--help"]) is Help(run_help) else {
    fail("expected built-in --help on run")
  }
  inspect(
    run_help,
    content=(
      #|Usage: app run [options]
      #|
      #|Options:
      #|  --help         Show help information.
      #|  -?, --my-help  
      #|  -h, --human    
    ),
  )

  guard cmd.parse_outcome(argv=["run", "-h"]) is Parsed(h_parsed) else {
    fail("expected -h to parse sibling local flag")
  }
  guard h_parsed.subcommand is Some(("run", run_h)) else {
    fail("expected run subcommand")
  }
  @debug.debug_inspect(run_h.flags.get("human"), content="Some(true)")
  @debug.debug_inspect(run_h.flags.get("custom_help"), content="None")

  let with_help_action = @argparse.Command(
    "app",
    flags=[
      FlagArg(
        "custom_help",
        short='h',
        long="alt-help",
        action=Help,
        global=true,
      ),
    ],
    subcommands=[
      Command("run", flags=[
        FlagArg(
          "custom_help",
          short='?',
          long="alt-help",
          action=Help,
          global=true,
        ),
        FlagArg("human", short='h', long="human"),
      ]),
    ],
  )
  guard with_help_action.parse_outcome(argv=["run", "--help"])
    is Help(action_help) else {
    fail("expected built-in --help")
  }
  inspect(
    action_help,
    content=(
      #|Usage: app run [options]
      #|
      #|Options:
      #|  --help          Show help information.
      #|  -?, --alt-help  
      #|  -h, --human     
    ),
  )
  guard with_help_action.parse_outcome(argv=["run", "-h"])
    is Parsed(action_h_parsed) else {
    fail("expected -h to parse sibling local flag")
  }
  guard action_h_parsed.subcommand is Some(("run", action_run_h)) else {
    fail("expected run subcommand")
  }
  @debug.debug_inspect(action_run_h.flags.get("human"), content="Some(true)")
  assert_true(with_help_action.parse_outcome(argv=["run", "-?"]) is Help(_))
}

///|
test "multi-level parent -> child -> grandchild global override parsing and help" {
  let cmd = @argparse.Command(
    "app",
    options=[
      OptionArg(
        "mode",
        short='r',
        long="root-mode",
        default_values=["root-def"],
        global=true,
      ),
      OptionArg(
        "format",
        short='f',
        long="format",
        default_values=["text"],
        global=true,
      ),
    ],
    subcommands=[
      Command(
        "mid",
        flags=[FlagArg("raw", short='r', long="root-mode")],
        options=[
          OptionArg(
            "mode",
            short='m',
            long="mid-mode",
            default_values=["mid-def"],
            global=true,
          ),
        ],
        subcommands=[
          Command(
            "leaf",
            flags=[FlagArg("legacy_root", short='r', long="root-mode")],
            options=[
              OptionArg(
                "mode",
                short='l',
                long="leaf-mode",
                default_values=["leaf-def"],
                global=true,
              ),
              OptionArg("mirror", short='m', long="mid-mode"),
            ],
          ),
        ],
      ),
    ],
  )

  guard cmd.parse_outcome(argv=["mid", "--help"]) is Help(mid_help) else {
    fail("expected mid help")
  }
  guard cmd.parse_outcome(argv=["help", "mid"]) is Help(mid_help_sub) else {
    fail("expected help mid")
  }
  assert_eq(mid_help, mid_help_sub)
  inspect(
    mid_help,
    content=(
      #|Usage: app mid [options] [command]
      #|
      #|Commands:
      #|  leaf  
      #|  help  Print help for the subcommand(s).
      #|
      #|Options:
      #|  -h, --help             Show help information.
      #|  -f, --format <format>  [default: text]
      #|  -r, --root-mode        
      #|  -m, --mid-mode <mode>  [default: mid-def]
    ),
  )

  guard cmd.parse_outcome(argv=["mid", "leaf", "--help"]) is Help(leaf_help) else {
    fail("expected leaf help")
  }
  guard cmd.parse_outcome(argv=["help", "mid", "leaf"]) is Help(leaf_help_sub) else {
    fail("expected help mid leaf")
  }
  assert_eq(leaf_help, leaf_help_sub)
  inspect(
    leaf_help,
    content=(
      #|Usage: app mid leaf [options]
      #|
      #|Options:
      #|  -h, --help               Show help information.
      #|  -f, --format <format>    [default: text]
      #|  -r, --root-mode          
      #|  -l, --leaf-mode <mode>   [default: leaf-def]
      #|  -m, --mid-mode <mirror>  
    ),
  )

  inspect(
    nested_global_levels(cmd, "mode", ["mid"]),
    content="mid-def | mid-def",
  )
  inspect(
    nested_global_levels(cmd, "mode", ["mid", "leaf"]),
    content="leaf-def | leaf-def | leaf-def",
  )
  inspect(
    nested_global_levels(cmd, "mode", [
      "--root-mode", "from-root", "mid", "-r", "leaf", "-m", "mval",
    ]),
    content="from-root | from-root | from-root",
  )

  let parsed = cmd.parse(
    argv=["mid", "leaf", "-l", "fast", "-m", "mval", "-r", "-f", "json"],
    env=empty_env(),
  ) catch {
    _ => panic()
  }
  guard parsed.subcommand is Some(("mid", mid_m)) else { fail("expected mid") }
  guard mid_m.subcommand is Some(("leaf", leaf_m)) else {
    fail("expected leaf")
  }
  @debug.debug_inspect(parsed.values.get("mode"), content="Some([\"fast\"])")
  @debug.debug_inspect(mid_m.values.get("mode"), content="Some([\"fast\"])")
  @debug.debug_inspect(leaf_m.values.get("mode"), content="Some([\"fast\"])")
  @debug.debug_inspect(parsed.values.get("format"), content="Some([\"json\"])")
  @debug.debug_inspect(mid_m.values.get("format"), content="Some([\"json\"])")
  @debug.debug_inspect(leaf_m.values.get("format"), content="Some([\"json\"])")
  @debug.debug_inspect(mid_m.flags.get("raw"), content="None")
  @debug.debug_inspect(leaf_m.values.get("mirror"), content="Some([\"mval\"])")
  @debug.debug_inspect(leaf_m.flags.get("legacy_root"), content="Some(true)")

  let leaf_mid_long = cmd.parse(
    argv=["mid", "leaf", "--mid-mode", "mval"],
    env=empty_env(),
  ) catch {
    _ => panic()
  }
  guard leaf_mid_long.subcommand is Some(("mid", lml_mid)) &&
    lml_mid.subcommand is Some(("leaf", lml_leaf)) else {
    fail("expected leaf")
  }
  @debug.debug_inspect(
    lml_leaf.values.get("mode"),
    content="Some([\"leaf-def\"])",
  )
  @debug.debug_inspect(
    lml_leaf.values.get("mirror"),
    content="Some([\"mval\"])",
  )

  let root_to_leaf = cmd.parse(
    argv=["--root-mode", "from-root", "mid", "-r", "leaf", "-m", "mval"],
    env=empty_env(),
  ) catch {
    _ => panic()
  }
  guard root_to_leaf.subcommand is Some(("mid", rtl_mid)) else {
    fail("expected mid")
  }
  guard rtl_mid.subcommand is Some(("leaf", rtl_leaf)) else {
    fail("expected leaf")
  }
  @debug.debug_inspect(rtl_mid.flags.get("raw"), content="Some(true)")
  @debug.debug_inspect(
    rtl_leaf.values.get("mirror"),
    content="Some([\"mval\"])",
  )
  @debug.debug_inspect(
    rtl_leaf.values.get("mode"),
    content="Some([\"from-root\"])",
  )

  inspect(
    @test.expect_error(() => {
      cmd.parse(argv=["mid", "--leaf-mode", "x"], env=empty_env())
    }),
    content=(
      #|error: unexpected argument '--leaf-mode' found
      #|
      #|Usage: app mid [options] [command]
      #|
      #|Commands:
      #|  leaf  
      #|  help  Print help for the subcommand(s).
      #|
      #|Options:
      #|  -h, --help             Show help information.
      #|  -f, --format <format>  [default: text]
      #|  -r, --root-mode        
      #|  -m, --mid-mode <mode>  [default: mid-def]
      #|
    ),
  )
}
