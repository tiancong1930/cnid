///|
/// Weights for the ISO 7064:1983 MOD 11-2 check digit (GB 11643).
let check_weights : FixedArray[Int32] = [
  7, 9, 10, 5, 8, 4, 2, 1, 6, 3, 7, 9, 10, 5, 8, 4, 2,
]

///|
/// Remainder 0..10 mapped to the check character.
let check_chars : String = "10X98765432"

///|
/// Computes the 18th check character from the first 17 digits.
///
/// ```mbt check
/// test {
///   assert_eq(@idcard.compute_check_digit("11010519491231002"), 'X')
///   assert_eq(@idcard.compute_check_digit("11010519491231001"), '1')
/// }
/// ```
pub fn compute_check_digit(first17 : StringView) -> Char raise IdCardError {
  if first17.length() != 17 {
    raise IdCardError::InvalidLength(actual=first17.length(), expected="17")
  }
  let mut sum = 0
  for i in 0..<17 {
    let unit = first17[i].to_int()
    if !unit_is_digit(unit) {
      raise IdCardError::InvalidCharacter(index=i + 1, ch=unit.unsafe_to_char())
    }
    sum += (unit - '0'.to_int()) * check_weights[i]
  }
  match check_chars.get_char(sum % 11) {
    Some(ch) => ch
    None => '0'
  }
}

///|
/// Validates a 15-digit legacy number and returns its canonical 18-digit form.
///
/// The upgrade inserts `19` before the two-digit year and appends the check
/// character. 15-digit numbers never carry 港澳台居住证 address codes.
///
/// ```mbt check
/// test {
///   assert_eq(@idcard.upgrade_15("110105491231002"), "11010519491231002X")
/// }
/// ```
pub fn upgrade_15(value : StringView) -> String raise IdCardError {
  if value.length() != 15 {
    raise IdCardError::InvalidLength(actual=value.length(), expected="15")
  }
  for i in 0..<15 {
    let unit = value[i].to_int()
    if !unit_is_digit(unit) {
      raise IdCardError::InvalidCharacter(index=i + 1, ch=unit.unsafe_to_char())
    }
  }
  let address_code = value[0:6].to_owned()
  let _ = mainland_region(address_code)
  let birth_text = "19" + value[6:12].to_owned()
  let birth_date = parse_birth_date(birth_text)
  let sequence = digits_to_int(value, 12, 3)
  if sequence == 0 {
    raise IdCardError::InvalidSequence(sequence=0)
  }
  let first17 = address_code + birth_date.to_compact() + pad3(sequence)
  let check_digit = compute_check_digit(first17)
  first17 + check_digit.to_string()
}
