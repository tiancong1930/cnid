///|
/// Result of validating and cleaning one resident-ID cell of a CSV file.
#derive(Eq, Debug)
pub(all) struct IdCardBatchRow {
  /// 1-based physical line number in the input text.
  line : Int32
  /// Trimmed cell value that was validated.
  input : String
  ok : Bool
  /// Canonical 18-digit number when `ok`.
  normalized : String?
  /// `IdCardKind::key()` when `ok`.
  kind : String?
  /// `male` / `female` when `ok`.
  sex : String?
  /// `YYYY-MM-DD` when `ok`.
  birth_date : String?
  /// Province name when known.
  province : String?
  /// Region path (`省 / 市 / 区县`) when the full code is known.
  region : String?
  /// Masked canonical number when `ok`.
  masked : String?
  /// Chinese error message when not `ok`.
  error : String?
}

///|
/// Result of validating and cleaning one USCC cell of a CSV file.
#derive(Eq, Debug)
pub(all) struct UsccBatchRow {
  line : Int32
  input : String
  ok : Bool
  normalized : String?
  department : String?
  category : String?
  region : String?
  org_code_valid : Bool?
  masked : String?
  error : String?
}

///|
fn strip_line_end(raw : StringView, first : Bool) -> StringView {
  let mut line = raw
  if line.length() > 0 && line[line.length() - 1].to_int() == '\r'.to_int() {
    line = line[:line.length() - 1]
  }
  if first && line.length() > 0 && line[0].to_int() == 0xFEFF {
    line = line[1:]
  }
  line
}

///|
/// Cleans a CSV whose `column` (1-based) holds resident ID numbers.
///
/// * Empty lines are skipped; the first non-empty line is treated as a header
///   when `has_header` is true (default).
/// * Cell values are trimmed before validation.
/// * Invalid rows are kept with `ok = false` and an `error` message, so the
///   output stays aligned with the input for auditing.
/// * Raises `MaskError` up front when `mask_options` cannot be applied to an
///   18-character number.
///
/// ```mbt check
/// test {
///   let csv =
///     #|id,name
///     #|11010519491231002X,张三
///     #|110105194912310021,李四
///     #|
///   let today = @civil.CivilDate::{ year: 2026, month: 12, day: 21, }
///   let rows = @batch.clean_idcards(csv, 1, today~)
///   assert_eq(rows.length(), 2)
///   assert_true(rows[0].ok)
///   assert_eq(rows[0].normalized, Some("11010519491231002X"))
///   assert_eq(rows[0].masked, Some("110***********002X"))
///   assert_false(rows[1].ok)
///   assert_true(rows[1].error.unwrap().contains("校验码"))
/// }
/// ```
pub fn clean_idcards(
  csv_text : StringView,
  column : Int32,
  has_header~ : Bool = true,
  today? : @civil.CivilDate,
  mask_options? : @mask.MaskOptions,
) -> Array[IdCardBatchRow] raise @mask.MaskError {
  let opts = match mask_options {
    Some(opts) => opts
    None => @idcard.default_mask_options()
  }
  opts.check(18)
  let reference = match today {
    Some(date) => date
    None => @civil.today_cst()
  }
  let rows : Array[IdCardBatchRow] = []
  let mut line_no = 0
  let mut seen_content = false
  for raw in csv_text.split("\n") {
    line_no += 1
    let line = strip_line_end(raw, line_no == 1)
    if line.trim().length() == 0 {
      continue
    }
    if has_header && !seen_content {
      seen_content = true
      continue
    }
    seen_content = true
    let fields = parse_record(line)
    if column < 1 || column > fields.length() {
      rows.push(IdCardBatchRow::{
        line: line_no,
        input: "",
        ok: false,
        normalized: None,
        kind: None,
        sex: None,
        birth_date: None,
        province: None,
        region: None,
        masked: None,
        error: Some("列号 \{column} 超出该行字段数 \{fields.length()}"),
      })
      continue
    }
    let cell = fields[column - 1].trim().to_owned()
    let mut failure : String? = None
    let parsed : @idcard.IdCard? = try
      Some(@idcard.parse_at(cell, reference))
    catch {
      @idcard.IdCardError::_ as error => {
        failure = Some(error.message())
        None
      }
    } noraise {
      card => card
    }
    if parsed is None {
      rows.push(IdCardBatchRow::{
        line: line_no,
        input: cell,
        ok: false,
        normalized: None,
        kind: None,
        sex: None,
        birth_date: None,
        province: None,
        region: None,
        masked: None,
        error: failure,
      })
      continue
    }
    if parsed is Some(card) {
      let province = match card.province {
        Some(province) => Some(province.name)
        None =>
          match card.kind {
            @idcard.IdCardKind::ResidencePermit(@idcard.PermitRegion::Taiwan) =>
              Some("台湾地区")
            _ => None
          }
      }
      let region = match card.region {
        Some(region) => Some(region.full_name())
        None => None
      }
      let masked = try card.mask(options=opts) catch {
        _ => ""
      } noraise {
        value => value
      }
      rows.push(IdCardBatchRow::{
        line: line_no,
        input: cell,
        ok: true,
        normalized: Some(card.number),
        kind: Some(card.kind.key()),
        sex: Some(card.sex.key()),
        birth_date: Some(card.birth_date.to_string()),
        province,
        region,
        masked: Some(masked),
        error: None,
      })
    }
  }
  rows
}

