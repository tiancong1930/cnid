///|
/// A validated Unified Social Credit Code (统一社会信用代码, GB 32100-2015).
///
/// Construct values through `parse`, `complete` or `generate`.
#derive(Eq, Debug)
pub(all) struct Uscc {
  /// Canonical 18-character uppercase code.
  code : String
  /// Position 1: registration authority department code.
  department_code : Char
  /// Decoded department name, or `None` for a code outside the GB 32100 tables.
  department : String?
  /// Position 2: organization category code.
  category_code : Char
  /// Decoded category name, or `None` when unknown for the department.
  category : String?
  /// Positions 3-8: registration authority GB/T 2260 region code.
  region_code : String
  /// Full region lookup; `None` for 100000 (national level) and retired codes.
  region : @region.Region?
  /// Province-level lookup; `None` for 100000 and unknown prefixes.
  province : @region.Region?
  /// Positions 9-17: subject/organization code (GB 11714).
  org_code : String
  /// Whether the 9th character of `org_code` passes the GB 11714 check.
  org_code_valid : Bool
  /// Position 18: USCC check character.
  check_digit : Char
}

///|
/// Errors raised while parsing, completing or generating USCC values.
#derive(Debug, Eq)
pub(all) suberror UsccError {
  InvalidLength(actual~ : Int32, expected~ : String)
  /// A character outside the 31-character GB 32100 alphabet (digits + uppercase
  /// letters excluding I, O, Z, S, V), at a 1-based position.
  InvalidCharacter(index~ : Int32, ch~ : Char)
  /// Region part is neither 100000 nor a code with a valid province prefix.
  InvalidRegionCode(code~ : String)
  /// Department code has no GB 32100 table entry (only raised by `generate`).
  InvalidDepartment(code~ : Char)
  /// Category code is not defined for the department (only raised by `generate`).
  InvalidCategory(department~ : Char, category~ : Char)
  /// The 18th check character does not match the first 17 characters.
  ChecksumMismatch(expected~ : Char, actual~ : Char)
}

///|
/// Human-readable explanation (Chinese) for logs and CLI output.
pub fn UsccError::message(self : UsccError) -> String {
  match self {
    UsccError::InvalidLength(actual~, expected~) =>
      "统一社会信用代码长度应为 \{expected} 位，实际为 \{actual} 位"
    UsccError::InvalidCharacter(index~, ch~) =>
      "第 \{index} 位包含非法字符 '\{ch}'（可用字符：数字及除 I、O、Z、S、V 外的大写字母）"
    UsccError::InvalidRegionCode(code~) =>
      "登记管理机关行政区划码 \{code} 无效（应为 100000 或有效的行政区划代码）"
    UsccError::InvalidDepartment(code~) =>
      "登记管理部门代码 '\{code}' 不在 GB 32100 对照表中"
    UsccError::InvalidCategory(department~, category~) =>
      "机构类别代码 '\{department}\{category}' 不在 GB 32100 对照表中"
    UsccError::ChecksumMismatch(expected~, actual~) =>
      "校验码应为 '\{expected}'，实际为 '\{actual}'"
  }
}

///|
/// The 31-character alphabet defined by GB 32100-2015.
///
/// ```mbt check
/// test {
///   assert_eq(@uscc.alphabet().length(), 31)
///   assert_false(@uscc.alphabet().contains("I"))
///   assert_false(@uscc.alphabet().contains("O"))
///   assert_false(@uscc.alphabet().contains("Z"))
///   assert_false(@uscc.alphabet().contains("S"))
///   assert_false(@uscc.alphabet().contains("V"))
/// }
/// ```
pub fn alphabet() -> String {
  uscc_charset
}

///|
/// ASCII uppercase helper for letters; other characters are returned unchanged.
fn to_upper(ch : Char) -> Char {
  let unit = ch.to_int()
  if unit >= 'a'.to_int() && unit <= 'z'.to_int() {
    (unit - 32).unsafe_to_char()
  } else {
    ch
  }
}

