///|
/// Biological sex encoded by the 17th digit of a resident ID number.
///
/// Odd sequence codes are male (`Male`), even sequence codes are female
/// (`Female`).
#derive(Eq, Debug)
pub(all) enum Sex {
  Male
  Female
}

///|
/// Region represented by a 港澳台居民居住证 address code.
#derive(Eq, Debug)
pub(all) enum PermitRegion {
  HongKong
  Macau
  Taiwan
}

///|
/// Which kind of number a validated `IdCard` was parsed from.
#derive(Eq, Debug)
pub(all) enum IdCardKind {
  /// 18-digit resident ID card (居民身份证).
  Resident18
  /// 15-digit legacy resident ID card; `IdCard::number` is the upgraded 18-digit form.
  Resident15
  /// 18-digit residence permit for Hong Kong, Macau or Taiwan residents.
  ResidencePermit(PermitRegion)
}

///|
/// A validated resident ID number.
///
/// Always stores the canonical 18-digit form in `number` (uppercase `X`), even
/// when the input was a 15-digit legacy number (`kind == Resident15`).
///
/// Construct values through `parse`, `parse_at`, `from_parts` or `generate`.
#derive(Eq, Debug)
pub(all) struct IdCard {
  kind : IdCardKind
  /// Canonical 18-digit number.
  number : String
  /// First six digits: GB/T 2260 address code.
  address_code : String
  birth_date : @civil.CivilDate
  /// Three-digit sequence code (001..999).
  sequence : Int32
  sex : Sex
  check_digit : Char
  /// Full six-digit lookup; `None` for retired/unknown county codes and the
  /// Taiwan permit code 830000.
  region : @region.Region?
  /// Province-level lookup; `None` only for the Taiwan permit code 830000.
  province : @region.Region?
}

///|
/// Errors raised while parsing, upgrading or generating resident ID numbers.
#derive(Debug, Eq)
pub(all) suberror IdCardError {
  /// Input length is neither 15 nor 18 (or a prefix passed to `compute_check_digit` is not 17).
  InvalidLength(actual~ : Int32, expected~ : String)
  /// A character outside the allowed alphabet at a 1-based position.
  InvalidCharacter(index~ : Int32, ch~ : Char)
  /// Address code is not an accepted province/county code.
  InvalidRegionCode(code~ : String)
  /// Birth-date digits are not a real date in 1900..2099.
  InvalidBirthDate(text~ : String)
  /// Birth date is later than the reference "today".
  BirthDateInFuture(date~ : String, today~ : String)
  /// Sequence code is 000 (or outside 1..999 when generating).
  InvalidSequence(sequence~ : Int32)
  /// A generated sequence code does not match the requested sex parity.
  SequenceSexMismatch(sequence~ : Int32, sex~ : Sex)
  /// The 18th check digit does not match the first 17 digits.
  ChecksumMismatch(expected~ : Char, actual~ : Char)
}

///|
/// Human-readable explanation (Chinese) for logs and CLI output.
pub fn IdCardError::message(self : IdCardError) -> String {
  match self {
    IdCardError::InvalidLength(actual~, expected~) =>
      "证件号长度应为 \{expected} 位，实际为 \{actual} 位"
    IdCardError::InvalidCharacter(index~, ch~) =>
      "第 \{index} 位包含非法字符 '\{ch}'"
    IdCardError::InvalidRegionCode(code~) =>
      "地址码 \{code} 不是有效的行政区划代码"
    IdCardError::InvalidBirthDate(text~) =>
      "出生日期码 \{text} 不是有效日期（年份需在 1900–2099 之间）"
    IdCardError::BirthDateInFuture(date~, today~) =>
      "出生日期 \{date} 晚于当前日期 \{today}"
    IdCardError::InvalidSequence(sequence~) =>
      "顺序码 \{sequence} 无效（不能为 000，生成时需在 001–999 之间）"
    IdCardError::SequenceSexMismatch(sequence~, sex~) =>
      "顺序码 \{sequence} 的奇偶性与性别（\{sex.label()}）不一致"
    IdCardError::ChecksumMismatch(expected~, actual~) =>
      "校验码应为 '\{expected}'，实际为 '\{actual}'"
  }
}