///|
/// Cleans a CSV whose `column` (1-based) holds Unified Social Credit Codes.
///
/// Same conventions as `clean_idcards`.
///
/// ```mbt check
/// test {
///   let csv =
///     #|code
///     #|91440300708461136T
///     #|91440300708461136A
///     #|
///   let rows = @batch.clean_usccs(csv, 1)
///   assert_eq(rows.length(), 2)
///   assert_true(rows[0].ok)
///   assert_eq(rows[0].region, Some("广东省 / 深圳市"))
///   assert_eq(rows[0].masked, Some("9144**********136T"))
///   assert_false(rows[1].ok)
/// }
/// ```
pub fn clean_usccs(
  csv_text : StringView,
  column : Int32,
  has_header~ : Bool = true,
  mask_options? : @mask.MaskOptions,
) -> Array[UsccBatchRow] raise @mask.MaskError {
  let opts = match mask_options {
    Some(opts) => opts
    None => @uscc.default_mask_options()
  }
  opts.check(18)
  let rows : Array[UsccBatchRow] = []
  let mut line_no = 0
  let mut seen_content = false
  for raw in csv_text.split("\n") {
    line_no += 1
    let line = strip_line_end(raw, line_no == 1)
    if line.trim().length() == 0 {
      continue
    }
    if has_header && !seen_content {
      seen_content = true
      continue
    }
    seen_content = true
    let fields = parse_record(line)
    if column < 1 || column > fields.length() {
      rows.push(UsccBatchRow::{
        line: line_no,
        input: "",
        ok: false,
        normalized: None,
        department: None,
        category: None,
        region: None,
        org_code_valid: None,
        masked: None,
        error: Some("列号 \{column} 超出该行字段数 \{fields.length()}"),
      })
      continue
    }
    let cell = fields[column - 1].trim().to_owned()
    let mut failure : String? = None
    let parsed : @uscc.Uscc? = try Some(@uscc.parse(cell)) catch {
      @uscc.UsccError::_ as error => {
        failure = Some(error.message())
        None
      }
    } noraise {
      code => code
    }
    if parsed is None {
      rows.push(UsccBatchRow::{
        line: line_no,
        input: cell,
        ok: false,
        normalized: None,
        department: None,
        category: None,
        region: None,
        org_code_valid: None,
        masked: None,
        error: failure,
      })
      continue
    }
    if parsed is Some(code) {
      let masked = try code.mask(options=opts) catch {
        _ => ""
      } noraise {
        value => value
      }
      rows.push(UsccBatchRow::{
        line: line_no,
        input: cell,
        ok: true,
        normalized: Some(code.code),
        department: code.department,
        category: code.category,
        region: Some(code.region_label()),
        org_code_valid: Some(code.org_code_valid),
        masked: Some(masked),
        error: None,
      })
    }
  }
  rows
}

///|
fn opt_string(value : String?) -> String {
  match value {
    Some(text) => text
    None => ""
  }
}

///|
fn bool_text(value : Bool) -> String {
  if value {
    "true"
  } else {
    "false"
  }
}