///|
/// Position of `ch` in the 31-character USCC alphabet (0..30), or `None` when
/// the character is not allowed. This is the value used by the GB 32100 check
/// formula (characters are numbered consecutively, so `J` maps to 18).
///
/// Note: organization-code check digits (GB 11714) use a different letter
/// valuation (`A` = 10 .. `Z` = 35, including skipped letters); see
/// `org_check_digit`.
///
/// ```mbt check
/// test {
///   assert_eq(@uscc.char_value('0'), Some(0))
///   assert_eq(@uscc.char_value('9'), Some(9))
///   assert_eq(@uscc.char_value('A'), Some(10))
///   assert_eq(@uscc.char_value('J'), Some(18))
///   assert_eq(@uscc.char_value('Y'), Some(30))
///   assert_eq(@uscc.char_value('I'), None)
///   assert_eq(@uscc.char_value('a'), Some(10))
/// }
/// ```
pub fn char_value(ch : Char) -> Int32? {
  let upper = to_upper(ch)
  for i in 0..<31 {
    if uscc_charset.get_char(i) == Some(upper) {
      return Some(i)
    }
  }
  None
}

///|
/// GB 32100 表2: registration authority department names.
///
/// ```mbt check
/// test {
///   assert_eq(@uscc.department_name('9'), Some("工商"))
///   assert_eq(@uscc.department_name('5'), Some("民政"))
///   assert_eq(@uscc.department_name('B'), None)
/// }
/// ```
pub fn department_name(code : Char) -> String? {
  match to_upper(code) {
    '1' => Some("机构编制")
    '2' => Some("外交")
    '3' => Some("司法行政")
    '4' => Some("文化")
    '5' => Some("民政")
    '6' => Some("旅游")
    '7' => Some("宗教")
    '8' => Some("工会")
    '9' => Some("工商")
    'A' => Some("中央军委改革和编制办公室")
    'N' => Some("农业")
    'Y' => Some("其他")
    _ => None
  }
}

///|
/// GB 32100 表3: organization category names, keyed by department code and
/// category code.
///
/// ```mbt check
/// test {
///   assert_eq(@uscc.category_name('9', '1'), Some("企业"))
///   assert_eq(@uscc.category_name('9', '2'), Some("个体工商户"))
///   assert_eq(@uscc.category_name('5', '3'), Some("基金会"))
///   assert_eq(@uscc.category_name('9', '4'), None)
///   assert_eq(@uscc.category_name('B', '1'), None)
/// }
/// ```
pub fn category_name(department : Char, category : Char) -> String? {
  let cat = to_upper(category)
  match to_upper(department) {
    '1' =>
      match cat {
        '1' => Some("机关")
        '2' => Some("事业单位")
        '3' => Some("中央编办直接管理机构编制的群众团体")
        '9' => Some("其他")
        _ => None
      }
    '2' =>
      match cat {
        '1' => Some("外国常驻新闻机构")
        '9' => Some("其他")
        _ => None
      }
    '3' =>
      match cat {
        '1' => Some("律师执业机构")
        '2' => Some("公证处")
        '3' => Some("基层法律服务所")
        '4' => Some("司法鉴定机构")
        '5' => Some("仲裁委员会")
        '9' => Some("其他")
        _ => None
      }
    '4' =>
      match cat {
        '1' => Some("外国在华文化中心")
        '9' => Some("其他")
        _ => None
      }
    '5' =>
      match cat {
        '1' => Some("社会团体")
        '2' => Some("民办非企业单位")
        '3' => Some("基金会")
        '9' => Some("其他")
        _ => None
      }
    '6' =>
      match cat {
        '1' => Some("外国旅游部门常驻代表机构")
        '2' =>
          Some(
            "港澳台地区旅游部门常驻内地（大陆）代表机构",
          )
        '9' => Some("其他")
        _ => None
      }
    '7' =>
      match cat {
        '1' => Some("宗教活动场所")
        '2' => Some("宗教院校")
        '9' => Some("其他")
        _ => None
      }
    '8' =>
      match cat {
        '1' => Some("基层工会")
        '9' => Some("其他")
        _ => None
      }
    '9' =>
      match cat {
        '1' => Some("企业")
        '2' => Some("个体工商户")
        '3' => Some("农民专业合作社")
        _ => None
      }
    'A' =>
      match cat {
        '1' => Some("军队事业单位")
        '9' => Some("其他")
        _ => None
      }
    'N' =>
      match cat {
        '1' => Some("组级集体经济组织")
        '2' => Some("村级集体经济组织")
        '3' => Some("乡镇级集体经济组织")
        '9' => Some("其他")
        _ => None
      }
    'Y' =>
      match cat {
        '1' => Some("其他")
        _ => None
      }
    _ => None
  }
}

