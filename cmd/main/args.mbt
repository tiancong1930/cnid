///|
/// Errors surfaced by the command line interface.
#derive(Debug)
suberror CliError {
  /// Wrong command line usage (exit code 2).
  Usage(message~ : String)
  IdCard(@idcard.IdCardError)
  Uscc(@uscc.UsccError)
  Mask(@mask.MaskError)
  /// File or environment failure (exit code 1).
  Io(message~ : String)
  /// A requested record does not exist (exit code 1).
  NotFound(message~ : String)
}

///|
fn cli_error_message(error : CliError) -> String {
  match error {
    CliError::Usage(message~) => message
    CliError::IdCard(inner) => inner.message()
    CliError::Uscc(inner) => inner.message()
    CliError::Mask(inner) => inner.message()
    CliError::Io(message~) => message
    CliError::NotFound(message~) => message
  }
}

///|
/// Result of parsing a command's arguments.
struct Parsed {
  positionals : Array[String]
  values : Map[String, String]
  switches : Map[String, Bool]
}

///|
fn contains_name(names : ArrayView[String], target : StringView) -> Bool {
  for name in names {
    if name[:] == target {
      return true
    }
  }
  false
}

///|
/// Minimal option parser shared by all subcommands.
///
/// * `--name value` and `--name=value` for options listed in `value_flags`.
/// * `--name` for options listed in `switch_flags`.
/// * `-h` / `--help` always sets `--help`.
/// * `--` stops option parsing; `-` is treated as a positional argument.
fn parse_args(
  args : ArrayView[String],
  value_flags : ArrayView[String],
  switch_flags : ArrayView[String],
) -> Parsed raise CliError {
  let positionals : Array[String] = []
  let values : Map[String, String] = Map([])
  let switches : Map[String, Bool] = Map([])
  let n = args.length()
  let mut i = 0
  let mut only_positional = false
  while i < n {
    let token = args[i]
    if only_positional {
      positionals.push(token)
      i += 1
      continue
    }
    if token == "--" {
      only_positional = true
      i += 1
      continue
    }
    if token == "-h" || token == "--help" {
      switches["--help"] = true
      i += 1
      continue
    }
    if token.length() > 2 && token.has_prefix("--") {
      let (name, inline_value) = match token.split_once("=") {
        Some(pair) => (pair.0.to_owned(), Some(pair.1.to_owned()))
        None => (token, None)
      }
      if contains_name(switch_flags, name) {
        if inline_value is Some(_) {
          raise CliError::Usage(message="选项 \{name} 不接受参数值")
        }
        switches[name] = true
        i += 1
      } else if contains_name(value_flags, name) {
        let value = match inline_value {
          Some(v) => v
          None => {
            if i + 1 >= n {
              raise CliError::Usage(message="选项 \{name} 需要一个值")
            }
            let v = args[i + 1]
            i += 1
            v
          }
        }
        values[name] = value
        i += 1
      } else {
        raise CliError::Usage(message="未知选项 \{name}")
      }
    } else if token.has_prefix("-") && token != "-" {
      raise CliError::Usage(message="未知选项 \{token}")
    } else {
      positionals.push(token)
      i += 1
    }
  }
  { positionals, values, switches, }
}

///|
fn has_switch(parsed : Parsed, name : String) -> Bool {
  match parsed.switches.get(name) {
    Some(flag) => flag
    None => false
  }
}

///|
fn value_of(parsed : Parsed, name : String) -> String? {
  parsed.values.get(name)
}

///|
fn int_option(
  parsed : Parsed,
  name : String,
  default : Int32,
  min : Int32,
  max : Int32,
) -> Int32 raise CliError {
  match value_of(parsed, name) {
    None => default
    Some(raw) => {
      let parsed_value : Int32? = try Some(@string.parse_int(raw)) catch {
        _ => None
      } noraise {
        value => value
      }
      match parsed_value {
        Some(value) =>
          if value < min || value > max {
            raise CliError::Usage(
              message="选项 \{name} 必须在 \{min} 到 \{max} 之间，实际为 \{value}",
            )
          } else {
            value
          }
        None =>
          raise CliError::Usage(
            message="选项 \{name} 需要整数，实际为 \{raw}",
          )
      }
    }
  }
}

///|
fn uint64_option(parsed : Parsed, name : String) -> UInt64? raise CliError {
  match value_of(parsed, name) {
    None => None
    Some(raw) => {
      let parsed_value : UInt64? = try Some(@string.parse_uint64(raw)) catch {
        _ => None
      } noraise {
        value => value
      }
      match parsed_value {
        Some(value) => Some(value)
        None =>
          raise CliError::Usage(
            message="选项 \{name} 需要非负整数，实际为 \{raw}",
          )
      }
    }
  }
}

///|
fn char_option(
  parsed : Parsed,
  name : String,
  default : Char,
) -> Char raise CliError {
  match value_of(parsed, name) {
    None => default
    Some(raw) => {
      let chars : Array[Char] = []
      for ch in raw {
        chars.push(ch)
      }
      if chars.length() != 1 {
        raise CliError::Usage(
          message="选项 \{name} 需要单个字符，实际为 \{raw}",
        )
      }
      chars[0]
    }
  }
}

///|
fn require_positional(
  parsed : Parsed,
  index : Int32,
  placeholder : String,
) -> String raise CliError {
  if index >= parsed.positionals.length() {
    raise CliError::Usage(message="缺少参数 \{placeholder}")
  }
  parsed.positionals[index]
}