///|
/// Renders ID-card batch rows as CSV with a fixed header.
pub fn idcard_batch_to_csv(rows : Array[IdCardBatchRow]) -> String {
  let buf = StringBuilder()
  let header = [
    "line", "input", "ok", "normalized", "kind", "sex", "birth_date", "province",
    "region", "masked", "error",
  ]
  buf.write_string(format_record(header))
  buf.write_char('\n')
  for row in rows {
    buf.write_string(
      format_record([
        row.line.to_string(),
        row.input,
        bool_text(row.ok),
        opt_string(row.normalized),
        opt_string(row.kind),
        opt_string(row.sex),
        opt_string(row.birth_date),
        opt_string(row.province),
        opt_string(row.region),
        opt_string(row.masked),
        opt_string(row.error),
      ]),
    )
    buf.write_char('\n')
  }
  buf.to_string()
}

///|
/// Renders USCC batch rows as CSV with a fixed header.
pub fn uscc_batch_to_csv(rows : Array[UsccBatchRow]) -> String {
  let buf = StringBuilder()
  let header = [
    "line", "input", "ok", "normalized", "department", "category", "region", "org_code_valid",
    "masked", "error",
  ]
  buf.write_string(format_record(header))
  buf.write_char('\n')
  for row in rows {
    buf.write_string(
      format_record([
        row.line.to_string(),
        row.input,
        bool_text(row.ok),
        opt_string(row.normalized),
        opt_string(row.department),
        opt_string(row.category),
        opt_string(row.region),
        bool_text(row.org_code_valid.unwrap_or(false)),
        opt_string(row.masked),
        opt_string(row.error),
      ]),
    )
    buf.write_char('\n')
  }
  buf.to_string()
}

///|
/// Escapes `text` as a JSON string literal (including quotes).
pub fn json_string(text : StringView) -> String {
  "\"" + json_escape(text) + "\""
}

///|
fn json_opt_string(value : String?) -> String {
  match value {
    Some(text) => json_string(text)
    None => "null"
  }
}

///|
fn json_opt_bool(value : Bool?) -> String {
  match value {
    Some(flag) => bool_text(flag)
    None => "null"
  }
}

///|
/// Renders ID-card batch rows as JSON Lines (one object per line).
pub fn idcard_batch_to_jsonl(rows : Array[IdCardBatchRow]) -> String {
  let buf = StringBuilder()
  for row in rows {
    buf.write_string("{\"line\":")
    buf.write_string(row.line.to_string())
    buf.write_string(",\"input\":")
    buf.write_string(json_string(row.input))
    buf.write_string(",\"ok\":")
    buf.write_string(bool_text(row.ok))
    buf.write_string(",\"normalized\":")
    buf.write_string(json_opt_string(row.normalized))
    buf.write_string(",\"kind\":")
    buf.write_string(json_opt_string(row.kind))
    buf.write_string(",\"sex\":")
    buf.write_string(json_opt_string(row.sex))
    buf.write_string(",\"birth_date\":")
    buf.write_string(json_opt_string(row.birth_date))
    buf.write_string(",\"province\":")
    buf.write_string(json_opt_string(row.province))
    buf.write_string(",\"region\":")
    buf.write_string(json_opt_string(row.region))
    buf.write_string(",\"masked\":")
    buf.write_string(json_opt_string(row.masked))
    buf.write_string(",\"error\":")
    buf.write_string(json_opt_string(row.error))
    buf.write_string("}\n")
  }
  buf.to_string()
}

///|
/// Renders USCC batch rows as JSON Lines (one object per line).
pub fn uscc_batch_to_jsonl(rows : Array[UsccBatchRow]) -> String {
  let buf = StringBuilder()
  for row in rows {
    buf.write_string("{\"line\":")
    buf.write_string(row.line.to_string())
    buf.write_string(",\"input\":")
    buf.write_string(json_string(row.input))
    buf.write_string(",\"ok\":")
    buf.write_string(bool_text(row.ok))
    buf.write_string(",\"normalized\":")
    buf.write_string(json_opt_string(row.normalized))
    buf.write_string(",\"department\":")
    buf.write_string(json_opt_string(row.department))
    buf.write_string(",\"category\":")
    buf.write_string(json_opt_string(row.category))
    buf.write_string(",\"region\":")
    buf.write_string(json_opt_string(row.region))
    buf.write_string(",\"org_code_valid\":")
    buf.write_string(json_opt_bool(row.org_code_valid))
    buf.write_string(",\"masked\":")
    buf.write_string(json_opt_string(row.masked))
    buf.write_string(",\"error\":")
    buf.write_string(json_opt_string(row.error))
    buf.write_string("}\n")
  }
  buf.to_string()
}
