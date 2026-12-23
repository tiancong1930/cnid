///|
/// A proleptic Gregorian calendar date.
///
/// `CivilDate` is a plain value type: it carries no time zone and no clock.
/// Use `CivilDate::new` or `CivilDate::parse` to obtain validated values.
///
/// ```mbt check
/// test {
///   let date = @civil.CivilDate::parse("1990-02-03")
///   assert_true(date is Some({ year: 1990, month: 2, day: 3, }))
/// }
/// ```
#derive(Eq, Debug)
pub(all) struct CivilDate {
  year : Int32
  month : Int32
  day : Int32
}

///|
/// Returns whether `year` is a leap year in the proleptic Gregorian calendar.
///
/// ```mbt check
/// test {
///   assert_true(@civil.is_leap_year(2000))
///   assert_false(@civil.is_leap_year(1900))
///   assert_true(@civil.is_leap_year(2024))
/// }
/// ```
pub fn is_leap_year(year : Int32) -> Bool {
  year % 4 == 0 && (year % 100 != 0 || year % 400 == 0)
}

///|
/// Returns the number of days in `month` of `year`, or `0` for an invalid month.
pub fn days_in_month(year : Int32, month : Int32) -> Int32 {
  match month {
    1 | 3 | 5 | 7 | 8 | 10 | 12 => 31
    4 | 6 | 9 | 11 => 30
    2 => if is_leap_year(year) { 29 } else { 28 }
    _ => 0
  }
}

///|
/// Creates a validated date, or `None` when the calendar fields are invalid.
///
/// ```mbt check
/// test {
///   assert_true(@civil.CivilDate::new(2024, 2, 29) is Some(_))
///   assert_true(@civil.CivilDate::new(2023, 2, 29) is None)
///   assert_true(@civil.CivilDate::new(2024, 13, 1) is None)
/// }
/// ```
pub fn CivilDate::new(year : Int32, month : Int32, day : Int32) -> CivilDate? {
  if year < 1 || year > 9999 {
    return None
  }
  if month < 1 || month > 12 {
    return None
  }
  let limit = days_in_month(year, month)
  if day < 1 || day > limit {
    return None
  }
  Some({ year, month, day, })
}

///|
/// Returns whether the calendar fields form a real Gregorian date.
pub fn CivilDate::is_valid(self : CivilDate) -> Bool {
  self.year >= 1 &&
  self.year <= 9999 &&
  self.month >= 1 &&
  self.month <= 12 &&
  self.day >= 1 &&
  self.day <= days_in_month(self.year, self.month)
}

///|
fn parse_digits(text : StringView, start : Int32, count : Int32) -> Int32? {
  if start < 0 || count <= 0 || start + count > text.length() {
    return None
  }
  for i in start..<(start + count) {
    let unit = text[i].to_int()
    if unit < '0'.to_int() || unit > '9'.to_int() {
      return None
    }
  }
  let mut value = 0
  for i in start..<(start + count) {
    value = value * 10 + (text[i].to_int() - '0'.to_int())
  }
  Some(value)
}

///|
/// Parses a strict `YYYY-MM-DD` date.
///
/// ```mbt check
/// test {
///   assert_eq(
///     @civil.CivilDate::parse("2024-02-29"),
///     Some({ year: 2024, month: 2, day: 29, }),
///   )
///   assert_eq(@civil.CivilDate::parse("2024-2-9"), None)
/// }
/// ```
pub fn CivilDate::parse(text : StringView) -> CivilDate? {
  if text.length() != 10 {
    return None
  }
  if text[4] != '-' || text[7] != '-' {
    return None
  }
  match
    (
      parse_digits(text, 0, 4),
      parse_digits(text, 5, 2),
      parse_digits(text, 8, 2),
    ) {
    (Some(year), Some(month), Some(day)) => CivilDate::new(year, month, day)
    _ => None
  }
}

///|
/// Parses a strict compact `YYYYMMDD` date, the form used inside ID numbers.
///
/// ```mbt check
/// test {
///   assert_eq(
///     @civil.CivilDate::parse_compact("19991231"),
///     Some({ year: 1999, month: 12, day: 31, }),
///   )
///   assert_eq(@civil.CivilDate::parse_compact("19990230"), None)
/// }
/// ```
pub fn CivilDate::parse_compact(text : StringView) -> CivilDate? {
  if text.length() != 8 {
    return None
  }
  match
    (
      parse_digits(text, 0, 4),
      parse_digits(text, 4, 2),
      parse_digits(text, 6, 2),
    ) {
    (Some(year), Some(month), Some(day)) => CivilDate::new(year, month, day)
    _ => None
  }
}

