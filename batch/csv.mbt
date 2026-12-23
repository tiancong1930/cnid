///|
/// Parses one line of CSV into fields.
///
/// * Fields are separated by commas.
/// * A field wrapped in double quotes may contain commas; `""` inside a quoted
///   field is a literal quote.
/// * Quotes are treated leniently anywhere in a field.
/// * Records are line-based: embedded newlines are not supported (split the
///   text into lines first).
///
/// ```mbt check
/// test {
///   assert_eq(@batch.parse_record("a,b,c"), ["a", "b", "c"])
///   assert_eq(@batch.parse_record("1,\"张三,男\",\"a\"\"b\""), [
///     "1", "张三,男", "a\"b",
///   ])
///   assert_eq(@batch.parse_record(""), [""])
///   assert_eq(@batch.parse_record("a,,c,"), ["a", "", "c", ""])
/// }
/// ```
pub fn parse_record(line : StringView) -> Array[String] {
  let fields : Array[String] = []
  if line.length() == 0 {
    fields.push("")
    return fields
  }
  let buf = StringBuilder()
  let mut in_quotes = false
  let mut i = 0
  let n = line.length()
  while i < n {
    let ch = line[i].to_int().unsafe_to_char()
    if in_quotes {
      if ch == '"' {
        if i + 1 < n && line[i + 1] == '"' {
          buf.write_char('"')
          i += 2
        } else {
          in_quotes = false
          i += 1
        }
      } else {
        buf.write_char(ch)
        i += 1
      }
    } else if ch == ',' {
      fields.push(buf.to_string())
      buf.reset()
      i += 1
    } else if ch == '"' {
      in_quotes = true
      i += 1
    } else {
      buf.write_char(ch)
      i += 1
    }
  }
  fields.push(buf.to_string())
  fields
}

///|
/// Formats fields as one CSV record, quoting fields that contain commas,
/// double quotes or line breaks.
///
/// ```mbt check
/// test {
///   assert_eq(@batch.format_record(["a", "b,c", "d\"e"]), "a,\"b,c\",\"d\"\"e\"")
/// }
/// ```
pub fn format_record(fields : Array[String]) -> String {
  let buf = StringBuilder()
  for index, field in fields {
    if index > 0 {
      buf.write_char(',')
    }
    let needs_quotes = field.contains(",") ||
      field.contains("\"") ||
      field.contains("\n") ||
      field.contains("\r")
    if needs_quotes {
      buf.write_char('"')
      for ch in field {
        if ch == '"' {
          buf.write_string("\"\"")
        } else {
          buf.write_char(ch)
        }
      }
      buf.write_char('"')
    } else {
      buf.write_string(field)
    }
  }
  buf.to_string()
}

///|
/// Escapes a string for embedding in a JSON document.
pub fn json_escape(text : StringView) -> String {
  let buf = StringBuilder()
  for ch in text {
    let unit = ch.to_int()
    if ch == '"' {
      buf.write_string("\\\"")
    } else if ch == '\\' {
      buf.write_string("\\\\")
    } else if ch == '\n' {
      buf.write_string("\\n")
    } else if ch == '\r' {
      buf.write_string("\\r")
    } else if ch == '\t' {
      buf.write_string("\\t")
    } else if unit < 0x20 {
      buf.write_string("\\u")
      let hex = "0123456789abcdef"
      for shift in [12, 8, 4, 0] {
        let digit = (unit >> shift) & 0xF
        if hex.get_char(digit) is Some(c) {
          buf.write_char(c)
        }
      }
    } else {
      buf.write_char(ch)
    }
  }
  buf.to_string()
}