///|
/// Chinese label (`男` / `女`).
pub fn Sex::label(self : Sex) -> String {
  match self {
    Sex::Male => "男"
    Sex::Female => "女"
  }
}

///|
/// Stable machine-readable key (`male` / `female`).
pub fn Sex::key(self : Sex) -> String {
  match self {
    Sex::Male => "male"
    Sex::Female => "female"
  }
}

///|
/// Parses `male` / `female` / `m` / `f` / `男` / `女` / `1` / `0` (case-insensitive
/// for ASCII) into a `Sex`.
///
/// ```mbt check
/// test {
///   assert_eq(@idcard.Sex::parse("男"), Some(@idcard.Sex::Male))
///   assert_eq(@idcard.Sex::parse("FEMALE"), Some(@idcard.Sex::Female))
///   assert_eq(@idcard.Sex::parse("x"), None)
/// }
/// ```
pub fn Sex::parse(text : StringView) -> Sex? {
  let trimmed = text.trim()
  if trimmed == "male" || trimmed == "m" || trimmed == "男" || trimmed == "1" {
    Some(Sex::Male)
  } else if trimmed == "female" ||
    trimmed == "f" ||
    trimmed == "女" ||
    trimmed == "0" {
    Some(Sex::Female)
  } else {
    let lower = StringBuilder()
    for ch in trimmed {
      let unit = ch.to_int()
      if unit >= 'A'.to_int() && unit <= 'Z'.to_int() {
        lower.write_char((unit + 32).unsafe_to_char())
      } else {
        lower.write_char(ch)
      }
    }
    match lower.to_string() {
      "male" | "m" => Some(Sex::Male)
      "female" | "f" => Some(Sex::Female)
      _ => None
    }
  }
}

///|
/// Chinese short label (`香港` / `澳门` / `台湾`).
pub fn PermitRegion::label(self : PermitRegion) -> String {
  match self {
    PermitRegion::HongKong => "香港"
    PermitRegion::Macau => "澳门"
    PermitRegion::Taiwan => "台湾"
  }
}

///|
/// Stable machine-readable key for JSON output.
pub fn IdCardKind::key(self : IdCardKind) -> String {
  match self {
    IdCardKind::Resident18 => "resident_18"
    IdCardKind::Resident15 => "resident_15"
    IdCardKind::ResidencePermit(PermitRegion::HongKong) => "residence_permit_hk"
    IdCardKind::ResidencePermit(PermitRegion::Macau) => "residence_permit_macau"
    IdCardKind::ResidencePermit(PermitRegion::Taiwan) => "residence_permit_tw"
  }
}

///|
/// Chinese label for display.
pub fn IdCardKind::label(self : IdCardKind) -> String {
  match self {
    IdCardKind::Resident18 => "居民身份证"
    IdCardKind::Resident15 =>
      "旧版居民身份证（15 位，已升为 18 位）"
    IdCardKind::ResidencePermit(PermitRegion::HongKong) =>
      "港澳台居民居住证（香港）"
    IdCardKind::ResidencePermit(PermitRegion::Macau) =>
      "港澳台居民居住证（澳门）"
    IdCardKind::ResidencePermit(PermitRegion::Taiwan) =>
      "港澳台居民居住证（台湾）"
  }
}

///|
fn unit_is_digit(unit : Int32) -> Bool {
  unit >= '0'.to_int() && unit <= '9'.to_int()
}

///|
fn digits_to_int(text : StringView, start : Int32, count : Int32) -> Int32 {
  let mut value = 0
  for i in start..<(start + count) {
    value = value * 10 + (text[i].to_int() - '0'.to_int())
  }
  value
}

