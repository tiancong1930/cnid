///|
fn expect_error(
  run : () -> Unit raise @idcard.IdCardError,
) -> @idcard.IdCardError raise {
  let ok : Result[Unit, @idcard.IdCardError] = Ok(())
  let outcome : Result[Unit, @idcard.IdCardError] = try {
    run()
    ok
  } catch {
    @idcard.IdCardError::_ as error => Err(error)
  } noraise {
    _ => ok
  }
  match outcome {
    Err(error) => error
    Ok(_) => fail("expected an IdCardError")
  }
}

///|
test "compute_check_digit reference vectors" {
  assert_eq(@idcard.compute_check_digit("11010519491231002"), 'X')
  assert_eq(@idcard.compute_check_digit("11010519491231001"), '1')
  assert_eq(@idcard.compute_check_digit("44030519950820123"), '5')
  assert_eq(@idcard.compute_check_digit("81000019900101001"), '9')
  assert_eq(@idcard.compute_check_digit("83000019920315001"), '3')
  assert_eq(@idcard.compute_check_digit("11010519491231000"), '3')
}

///|
test "compute_check_digit rejects bad prefixes" {
  let short = expect_error(() => {
    ignore(@idcard.compute_check_digit("1101051949123100"))
  })
  assert_eq(short, @idcard.IdCardError::InvalidLength(actual=16, expected="17"))
  let bad = expect_error(() => {
    ignore(@idcard.compute_check_digit("1101051949123100X"))
  })
  assert_eq(bad, @idcard.IdCardError::InvalidCharacter(index=17, ch='X'))
}

///|
test "upgrade_15" {
  assert_eq(@idcard.upgrade_15("110105491231002"), "11010519491231002X")
  assert_eq(@idcard.upgrade_15("440305950820123"), "440305199508201235")
  assert_eq(@idcard.upgrade_15("110105900101001"), "110105199001010010")
  assert_eq(@idcard.upgrade_15("110105900101002"), "110105199001010029")
}

///|
test "upgrade_15 rejects invalid legacy numbers" {
  assert_eq(
    expect_error(() => ignore(@idcard.upgrade_15("11010549123100"))),
    @idcard.IdCardError::InvalidLength(actual=14, expected="15"),
  )
  assert_eq(
    expect_error(() => ignore(@idcard.upgrade_15("11010549123100a"))),
    @idcard.IdCardError::InvalidCharacter(index=15, ch='a'),
  )
  assert_eq(
    expect_error(() => ignore(@idcard.upgrade_15("810000900101001"))),
    @idcard.IdCardError::InvalidRegionCode(code="810000"),
  )
  assert_eq(
    expect_error(() => ignore(@idcard.upgrade_15("990101900101001"))),
    @idcard.IdCardError::InvalidRegionCode(code="990101"),
  )
  assert_eq(
    expect_error(() => ignore(@idcard.upgrade_15("110105491332002"))),
    @idcard.IdCardError::InvalidBirthDate(text="19491332"),
  )
  assert_eq(
    expect_error(() => ignore(@idcard.upgrade_15("110105490230002"))),
    @idcard.IdCardError::InvalidBirthDate(text="19490230"),
  )
  assert_eq(
    expect_error(() => ignore(@idcard.upgrade_15("110105491231000"))),
    @idcard.IdCardError::InvalidSequence(sequence=0),
  )
}

///|
test "from_parts builds valid cards" {
  let birth : @civil.CivilDate = { year: 1995, month: 8, day: 20, }
  let male = @idcard.from_parts_at("440305", birth, 123, today)
  assert_eq(male.number, "440305199508201235")
  assert_eq(male.sex, @idcard.Sex::Male)
  assert_eq(male.kind, @idcard.IdCardKind::Resident18)
  assert_eq(male.region.unwrap().name, "南山区")
  let female = @idcard.from_parts_at("110105", birth, 124, today)
  assert_eq(female.number, "110105199508201246")
  assert_eq(female.sex, @idcard.Sex::Female)
  assert_eq(female.sequence, 124)
  assert_eq(female.mask(), "110***********1246")
  // Province-level and city-level codes are accepted as long as they exist.
  assert_eq(
    @idcard.from_parts_at("110000", birth, 1, today).number,
    "110000199508200019",
  )
  assert_eq(
    @idcard.from_parts_at("440300", birth, 2, today).number,
    "44030019950820002X",
  )
  // `from_parts` defaults today to the system clock; this birth date is in the past.
  assert_eq(
    @idcard.from_parts("440305", birth, 123).number,
    "440305199508201235",
  )
}

