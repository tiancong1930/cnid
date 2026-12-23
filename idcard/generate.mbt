///|
/// Builds a valid 18-digit resident ID number from explicit parts.
///
/// `address_code` must be an existing mainland region code (province prefix
/// 11..65), `birth_date` must be a real date in 1900..2099 not later than
/// `today`, and `sequence` must be in 1..999. The sex is derived from the
/// parity of `sequence`.
///
/// ```mbt check
/// test {
///   let today = @civil.CivilDate::{ year: 2026, month: 12, day: 21, }
///   let card = @idcard.from_parts_at(
///     "440305",
///     @civil.CivilDate::{ year: 1995, month: 8, day: 20, },
///     123,
///     today,
///   )
///   assert_eq(card.number, "440305199508201235")
///   assert_eq(card.sex, @idcard.Sex::Male)
///   assert_eq(card.region.unwrap().name, "南山区")
/// }
/// ```
pub fn from_parts_at(
  address_code : StringView,
  birth_date : @civil.CivilDate,
  sequence : Int32,
  today : @civil.CivilDate,
) -> IdCard raise IdCardError {
  let code = address_code.to_owned()
  let valid_region = match @region.lookup(address_code) {
    Some(_) =>
      match @region.province_of(address_code) {
        Some(province) => {
          let pc = province.code
          pc != "710000" && pc != "810000" && pc != "820000"
        }
        None => false
      }
    None => false
  }
  if !valid_region {
    raise IdCardError::InvalidRegionCode(code~)
  }
  if !birth_date.is_valid() || birth_date.year < 1900 || birth_date.year > 2099 {
    raise IdCardError::InvalidBirthDate(text=birth_date.to_string())
  }
  ensure_not_future(birth_date, today)
  if sequence < 1 || sequence > 999 {
    raise IdCardError::InvalidSequence(sequence~)
  }
  let first17 = code + birth_date.to_compact() + pad3(sequence)
  let check_digit = compute_check_digit(first17)
  parse_at(first17 + check_digit.to_string(), today)
}

///|
/// Same as `from_parts_at`, defaulting `today` to the current date in UTC+8.
pub fn from_parts(
  address_code : StringView,
  birth_date : @civil.CivilDate,
  sequence : Int32,
  today? : @civil.CivilDate,
) -> IdCard raise IdCardError {
  let reference = match today {
    Some(date) => date
    None => @civil.today_cst()
  }
  from_parts_at(address_code, birth_date, sequence, reference)
}

///|
/// Generates a synthetic valid ID number for the given region, birth date and
/// sex, drawing the sequence code from `rng`.
///
/// `rng` is injected so callers control randomness (tests can pass a seeded
/// generator or a constant closure). Odd sequence codes are produced for
/// `Male` (1..999) and even codes for `Female` (2..998).
///
/// ```mbt check
/// test {
///   let today = @civil.CivilDate::{ year: 2026, month: 12, day: 21, }
///   let card = @idcard.generate(
///     "110105",
///     @civil.CivilDate::{ year: 2000, month: 1, day: 1, },
///     @idcard.Sex::Female,
///     fn() { 0UL },
///     today~,
///   )
///   assert_eq(card.number, "110105200001010024")
///   assert_eq(card.sex, @idcard.Sex::Female)
///   assert_eq(card.sequence, 2)
/// }
/// ```
pub fn generate(
  region_code : StringView,
  birth_date : @civil.CivilDate,
  sex : Sex,
  rng : () -> UInt64,
  today? : @civil.CivilDate,
) -> IdCard raise IdCardError {
  let reference = match today {
    Some(date) => date
    None => @civil.today_cst()
  }
  let draw = (rng() % 500UL).to_int()
  let sequence = match sex {
    Sex::Male => draw * 2 + 1
    Sex::Female => draw % 499 * 2 + 2
  }
  from_parts_at(region_code, birth_date, sequence, reference)
}
