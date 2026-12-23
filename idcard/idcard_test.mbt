///|
let today : @civil.CivilDate = { year: 2026, month: 12, day: 21, }

///|
fn expect_parse_error(
  value : String,
  on : @civil.CivilDate,
) -> @idcard.IdCardError raise {
  let outcome : @idcard.IdCardError? = try @idcard.parse_at(value, on) catch {
    @idcard.IdCardError::_ as error => Some(error)
  } noraise {
    _ => None
  }
  match outcome {
    Some(error) => error
    None => fail("expected parse error for \{value}")
  }
}

///|
test "valid 18-digit female ID" {
  let card = @idcard.parse_at("11010519491231002X", today)
  assert_eq(card.kind, @idcard.IdCardKind::Resident18)
  assert_eq(card.number, "11010519491231002X")
  assert_eq(card.address_code, "110105")
  assert_eq(card.birth_date, { year: 1949, month: 12, day: 31, })
  assert_eq(card.sequence, 2)
  assert_eq(card.sex, @idcard.Sex::Female)
  assert_eq(card.check_digit, 'X')
  assert_eq(card.region.unwrap().name, "朝阳区")
  assert_eq(card.province.unwrap().name, "北京市")
  assert_eq(card.age_on(today), Some(76))
  assert_true(card.is_adult_on(today))
}

///|
test "valid 18-digit male ID" {
  let card = @idcard.parse_at("440305199508201235", today)
  assert_eq(card.kind, @idcard.IdCardKind::Resident18)
  assert_eq(card.number, "440305199508201235")
  assert_eq(card.birth_date, { year: 1995, month: 8, day: 20, })
  assert_eq(card.sequence, 123)
  assert_eq(card.sex, @idcard.Sex::Male)
  assert_eq(card.check_digit, '5')
  assert_eq(
    card.region.unwrap().full_name(),
    "广东省 / 深圳市 / 南山区",
  )
  assert_eq(card.province.unwrap().code, "440000")
  assert_eq(card.age_on(today), Some(31))
}

///|
test "lowercase x is accepted and normalized" {
  let card = @idcard.parse_at("11010519491231002x", today)
  assert_eq(card.number, "11010519491231002X")
  assert_eq(card.check_digit, 'X')
}

///|
test "validate and validate_at agree with parse" {
  assert_true(@idcard.validate_at("11010519491231002X", today))
  assert_true(@idcard.validate_at("440305199508201235", today))
  assert_false(@idcard.validate_at("110105194912310021", today))
  assert_false(@idcard.validate_at("not-an-id", today))
  // Future birth date: valid only when the reference date is late enough.
  let future = "110105202701010016"
  assert_false(@idcard.validate_at(future, today))
  assert_true(@idcard.validate_at(future, { year: 2027, month: 1, day: 1, }))
  // The `today?` variant runs against the current date.
  assert_true(@idcard.validate("11010519491231002X"))
  assert_true(@idcard.validate("11010519491231002X", today~))
  assert_false(@idcard.validate("110105202701010016", today~))
}

///|
test "15-digit legacy numbers are upgraded" {
  let card = @idcard.parse_at("110105491231002", today)
  assert_eq(card.kind, @idcard.IdCardKind::Resident15)
  assert_eq(card.number, "11010519491231002X")
  assert_eq(card.birth_date, { year: 1949, month: 12, day: 31, })
  assert_eq(card.sequence, 2)
  assert_eq(card.sex, @idcard.Sex::Female)
  assert_eq(card.check_digit, 'X')
  assert_eq(card.region.unwrap().name, "朝阳区")
  let male = @idcard.parse_at("440305950820123", today)
  assert_eq(male.kind, @idcard.IdCardKind::Resident15)
  assert_eq(male.number, "440305199508201235")
  assert_eq(male.sex, @idcard.Sex::Male)
  assert_eq(male.birth_date, { year: 1995, month: 8, day: 20, })
  // A 15-digit number is still rejected if the upgraded date is in the future.
  let err = expect_parse_error("110105991231002", {
    year: 1999,
    month: 12,
    day: 30,
  })
  assert_eq(
    err,
    @idcard.IdCardError::BirthDateInFuture(
      date="1999-12-31",
      today="1999-12-30",
    ),
  )
  assert_true(
    @idcard.validate_at("110105991231002", { year: 2000, month: 1, day: 1, }),
  )
}

///|
test "HK, Macau and Taiwan residence permits" {
  let hk = @idcard.parse_at("810000199001010019", today)
  assert_eq(
    hk.kind,
    @idcard.IdCardKind::ResidencePermit(@idcard.PermitRegion::HongKong),
  )
  assert_eq(hk.province.unwrap().name, "香港特别行政区")
  assert_eq(hk.region.unwrap().code, "810000")
  let macau = @idcard.parse_at("820000198501010020", today)
  assert_eq(
    macau.kind,
    @idcard.IdCardKind::ResidencePermit(@idcard.PermitRegion::Macau),
  )
  assert_eq(macau.province.unwrap().name, "澳门特别行政区")
  assert_eq(macau.birth_date, { year: 1985, month: 1, day: 1, })
  let taiwan = @idcard.parse_at("830000199203150013", today)
  assert_eq(
    taiwan.kind,
    @idcard.IdCardKind::ResidencePermit(@idcard.PermitRegion::Taiwan),
  )
  assert_eq(taiwan.province, None)
  assert_eq(taiwan.region, None)
  assert_eq(taiwan.sex, @idcard.Sex::Male)
}