///|
test "from_parts rejects invalid inputs" {
  let birth : @civil.CivilDate = { year: 1995, month: 8, day: 20, }
  assert_eq(
    expect_error(() => ignore(@idcard.from_parts_at("999999", birth, 1, today))),
    @idcard.IdCardError::InvalidRegionCode(code="999999"),
  )
  assert_eq(
    expect_error(() => ignore(@idcard.from_parts_at("810000", birth, 1, today))),
    @idcard.IdCardError::InvalidRegionCode(code="810000"),
  )
  assert_eq(
    expect_error(() => ignore(@idcard.from_parts_at("710000", birth, 1, today))),
    @idcard.IdCardError::InvalidRegionCode(code="710000"),
  )
  assert_eq(
    expect_error(() => {
      ignore(
        @idcard.from_parts_at(
          "440305",
          { year: 1899, month: 12, day: 31, },
          1,
          today,
        ),
      )
    }),
    @idcard.IdCardError::InvalidBirthDate(text="1899-12-31"),
  )
  assert_eq(
    expect_error(() => {
      ignore(
        @idcard.from_parts_at(
          "440305",
          @civil.CivilDate::{ year: 2023, month: 2, day: 29, },
          1,
          today,
        ),
      )
    }),
    @idcard.IdCardError::InvalidBirthDate(text="2023-02-29"),
  )
  assert_eq(
    expect_error(() => {
      ignore(
        @idcard.from_parts_at(
          "440305",
          @civil.CivilDate::{ year: 2027, month: 1, day: 1, },
          1,
          today,
        ),
      )
    }),
    @idcard.IdCardError::BirthDateInFuture(
      date="2027-01-01",
      today="2026-12-21",
    ),
  )
  assert_eq(
    expect_error(() => ignore(@idcard.from_parts_at("440305", birth, 0, today))),
    @idcard.IdCardError::InvalidSequence(sequence=0),
  )
  assert_eq(
    expect_error(() => {
      ignore(@idcard.from_parts_at("440305", birth, 1000, today))
    }),
    @idcard.IdCardError::InvalidSequence(sequence=1000),
  )
}

///|
test "generate is deterministic given rng and respects parity" {
  let birth : @civil.CivilDate = { year: 1995, month: 8, day: 20, }
  let male = @idcard.generate(
    "440305",
    birth,
    @idcard.Sex::Male,
    fn() { 0UL },
    today~,
  )
  assert_eq(male.number, "440305199508200013")
  assert_eq(male.sequence, 1)
  assert_eq(male.sex, @idcard.Sex::Male)
  let female = @idcard.generate(
    "440305",
    birth,
    @idcard.Sex::Female,
    fn() { 7UL },
    today~,
  )
  assert_eq(female.number, "440305199508200160")
  assert_eq(female.sequence, 16)
  assert_eq(female.sex, @idcard.Sex::Female)
  // Many draws: always valid, always the requested sex, sequence in range.
  let seeds : Array[UInt64] = [
    0UL, 1UL, 2UL, 7UL, 42UL, 498UL, 499UL, 500UL, 998UL, 999UL, 123456789UL, 18446744073709551615UL,
  ]
  for seed in seeds {
    let m = @idcard.generate(
      "110105",
      birth,
      @idcard.Sex::Male,
      fn() { seed },
      today~,
    )
    assert_true(m.sequence >= 1 && m.sequence <= 999 && m.sequence % 2 == 1)
    assert_true(@idcard.validate_at(m.number, today))
    let f = @idcard.generate(
      "110105",
      birth,
      @idcard.Sex::Female,
      fn() { seed },
      today~,
    )
    assert_true(f.sequence >= 2 && f.sequence <= 998 && f.sequence % 2 == 0)
    assert_true(@idcard.validate_at(f.number, today))
  }
}

