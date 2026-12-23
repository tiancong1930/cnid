///|
test "leap year and month lengths" {
  assert_true(@civil.is_leap_year(2000))
  assert_true(@civil.is_leap_year(2024))
  assert_false(@civil.is_leap_year(1900))
  assert_false(@civil.is_leap_year(2023))
  assert_eq(@civil.days_in_month(2024, 2), 29)
  assert_eq(@civil.days_in_month(2023, 2), 28)
  assert_eq(@civil.days_in_month(2024, 4), 30)
  assert_eq(@civil.days_in_month(2024, 12), 31)
  assert_eq(@civil.days_in_month(2024, 0), 0)
  assert_eq(@civil.days_in_month(2024, 13), 0)
}

///|
test "new validates calendar fields" {
  assert_eq(
    @civil.CivilDate::new(2024, 2, 29),
    Some({ year: 2024, month: 2, day: 29, }),
  )
  assert_eq(@civil.CivilDate::new(2023, 2, 29), None)
  assert_eq(@civil.CivilDate::new(2024, 0, 1), None)
  assert_eq(@civil.CivilDate::new(2024, 4, 31), None)
  assert_eq(@civil.CivilDate::new(0, 1, 1), None)
  assert_eq(@civil.CivilDate::new(10000, 1, 1), None)
  assert_true(@civil.CivilDate::new(2024, 1, 31).unwrap().is_valid())
  assert_false(@civil.CivilDate::{ year: 2023, month: 2, day: 29, }.is_valid())
}

///|
test "parse YYYY-MM-DD strictly" {
  assert_eq(
    @civil.CivilDate::parse("1990-02-03"),
    Some({ year: 1990, month: 2, day: 3, }),
  )
  assert_eq(
    @civil.CivilDate::parse("2024-02-29"),
    Some({ year: 2024, month: 2, day: 29, }),
  )
  assert_eq(@civil.CivilDate::parse("2024-2-09"), None)
  assert_eq(@civil.CivilDate::parse("2024/02/09"), None)
  assert_eq(@civil.CivilDate::parse("2024-02-30"), None)
  assert_eq(@civil.CivilDate::parse("2024-02-09 "), None)
  assert_eq(@civil.CivilDate::parse(""), None)
  assert_eq(@civil.CivilDate::parse("abcd-ef-gh"), None)
}

///|
test "parse compact YYYYMMDD strictly" {
  assert_eq(
    @civil.CivilDate::parse_compact("19991231"),
    Some({ year: 1999, month: 12, day: 31, }),
  )
  assert_eq(
    @civil.CivilDate::parse_compact("20000229"),
    Some({ year: 2000, month: 2, day: 29, }),
  )
  assert_eq(@civil.CivilDate::parse_compact("19000229"), None)
  assert_eq(@civil.CivilDate::parse_compact("1999123"), None)
  assert_eq(@civil.CivilDate::parse_compact("199912310"), None)
  assert_eq(@civil.CivilDate::parse_compact("1999-2-31"), None)
}

///|
test "formatting and Show" {
  let date : @civil.CivilDate = { year: 2024, month: 2, day: 29, }
  assert_eq(date.to_string(), "2024-02-29")
  assert_eq(date.to_compact(), "20240229")
  let early : @civil.CivilDate = { year: 7, month: 1, day: 2, }
  assert_eq(early.to_string(), "0007-01-02")
  assert_eq(early.to_compact(), "00070102")
  inspect(@civil.CivilDate::parse("1990-02-03").unwrap(), content="1990-02-03")
}

///|
test "to_days matches reference epoch values" {
  let cases : Array[(@civil.CivilDate, Int32)] = [
    ({ year: 1970, month: 1, day: 1, }, 0),
    ({ year: 2000, month: 1, day: 1, }, 10957),
    ({ year: 2024, month: 2, day: 29, }, 19782),
    ({ year: 1900, month: 1, day: 1, }, -25567),
    ({ year: 2099, month: 12, day: 31, }, 47481),
    ({ year: 1999, month: 12, day: 31, }, 10956),
  ]
  for pair in cases {
    let (date, days) = pair
    assert_eq(date.to_days(), days)
    assert_eq(@civil.CivilDate::from_days(days), Some(date))
  }
}

///|
test "day arithmetic round-trips across four centuries" {
  for days in [-25_567, -25_566, -719_162, -1, 0, 1, 10_957, 19_782, 47_481] {
    let date = @civil.CivilDate::from_days(days).unwrap()
    assert_eq(date.to_days(), days)
  }
  // Every day in a leap year round-trips.
  let start = @civil.CivilDate::{ year: 2024, month: 1, day: 1, }.to_days()
  for offset in 0..<366 {
    let date = @civil.CivilDate::from_days(start + offset).unwrap()
    assert_eq(date.to_days(), start + offset)
  }
  assert_eq(@civil.CivilDate::from_days(-800_000), None)
}

///|
test "ordering helpers" {
  let a : @civil.CivilDate = { year: 2024, month: 1, day: 1, }
  let b : @civil.CivilDate = { year: 2024, month: 1, day: 2, }
  assert_eq(a.compare(b), -1)
  assert_eq(b.compare(a), 1)
  assert_eq(a.compare({ year: 2024, month: 1, day: 1, }), 0)
  assert_true(a.is_before(b))
  assert_false(a.is_after(b))
  assert_true(b.is_after(a))
  assert_true(a < b)
}

///|
test "unix milliseconds in China Standard Time" {
  assert_eq(@civil.CivilDate::from_unix_millis_cst(0UL), {
    year: 1970,
    month: 1,
    day: 1,
  })
  // 1970-01-01T15:59:59.999Z is 1970-01-01 23:59:59.999 in UTC+8.
  assert_eq(@civil.CivilDate::from_unix_millis_cst(57_599_999UL), {
    year: 1970,
    month: 1,
    day: 1,
  })
  // 1970-01-01T16:00:00Z is already 1970-01-02 in UTC+8.
  assert_eq(@civil.CivilDate::from_unix_millis_cst(57_600_000UL), {
    year: 1970,
    month: 1,
    day: 2,
  })
  // 2026-12-21T00:00:00+08:00 == 2026-12-20T16:00:00Z == 1_797_782_400_000 ms.
  assert_eq(@civil.CivilDate::from_unix_millis_cst(1_797_782_400_000UL), {
    year: 2026,
    month: 12,
    day: 21,
  })
}