///|
fn normalize_chars(value : StringView) -> Array[Char] raise UsccError {
  let chars : Array[Char] = []
  for i in 0..<value.length() {
    let unit = value[i].to_int()
    let original = unit.unsafe_to_char()
    let upper = to_upper(original)
    if char_value(upper) is None {
      raise UsccError::InvalidCharacter(index=i + 1, ch=original)
    }
    chars.push(upper)
  }
  chars
}

///|
fn chars_to_string(chars : Array[Char], start : Int32, count : Int32) -> String {
  let buf = StringBuilder()
  for i in start..<(start + count) {
    buf.write_char(chars[i])
  }
  buf.to_string()
}

///|
/// Parses and validates an 18-character Unified Social Credit Code.
///
/// Lowercase letters are accepted and normalized to uppercase. The check order
/// is: length, alphabet, region code, checksum. Unknown department/category
/// codes do not fail parsing; their decoded names are simply `None`.
///
/// ```mbt check
/// test {
///   let code = @uscc.parse("91440300708461136t")
///   assert_eq(code.code, "91440300708461136T")
///   assert_eq(code.department, Some("工商"))
///   assert_eq(code.category, Some("企业"))
///   assert_eq(code.region.unwrap().name, "深圳市")
///   assert_eq(code.province.unwrap().name, "广东省")
///   assert_eq(code.org_code, "708461136")
///   assert_true(code.org_code_valid)
/// }
/// ```
pub fn parse(value : StringView) -> Uscc raise UsccError {
  if value.length() != 18 {
    raise UsccError::InvalidLength(actual=value.length(), expected="18")
  }
  let chars = normalize_chars(value)
  let department_code = chars[0]
  let category_code = chars[1]
  let region_code = chars_to_string(chars, 2, 6)
  let region : @region.Region? = if region_code == "100000" {
    None
  } else {
    match @region.province_of(region_code) {
      Some(_) => @region.lookup(region_code)
      None => raise UsccError::InvalidRegionCode(code=region_code)
    }
  }
  let province : @region.Region? = if region_code == "100000" {
    None
  } else {
    @region.province_of(region_code)
  }
  let expected = compute_check_from_chars(chars, 17)
  let actual = chars[17]
  if expected != actual {
    raise UsccError::ChecksumMismatch(expected~, actual~)
  }
  let org_code = chars_to_string(chars, 8, 9)
  Uscc::{
    code: chars_to_string(chars, 0, 18),
    department_code,
    department: department_name(department_code),
    category_code,
    category: category_name(department_code, category_code),
    region_code,
    region,
    province,
    org_code,
    org_code_valid: org_code_valid(org_code),
    check_digit: actual,
  }
}

///|
/// Returns whether `value` is a valid Unified Social Credit Code.
///
/// ```mbt check
/// test {
///   assert_true(@uscc.validate("91350100M000100Y43"))
///   assert_false(@uscc.validate("91350100M000100Y44"))
/// }
/// ```
pub fn validate(value : StringView) -> Bool {
  try {
    ignore(parse(value))
    true
  } catch {
    _ => false
  } noraise {
    _ => true
  }
}

///|
/// Human-readable region for display: `国家级` for 100000, otherwise the full
/// path when known (`广东省 / 深圳市`) or the raw region code.
pub fn Uscc::region_label(self : Uscc) -> String {
  if self.region_code == "100000" {
    "国家级"
  } else {
    match self.region {
      Some(region) => region.full_name()
      None =>
        match self.province {
          Some(province) => province.full_name() + " / " + self.region_code
          None => self.region_code
        }
    }
  }
}