///|
test "generate validates its inputs" {
  let birth : @civil.CivilDate = { year: 1995, month: 8, day: 20, }
  assert_eq(
    expect_error(() => {
      ignore(
        @idcard.generate(
          "810000",
          birth,
          @idcard.Sex::Male,
          fn() { 0UL },
          today~,
        ),
      )
    }),
    @idcard.IdCardError::InvalidRegionCode(code="810000"),
  )
}

///|
test "masking a validated card" {
  let card = @idcard.parse_at("11010519491231002X", today)
  assert_eq(card.mask(), "110***********002X")
  assert_eq(
    card.mask(options=@mask.MaskOptions::new(keep_prefix=6, keep_suffix=4)),
    "110105********002X",
  )
  assert_eq(
    card.mask(
      options=@mask.MaskOptions::new(
        keep_prefix=0,
        keep_suffix=0,
        mask_char='#',
      ),
    ),
    "##################",
  )
  let upgraded = @idcard.parse_at("110105491231002", today)
  assert_eq(upgraded.mask(), "110***********002X")
  let none : @mask.MaskError? = None
  let too_long : @mask.MaskError? = try {
    ignore(
      card.mask(options=@mask.MaskOptions::new(keep_prefix=10, keep_suffix=9)),
    )
    none
  } catch {
    @mask.MaskError::_ as error => Some(error)
  } noraise {
    _ => none
  }
  assert_eq(
    too_long,
    Some(
      @mask.MaskError::MaskRangeTooLarge(
        length=18,
        keep_prefix=10,
        keep_suffix=9,
      ),
    ),
  )
}

///|
test "labels, keys and error messages" {
  assert_eq(@idcard.Sex::Male.label(), "男")
  assert_eq(@idcard.Sex::Female.key(), "female")
  assert_eq(@idcard.Sex::parse("male"), Some(@idcard.Sex::Male))
  assert_eq(@idcard.Sex::parse("f"), Some(@idcard.Sex::Female))
  assert_eq(@idcard.Sex::parse("女"), Some(@idcard.Sex::Female))
  assert_eq(@idcard.Sex::parse("MALE"), Some(@idcard.Sex::Male))
  assert_eq(@idcard.Sex::parse("x"), None)
  assert_eq(@idcard.PermitRegion::Macau.label(), "澳门")
  assert_eq(@idcard.IdCardKind::Resident18.key(), "resident_18")
  assert_eq(@idcard.IdCardKind::Resident15.key(), "resident_15")
  assert_eq(
    @idcard.IdCardKind::ResidencePermit(@idcard.PermitRegion::Taiwan).key(),
    "residence_permit_tw",
  )
  assert_true(
    @idcard.IdCardKind::Resident18.label().contains("居民身份证"),
  )
  let checksum_error = @idcard.IdCardError::ChecksumMismatch(
    expected='X',
    actual='1',
  )
  assert_true(checksum_error.message().contains("X"))
  let seq_error = @idcard.IdCardError::SequenceSexMismatch(
    sequence=2,
    sex=@idcard.Sex::Male,
  )
  assert_true(seq_error.message().contains("男"))
  let len_error = @idcard.IdCardError::InvalidLength(
    actual=7,
    expected="15 或 18",
  )
  assert_true(len_error.message().contains("7"))
  assert_true(
    @idcard.IdCardError::InvalidCharacter(index=3, ch='a')
    .message()
    .contains("第 3 位"),
  )
  assert_true(
    @idcard.IdCardError::InvalidRegionCode(code="990101")
    .message()
    .contains("990101"),
  )
  assert_true(
    @idcard.IdCardError::InvalidBirthDate(text="19990230")
    .message()
    .contains("19990230"),
  )
  assert_true(
    @idcard.IdCardError::BirthDateInFuture(
      date="2099-12-31",
      today="2026-12-21",
    )
    .message()
    .contains("2099-12-31"),
  )
  assert_true(
    @idcard.IdCardError::InvalidSequence(sequence=0).message().contains("000"),
  )
}