///|
test "birth-date boundaries" {
  // Leap day 2000-02-29 is valid.
  let leap = @idcard.parse_at("110105200002290013", today)
  assert_eq(leap.birth_date, { year: 2000, month: 2, day: 29, })
  // Adult once the calendar reaches 2018-03-01 (the 2018 birthday is not yet complete on 02-28).
  assert_true(leap.is_adult_on({ year: 2018, month: 3, day: 1, }))
  assert_false(leap.is_adult_on({ year: 2018, month: 2, day: 28, }))
  assert_eq(leap.age_on({ year: 2018, month: 3, day: 1, }), Some(18))
  assert_eq(leap.age_on({ year: 2018, month: 2, day: 28, }), Some(17))
  assert_false(leap.is_adult_on({ year: 2000, month: 2, day: 28, }))
  // 1900-01-01 is the earliest accepted year.
  let oldest = @idcard.parse_at("11010519000101001X", today)
  assert_eq(oldest.birth_date, { year: 1900, month: 1, day: 1, })
  // 2099-12-31 is within range but in the future.
  let err = expect_parse_error("110105209912310010", today)
  assert_eq(
    err,
    @idcard.IdCardError::BirthDateInFuture(
      date="2099-12-31",
      today="2026-12-21",
    ),
  )
}

///|
test "retired county code keeps province but has no region" {
  let card = @idcard.parse_at("110199199001010010", today)
  assert_eq(card.region, None)
  assert_eq(card.province.unwrap().name, "北京市")
  assert_eq(card.address_code, "110199")
  assert_true(@idcard.validate_at("110199199001010010", today))
}

///|
test "length errors" {
  for
    value in [
      "", "123", "1101051949123100", "1101051949123100X", "11010519491231002XX",
    ] {
    let err = expect_parse_error(value, today)
    match err {
      @idcard.IdCardError::InvalidLength(actual~, expected~) => {
        assert_eq(actual, value.length())
        assert_eq(expected, "15 或 18")
      }
      _ => fail("expected InvalidLength for \{value}, got \{err.message()}")
    }
  }
}

///|
test "character errors" {
  let err = expect_parse_error("1101051949123100aX", today)
  assert_eq(err, @idcard.IdCardError::InvalidCharacter(index=17, ch='a'))
  let err2 = expect_parse_error("11010519491231002A", today)
  assert_eq(err2, @idcard.IdCardError::InvalidCharacter(index=18, ch='A'))
  let err3 = expect_parse_error("11010a19491231002X", today)
  assert_eq(err3, @idcard.IdCardError::InvalidCharacter(index=6, ch='a'))
  let err4 = expect_parse_error("110105-9491231002X", today)
  assert_eq(err4, @idcard.IdCardError::InvalidCharacter(index=7, ch='-'))
}

///|
test "region errors" {
  assert_eq(
    expect_parse_error("990101199001010011", today),
    @idcard.IdCardError::InvalidRegionCode(code="990101"),
  )
  // 710000 (台湾省) is not a resident ID address code; Taiwan permits use 830000.
  assert_eq(
    expect_parse_error("710000199001010011", today),
    @idcard.IdCardError::InvalidRegionCode(code="710000"),
  )
  // 81xxxx is only valid as the exact 810000 permit code.
  assert_eq(
    expect_parse_error("810001199001010011", today),
    @idcard.IdCardError::InvalidRegionCode(code="810001"),
  )
  assert_eq(
    expect_parse_error("830001199001010011", today),
    @idcard.IdCardError::InvalidRegionCode(code="830001"),
  )
  // 15-digit numbers cannot use permit address codes.
  assert_eq(
    expect_parse_error("810000900101001", today),
    @idcard.IdCardError::InvalidRegionCode(code="810000"),
  )
  assert_eq(
    expect_parse_error("820000900101001", today),
    @idcard.IdCardError::InvalidRegionCode(code="820000"),
  )
}

///|
test "birth date errors" {
  assert_eq(
    expect_parse_error("110105199002300011", today),
    @idcard.IdCardError::InvalidBirthDate(text="19900230"),
  )
  assert_eq(
    expect_parse_error("110105199902290011", today),
    @idcard.IdCardError::InvalidBirthDate(text="19990229"),
  )
  assert_eq(
    expect_parse_error("110105189912310011", today),
    @idcard.IdCardError::InvalidBirthDate(text="18991231"),
  )
  assert_eq(
    expect_parse_error("110105210001010011", today),
    @idcard.IdCardError::InvalidBirthDate(text="21000101"),
  )
  assert_eq(
    expect_parse_error("110105491332002", today),
    @idcard.IdCardError::InvalidBirthDate(text="19491332"),
  )
}

///|
test "sequence and checksum errors" {
  assert_eq(
    expect_parse_error("110105199001010002", today),
    @idcard.IdCardError::InvalidSequence(sequence=0),
  )
  assert_eq(
    expect_parse_error("110105491231000", today),
    @idcard.IdCardError::InvalidSequence(sequence=0),
  )
  assert_eq(
    expect_parse_error("110105194912310021", today),
    @idcard.IdCardError::ChecksumMismatch(expected='X', actual='1'),
  )
  assert_eq(
    expect_parse_error("440305199508201234", today),
    @idcard.IdCardError::ChecksumMismatch(expected='5', actual='4'),
  )
  // A checksum typo in the first 17 digits is reported against the given check char.
  let err = expect_parse_error("440305199508201265", today)
  assert_eq(
    err,
    @idcard.IdCardError::ChecksumMismatch(expected='X', actual='5'),
  )
}

///|
test "15-digit legacy error cases" {
  assert_eq(
    expect_parse_error("11010549123100", today),
    @idcard.IdCardError::InvalidLength(actual=14, expected="15 或 18"),
  )
  assert_eq(
    expect_parse_error("11010549123100a", today),
    @idcard.IdCardError::InvalidCharacter(index=15, ch='a'),
  )
}