///|
fn pad3(value : Int32) -> String {
  let raw = value.to_string()
  let buf = StringBuilder()
  for _ in 0..<(3 - raw.length()) {
    buf.write_char('0')
  }
  buf.write_string(raw)
  buf.to_string()
}

///|
fn parse_birth_date(compact : StringView) -> @civil.CivilDate raise IdCardError {
  match @civil.CivilDate::parse_compact(compact) {
    Some(date) =>
      if date.year < 1900 || date.year > 2099 {
        raise IdCardError::InvalidBirthDate(text=compact.to_owned())
      } else {
        date
      }
    None => raise IdCardError::InvalidBirthDate(text=compact.to_owned())
  }
}

///|
fn ensure_not_future(
  birth_date : @civil.CivilDate,
  today : @civil.CivilDate,
) -> Unit raise IdCardError {
  if birth_date.is_after(today) {
    raise IdCardError::BirthDateInFuture(
      date=birth_date.to_string(),
      today=today.to_string(),
    )
  }
}

///|
/// Checks that a mainland address code exists in the table and belongs to one
/// of the 31 mainland province-level divisions (11..65).
fn mainland_region(
  address_code : StringView,
) -> (@region.Region, @region.Region) raise IdCardError {
  let code = address_code.to_owned()
  let region = match @region.lookup(address_code) {
    Some(region) => region
    None => raise IdCardError::InvalidRegionCode(code~)
  }
  let province = match @region.province_of(address_code) {
    Some(province) =>
      if province.code == "710000" ||
        province.code == "810000" ||
        province.code == "820000" {
        raise IdCardError::InvalidRegionCode(code~)
      } else {
        province
      }
    None => raise IdCardError::InvalidRegionCode(code~)
  }
  (province, region)
}

///|
fn parse_15_at(
  value : StringView,
  today : @civil.CivilDate,
) -> IdCard raise IdCardError {
  let upgraded = upgrade_15(value)
  let card = parse_18_at(upgraded, today)
  { ..card, kind: IdCardKind::Resident15, }
}

///|
fn parse_18_at(
  value : StringView,
  today : @civil.CivilDate,
) -> IdCard raise IdCardError {
  for i in 0..<17 {
    let unit = value[i].to_int()
    if !unit_is_digit(unit) {
      raise IdCardError::InvalidCharacter(index=i + 1, ch=unit.unsafe_to_char())
    }
  }
  let last_unit = value[17].to_int()
  let actual : Char = if unit_is_digit(last_unit) {
    last_unit.unsafe_to_char()
  } else if last_unit == 'x'.to_int() || last_unit == 'X'.to_int() {
    'X'
  } else {
    raise IdCardError::InvalidCharacter(index=18, ch=last_unit.unsafe_to_char())
  }
  let address_code = value[0:6].to_owned()
  let kind = if address_code == "810000" {
    IdCardKind::ResidencePermit(PermitRegion::HongKong)
  } else if address_code == "820000" {
    IdCardKind::ResidencePermit(PermitRegion::Macau)
  } else if address_code == "830000" {
    IdCardKind::ResidencePermit(PermitRegion::Taiwan)
  } else {
    IdCardKind::Resident18
  }
  let region : @region.Region? = @region.lookup(address_code)
  let province : @region.Region? = match kind {
    IdCardKind::ResidencePermit(PermitRegion::Taiwan) => None
    IdCardKind::Resident18 =>
      match @region.province_of(address_code) {
        Some(province) =>
          if province.code == "710000" ||
            province.code == "810000" ||
            province.code == "820000" {
            raise IdCardError::InvalidRegionCode(code=address_code)
          } else {
            Some(province)
          }
        None => raise IdCardError::InvalidRegionCode(code=address_code)
      }
    _ => @region.province_of(address_code)
  }
  let birth_text = value[6:14].to_owned()
  let birth_date = parse_birth_date(birth_text)
  ensure_not_future(birth_date, today)
  let sequence = digits_to_int(value, 14, 3)
  if sequence == 0 {
    raise IdCardError::InvalidSequence(sequence=0)
  }
  let expected = compute_check_digit(value[0:17])
  if expected != actual {
    raise IdCardError::ChecksumMismatch(expected~, actual~)
  }
  let sex = if sequence % 2 == 1 { Sex::Male } else { Sex::Female }
  IdCard::{
    kind,
    number: value[0:17].to_owned() + actual.to_string(),
    address_code,
    birth_date,
    sequence,
    sex,
    check_digit: actual,
    region,
    province,
  }
}