///|
fn pad_int(value : Int32, width : Int32) -> String {
  let raw = value.to_string()
  let buf = StringBuilder()
  for _ in 0..<(width - raw.length()) {
    buf.write_char('0')
  }
  buf.write_string(raw)
  buf.to_string()
}

///|
/// Formats the date as `YYYY-MM-DD`.
pub fn CivilDate::to_string(self : CivilDate) -> String {
  "\{pad_int(self.year, 4)}-\{pad_int(self.month, 2)}-\{pad_int(self.day, 2)}"
}

///|
/// Formats the date as compact `YYYYMMDD`.
pub fn CivilDate::to_compact(self : CivilDate) -> String {
  "\{pad_int(self.year, 4)}\{pad_int(self.month, 2)}\{pad_int(self.day, 2)}"
}

///|
/// Days since 1970-01-01 (negative before that date).
///
/// Uses Howard Hinnant's civil-calendar algorithm and is valid for all
/// proleptic Gregorian dates used by this library.
pub fn CivilDate::to_days(self : CivilDate) -> Int32 {
  let y = if self.month <= 2 { self.year - 1 } else { self.year }
  let era = {
    let q = y / 400
    let r = y % 400
    if r < 0 {
      q - 1
    } else {
      q
    }
  }
  let yoe = y - era * 400
  let m = self.month
  let doy = (153 * (m + (if m > 2 { -3 } else { 9 })) + 2) / 5 + self.day - 1
  let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
  era * 146097 + doe - 719468
}

///|
/// Builds the date `days` days after 1970-01-01, or `None` outside years 1..9999.
pub fn CivilDate::from_days(days : Int32) -> CivilDate? {
  let z = days + 719468
  let era = {
    let q = z / 146097
    let r = z % 146097
    if r < 0 {
      q - 1
    } else {
      q
    }
  }
  let doe = z - era * 146097
  let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
  let y = yoe + era * 400
  let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
  let mp = (5 * doy + 2) / 153
  let d = doy - (153 * mp + 2) / 5 + 1
  let m = mp + (if mp < 10 { 3 } else { -9 })
  let year = y + (if m <= 2 { 1 } else { 0 })
  CivilDate::new(year, m, d)
}

///|
/// Three-way chronological comparison (`-1`, `0`, `1`).
pub fn CivilDate::compare(self : CivilDate, other : CivilDate) -> Int32 {
  let a = self.to_days()
  let b = other.to_days()
  if a < b {
    -1
  } else if a > b {
    1
  } else {
    0
  }
}

///|
pub fn CivilDate::is_before(self : CivilDate, other : CivilDate) -> Bool {
  self.to_days() < other.to_days()
}

///|
pub fn CivilDate::is_after(self : CivilDate, other : CivilDate) -> Bool {
  self.to_days() > other.to_days()
}

///|
pub impl Show for CivilDate with fn output(self, logger) {
  logger.write_string(self.to_string())
}

///|
pub impl Compare for CivilDate with fn compare(self, other) {
  self.to_days().compare(other.to_days())
}

///|
/// Converts Unix milliseconds to a calendar date in China Standard Time (UTC+8).
///
/// ```mbt check
/// test {
///   // 1970-01-01T16:00:00Z is already 1970-01-02 in UTC+8.
///   assert_eq(@civil.CivilDate::from_unix_millis_cst(57_600_000UL), {
///     year: 1970,
///     month: 1,
///     day: 2,
///   })
///   assert_eq(@civil.CivilDate::from_unix_millis_cst(57_599_999UL), {
///     year: 1970,
///     month: 1,
///     day: 1,
///   })
/// }
/// ```
pub fn CivilDate::from_unix_millis_cst(millis : UInt64) -> CivilDate {
  let seconds = millis / 1000UL
  let local_days = (seconds + 28_800UL) / 86_400UL
  match CivilDate::from_days(local_days.to_int()) {
    Some(date) => date
    None => { year: 1970, month: 1, day: 1, }
  }
}

///|
/// Today's date in China Standard Time (UTC+8), read from the system clock.
///
/// Prefer passing an explicit `today` to pure APIs when determinism matters;
/// this helper is the default clock used when callers omit it.
pub fn today_cst() -> CivilDate {
  CivilDate::from_unix_millis_cst(@env.now())
}
