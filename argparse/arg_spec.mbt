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
/// Behavior for flag args.
///
/// - `SetTrue` / `SetFalse` set a boolean value.
/// - `Count` increments `Matches.flag_counts`.
/// - `Help` / `Version` display output and exit successfully when triggered.
#derive(Eq, @debug.Debug)
pub(all) enum FlagAction {
  SetTrue
  SetFalse
  Count
  Help
  Version
}

///|
/// Behavior for option args.
///
/// - `Set` accepts the value once; a repeated occurrence is an error.
/// - `Append` keeps all provided values in order.
#derive(Eq, @debug.Debug)
pub(all) enum OptionAction {
  Set
  Append
}

///|
/// Unified argument model used by the parser internals.
#derive(@debug.Debug)
priv struct Arg {
  // All
  name : String
  about : String?
  env : String?
  requires : Array[String]
  conflicts_with : Array[String]
  required : Bool
  global : Bool
  hidden : Bool
  info : ArgInfo
  multiple : Bool
}

///|
#derive(@debug.Debug)
priv enum ArgInfo {
  FlagInfo(
    short~ : Char?,
    long~ : String?,
    action~ : FlagAction,
    negatable~ : Bool,
  )
  OptionInfo(
    short~ : Char?,
    long~ : String?,
    action~ : OptionAction,
    value_hint~ : ValueHint,
    default_values~ : Array[String]?,
    allow_hyphen_values~ : Bool,
  )
  PositionalInfo(
    num_args~ : ValueRange?,
    value_hint~ : ValueHint,
    default_values~ : Array[String]?,
    allow_hyphen_values~ : Bool,
  )
}

///|
/// Declarative flag constructor wrapper.
#derive(@debug.Debug)
struct FlagArg {
  arg : Arg
}

///|
/// Create a flag argument.
///
/// Notes:
/// - `long` defaults to `name`.
/// - Use `long=""` to disable the long form.
/// - At least one of `short`, `long`, or `env` must be available.
/// - `global=true` makes the flag available in subcommands.
/// - `negatable=true` accepts `--no-<long>` for long flags.
/// - If `env` is set on a `SetTrue` / `SetFalse` flag, accepted boolean
///   values are: `1`, `0`, `true`, `false`, `yes`, `no`, `on`, `off`.
/// - If `env` is set on a `Count` flag, the value must be a non-negative
///   integer.
#alias(new, deprecated="Use `FlagArg()` instead")
pub fn FlagArg::FlagArg(
  name : StringView,
  short? : Char,
  long~ : StringView = name,
  about? : StringView,
  action~ : FlagAction = SetTrue,
  env? : StringView,
  requires~ : ArrayView[String] = [],
  conflicts_with~ : ArrayView[String] = [],
  required~ : Bool = false,
  global~ : Bool = false,
  negatable~ : Bool = false,
  hidden~ : Bool = false,
) -> FlagArg {
  let name = name.to_owned()
  let long = if long == "" { None } else { Some(long.to_owned()) }
  let about = about.map(v => v.to_owned())
  let env = env.map(v => v.to_owned())
  {
    arg: {
      name,
      about,
      env,
      global,
      hidden,
      requires: requires.to_owned(),
      conflicts_with: conflicts_with.to_owned(),
      required,
      info: FlagInfo(short~, long~, action~, negatable~),
      multiple: false,
    },
  }
}

///|
/// Declarative option constructor wrapper.
/// Named `OptionArg` to avoid shadowing the built-in `Option` type.
#derive(@debug.Debug)
struct OptionArg {
  arg : Arg
}

///|
/// Create an option argument.
///
/// Notes:
/// - `long` defaults to `name`.
/// - Use `long=""` to disable the long form.
/// - At least one of `short`, `long`, or `env` must be available.
/// - Use `action=Append` to keep repeated occurrences.
/// - `value_hint` guides shell completion only; it does not validate values.
/// - `global=true` makes the option available in subcommands.
/// - `allow_hyphen_values=true` allows values like `-1` or `--raw` to be
///   consumed as this option's value when parsing argv.
#alias(new, deprecated="Use `OptionArg()` instead")
pub fn OptionArg::OptionArg(
  name : StringView,
  short? : Char,
  long~ : StringView = name,
  about? : StringView,
  action~ : OptionAction = Set,
  env? : StringView,
  default_values? : ArrayView[String],
  allow_hyphen_values~ : Bool = false,
  requires~ : ArrayView[String] = [],
  conflicts_with~ : ArrayView[String] = [],
  required~ : Bool = false,
  global~ : Bool = false,
  hidden~ : Bool = false,
  value_hint~ : ValueHint = Unspecified,
) -> OptionArg {
  let name = name.to_owned()
  let long = if long == "" { None } else { Some(long.to_owned()) }
  let about = about.map(v => v.to_owned())
  let env = env.map(v => v.to_owned())
  {
    arg: {
      name,
      about,
      env,
      requires: requires.to_owned(),
      conflicts_with: conflicts_with.to_owned(),
      required,
      global,
      hidden,
      info: OptionInfo(
        short~,
        long~,
        action~,
        value_hint~,
        default_values=default_values.map(values => values.to_owned()),
        allow_hyphen_values~,
      ),
      multiple: action is Append,
    },
  }
}

///|
/// Declarative positional constructor wrapper.
#derive(@debug.Debug)
struct PositionArg {
  arg : Arg
}

///|
/// Create a positional argument.
///
/// Notes:
/// - PositionArg order follows declaration order.
/// - `num_args` controls accepted value count.
/// - `value_hint` guides shell completion only; it does not validate values.
/// - If `num_args` is omitted, the default is an optional single value
///   (`0..=1`).
/// - Use `num_args=ValueRange::single()` for a required single positional.
/// - `allow_hyphen_values=true` allows leading-`-` tokens to be consumed as
///   positional values (unless they match a declared option).
/// - Tokens after `--` are always treated as positional values.
#alias(new, deprecated="Use `PositionArg()` instead")
pub fn PositionArg::PositionArg(
  name : StringView,
  about? : StringView,
  env? : StringView,
  default_values? : ArrayView[String],
  num_args? : ValueRange,
  allow_hyphen_values~ : Bool = false,
  requires~ : ArrayView[String] = [],
  conflicts_with~ : ArrayView[String] = [],
  global~ : Bool = false,
  hidden~ : Bool = false,
  value_hint~ : ValueHint = Unspecified,
) -> PositionArg {
  let name = name.to_owned()
  let about = about.map(v => v.to_owned())
  let env = env.map(v => v.to_owned())
  {
    arg: {
      name,
      about,
      env,
      requires: requires.to_owned(),
      conflicts_with: conflicts_with.to_owned(),
      required: false,
      global,
      hidden,
      info: PositionalInfo(
        num_args~,
        value_hint~,
        default_values=default_values.map(values => values.to_owned()),
        allow_hyphen_values~,
      ),
      multiple: range_allows_multiple(num_args),
    },
  }
}

///|
fn range_allows_multiple(range : ValueRange?) -> Bool {
  range is Some(r) &&
  (match r.upper {
    Some(upper) => upper > 1
    None => true
  })
}

///|
impl Show for FlagAction with fn to_string(self) {
  match self {
    SetTrue => "SetTrue"
    SetFalse => "SetFalse"
    Count => "Count"
    Help => "Help"
    Version => "Version"
  }
}

///|
impl Show for OptionAction with fn to_string(self) {
  match self {
    Set => "Set"
    Append => "Append"
  }
}