///|
/// Parses and validates a 15-digit or 18-digit resident ID number against an
/// explicit reference date.
///
/// * 15-digit legacy numbers are validated and upgraded to their canonical
///   18-digit form (`kind == Resident15`).
/// * 18-digit numbers accept a lowercase `x` check digit and normalize it to `X`.
/// * Address codes 810000 / 820000 / 830000 are accepted as 港澳台居民居住证.
/// * 17-digit prefixes, uppercase/lowercase rules, birth-date ordering and
///   checksum are checked in that order; the first failure is raised.
///
/// ```mbt check
/// test {
///   let card = @idcard.parse_at("11010519491231002x", @civil.CivilDate::{
///     year: 2026,
///     month: 12,
///     day: 21,
///   })
///   assert_eq(card.number, "11010519491231002X")
///   assert_eq(card.birth_date.to_string(), "1949-12-31")
///   assert_eq(card.sex, @idcard.Sex::Female)
///   assert_eq(card.province.unwrap().name, "北京市")
/// }
/// ```
pub fn parse_at(
  value : StringView,
  today : @civil.CivilDate,
) -> IdCard raise IdCardError {
  match value.length() {
    18 => parse_18_at(value, today)
    15 => parse_15_at(value, today)
    actual => raise IdCardError::InvalidLength(actual~, expected="15 或 18")
  }
}

///|
/// Parses and validates a resident ID number using `today` (China Standard
/// Time) as the reference date when omitted.
pub fn parse(
  value : StringView,
  today? : @civil.CivilDate,
) -> IdCard raise IdCardError {
  let reference = match today {
    Some(date) => date
    None => @civil.today_cst()
  }
  parse_at(value, reference)
}

///|
/// Returns whether `value` is a valid resident ID number as of `today`.
pub fn validate_at(value : StringView, today : @civil.CivilDate) -> Bool {
  try {
    ignore(parse_at(value, today))
    true
  } catch {
    _ => false
  } noraise {
    _ => true
  }
}

///|
/// Returns whether `value` is a valid resident ID number as of today.
pub fn validate(value : StringView, today? : @civil.CivilDate) -> Bool {
  let reference = match today {
    Some(date) => date
    None => @civil.today_cst()
  }
  validate_at(value, reference)
}

///|
/// Full age in completed years on `on`, or `None` when `on` is before the birth date.
///
/// ```mbt check
/// test {
///   let today = @civil.CivilDate::{ year: 2026, month: 12, day: 21, }
///   let card = @idcard.parse_at("11010519491231002X", today)
///   assert_eq(card.age_on(today), Some(76))
///   assert_eq(
///     card.age_on(@civil.CivilDate::{ year: 2026, month: 12, day: 31, }),
///     Some(77),
///   )
///   assert_eq(
///     card.age_on(@civil.CivilDate::{ year: 1949, month: 12, day: 30, }),
///     None,
///   )
/// }
/// ```
pub fn IdCard::age_on(self : IdCard, on : @civil.CivilDate) -> Int32? {
  if on.is_before(self.birth_date) {
    return None
  }
  let mut age = on.year - self.birth_date.year
  if on.month < self.birth_date.month ||
    (on.month == self.birth_date.month && on.day < self.birth_date.day) {
    age -= 1
  }
  Some(age)
}

///|
/// Returns whether the person is 18 or older on `on`.
pub fn IdCard::is_adult_on(self : IdCard, on : @civil.CivilDate) -> Bool {
  match self.age_on(on) {
    Some(age) => age >= 18
    None => false
  }
}
