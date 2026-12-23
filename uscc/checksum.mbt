///|
/// GB 32100-2015 alphabet: digits plus uppercase letters without I, O, Z, S, V.
let uscc_charset : String = "0123456789ABCDEFGHJKLMNPQRTUWXY"

///|
/// GB 32100-2015 weights for positions 1..17 (3^(i-1) mod 31).
let uscc_weights : FixedArray[Int32] = [
  1, 3, 9, 27, 19, 26, 16, 17, 20, 29, 25, 13, 8, 24, 10, 30, 28,
]

///|
/// GB 11714-1997 weights for the first 8 characters of an organization code.
let org_weights : FixedArray[Int32] = [3, 7, 9, 10, 5, 8, 4, 2]

///|
fn compute_check_from_chars(chars : Array[Char], count : Int32) -> Char {
  let mut sum = 0
  for i in 0..<count {
    let value = match char_value(chars[i]) {
      Some(value) => value
      None => 0
    }
    sum += value * uscc_weights[i]
  }
  let index = (31 - sum % 31) % 31
  match uscc_charset.get_char(index) {
    Some(ch) => ch
    None => '0'
  }
}

///|
/// Computes the 18th check character from the first 17 characters.
///
/// Formula (GB 32100-2015): `C = (31 - Σ(value_i × weight_i) mod 31) mod 31`.
///
/// ```mbt check
/// test {
///   assert_eq(@uscc.check_digit("91440300708461136"), 'T')
///   assert_eq(@uscc.check_digit("91330100716105852"), 'F')
///   assert_eq(@uscc.check_digit("91350100m000100y4"), '3')
/// }
/// ```
pub fn check_digit(prefix17 : StringView) -> Char raise UsccError {
  if prefix17.length() != 17 {
    raise UsccError::InvalidLength(actual=prefix17.length(), expected="17")
  }
  let chars = normalize_chars(prefix17)
  compute_check_from_chars(chars, 17)
}

///|
/// Validates a 17-character prefix, upper-cases it and appends its check
/// character.
///
/// ```mbt check
/// test {
///   assert_eq(@uscc.complete("91350100m000100y4"), "91350100M000100Y43")
/// }
/// ```
pub fn complete(prefix17 : StringView) -> String raise UsccError {
  if prefix17.length() != 17 {
    raise UsccError::InvalidLength(actual=prefix17.length(), expected="17")
  }
  let chars = normalize_chars(prefix17)
  let check = compute_check_from_chars(chars, 17)
  let buf = StringBuilder()
  for ch in chars {
    buf.write_char(ch)
  }
  buf.write_char(check)
  buf.to_string()
}

///|
/// GB 11714-1997 character value: digits 0..9, letters A=10 .. Z=35.
fn org_char_value(ch : Char) -> Int32? {
  let unit = to_upper(ch).to_int()
  if unit >= '0'.to_int() && unit <= '9'.to_int() {
    Some(unit - '0'.to_int())
  } else if unit >= 'A'.to_int() && unit <= 'Z'.to_int() {
    Some(unit - 'A'.to_int() + 10)
  } else {
    None
  }
}

///|
/// Computes the GB 11714-1997 check character for an 8-character organization
/// code body.
///
/// ```mbt check
/// test {
///   assert_eq(@uscc.org_check_digit("70846113"), '6')
///   assert_eq(@uscc.org_check_digit("M000100Y"), '4')
///   assert_eq(@uscc.org_check_digit("YYYYYYYY"), '7')
/// }
/// ```
pub fn org_check_digit(body8 : StringView) -> Char raise UsccError {
  if body8.length() != 8 {
    raise UsccError::InvalidLength(actual=body8.length(), expected="8")
  }
  let chars = normalize_chars(body8)
  let mut sum = 0
  for i in 0..<8 {
    let value = match org_char_value(chars[i]) {
      Some(value) => value
      None => 0
    }
    sum += value * org_weights[i]
  }
  let remainder = 11 - sum % 11
  if remainder == 11 {
    '0'
  } else if remainder == 10 {
    'X'
  } else {
    (remainder + '0'.to_int()).unsafe_to_char()
  }
}

///|
/// Checks whether a 9-character organization code passes the GB 11714 check.
///
/// The USCC standard only defines the 18th check character, so an invalid
/// organization-code check digit does not make `parse` fail; it is reported in
/// `Uscc::org_code_valid` instead.
///
/// ```mbt check
/// test {
///   assert_true(@uscc.org_code_valid("708461136"))
///   assert_true(@uscc.org_code_valid("M000100Y4"))
///   assert_false(@uscc.org_code_valid("708461137"))
///   assert_false(@uscc.org_code_valid("70846113"))
///   assert_false(@uscc.org_code_valid("7084611I6"))
/// }
/// ```
pub fn org_code_valid(org_code : StringView) -> Bool {
  if org_code.length() != 9 {
    return false
  }
  let last = to_upper(org_code[8].to_int().unsafe_to_char())
  let expected : Char? = try Some(org_check_digit(org_code[0:8])) catch {
    _ => None
  } noraise {
    value => value
  }
  match expected {
    Some(ch) => ch == last
    None => false
  }
}
