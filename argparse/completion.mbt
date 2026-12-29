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
/// How a shell can complete a value. Hints never constrain parsing.
#derive(Eq, @debug.Debug)
pub(all) enum ValueHint {
  /// Leave completion to the consumer's default policy.
  Unspecified
  /// Suppress suggestions for this value.
  NoCompletion
  /// Suggest files or directories.
  AnyPath
  /// Suggest files.
  FilePath
  /// Suggest directories.
  Directory
}

///|
/// The form of an argument on the command line.
#derive(Eq, @debug.Debug)
pub(all) enum CompletionArgKind {
  Flag
  Option
  Positional
}

///|
/// A visible argument. `spellings` contains complete tokens, including prefixes
/// and negated forms, and is empty for positionals. Counts are per occurrence,
/// even for append options. `None` means there is no upper bound.
#derive(@debug.Debug)
pub struct CompletionArg {
  name : String
  kind : CompletionArgKind
  spellings : ReadOnlyArray[String]
  about : String?
  required : Bool
  min_values : Int32
  max_values : Int32?
  value_hint : ValueHint
}

///|
/// A command and its visible children, with the arguments available at this level.
#derive(@debug.Debug)
pub struct CompletionSpec {
  name : String
  about : String?
  version : String?
  args : ReadOnlyArray[CompletionArg]
  subcommands : ReadOnlyArray[CompletionSpec]
}

///|
/// Describe the command tree for shell completion, without reading argv, the
/// environment or the filesystem. Includes inherited globals and enabled
/// built-ins, omits hidden and environment-only entries, and keeps positionals
/// in declaration order. Raises the same definition errors as parsing.
pub fn Command::completion_spec(self : Command) -> CompletionSpec raise {
  self.check_definition()
  build_completion_spec(self, [])
}

///|
fn completion_arg(arg : Arg, spellings : Array[String]) -> CompletionArg {
  let (kind, min_values, max_values, value_hint) : (
    CompletionArgKind,
    Int32,
    Int32?,
    ValueHint,
  ) = match arg.info {
    FlagInfo(_) => (Flag, 0, Some(0), Unspecified)
    OptionInfo(value_hint~, ..) => (Option, 1, Some(1), value_hint)
    PositionalInfo(num_args~, value_hint~, ..) =>
      match num_args {
        Some(range) => (Positional, range.lower, range.upper, value_hint)
        None => (Positional, 0, Some(1), value_hint)
      }
  }
  {
    name: arg.name,
    kind,
    spellings: ReadOnlyArray::from_array(spellings),
    about: arg.about,
    required: is_required_arg(arg),
    min_values,
    max_values,
    value_hint,
  }
}

///|
// Arguments are unique by name except for inherited global overrides. The
// lookup indexes accept the unshadowed spellings of both definitions here.
fn completion_args(defs : Array[Arg]) -> Array[CompletionArg] {
  let visible : Map[String, CompletionArg] = Map([])
  for arg in defs {
    let spellings = arg_spellings(arg)
    if visible.get(arg.name) is Some(parent) {
      let extra = parent.spellings.filter(s => !spellings.contains(s))
      if arg.hidden {
        if extra.is_empty() {
          visible.remove(arg.name)
        } else {
          visible[arg.name] = { ..parent, spellings: extra, }
        }
        continue
      }
      spellings.append(extra)
    }
    if !arg.hidden && (!spellings.is_empty() || arg.info is PositionalInfo(_)) {
      visible[arg.name] = completion_arg(arg, spellings)
    }
  }
  visible.values().to_array()
}

///|
// `help` accepts a path through real commands and the original command's
// help flag. Do not add another synthetic help command or inherit globals.
fn help_completion_targets(
  cmd : Command,
  args : ReadOnlyArray[CompletionArg],
) -> ReadOnlyArray[CompletionSpec] {
  [
    for sub in cmd.subcommands if !sub.hidden => {
      {
        name: sub.name,
        about: sub.about,
        version: None,
        args,
        subcommands: help_completion_targets(sub, args),
      }
    }
  ]
}

///|
fn build_completion_spec(
  cmd : Command,
  inherited_globals : Array[Arg],
) -> CompletionSpec {
  let defs = inherited_globals + cmd.args
  let args = completion_args(defs)
  let help_args = []
  for flag in builtin_flags(cmd, defs) {
    let item = completion_arg(flag, arg_spellings(flag))
    args.push(item)
    if flag.info is FlagInfo(action=Help, ..) {
      help_args.push(item)
    }
  }
  let globals = merge_global_defs(inherited_globals, collect_globals(cmd.args))
  let subcommands = [
    for sub in cmd.subcommands if !sub.hidden => {
      build_completion_spec(sub, globals)
    }
  ]
  if help_subcommand_enabled(cmd) {
    let help_args = ReadOnlyArray::from_array(help_args)
    subcommands.push({
      name: "help",
      about: Some(HELP_SUBCOMMAND_ABOUT),
      version: None,
      args: help_args,
      subcommands: help_completion_targets(cmd, help_args),
    })
  }
  {
    name: cmd.name,
    about: cmd.about,
    version: cmd.version,
    args: ReadOnlyArray::from_array(args),
    subcommands: ReadOnlyArray::from_array(subcommands),
  }
}
