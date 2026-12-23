///|
let today : @civil.CivilDate = { year: 2026, month: 12, day: 21, }

///|
test "identify every supported kind" {
  assert_eq(
    @cnid.identify_at("11010519491231002X", today),
    @cnid.DocumentKind::IdCard18,
  )
  assert_eq(
    @cnid.identify_at("110105491231002", today),
    @cnid.DocumentKind::IdCard15,
  )
  assert_eq(
    @cnid.identify_at("810000199001010019", today),
    @cnid.DocumentKind::ResidencePermitHk,
  )
  assert_eq(
    @cnid.identify_at("820000198501010020", today),
    @cnid.DocumentKind::ResidencePermitMacau,
  )
  assert_eq(
    @cnid.identify_at("830000199203150013", today),
    @cnid.DocumentKind::ResidencePermitTaiwan,
  )
  assert_eq(
    @cnid.identify_at("91440300708461136T", today),
    @cnid.DocumentKind::Uscc,
  )
  assert_eq(
    @cnid.identify_at("91350100M000100Y43", today),
    @cnid.DocumentKind::Uscc,
  )
}

///|
test "identify returns Unknown for invalid values" {
  assert_eq(@cnid.identify_at("", today), @cnid.DocumentKind::Unknown)
  assert_eq(@cnid.identify_at("12345", today), @cnid.DocumentKind::Unknown)
  // Wrong ID check digit.
  assert_eq(
    @cnid.identify_at("110105194912310021", today),
    @cnid.DocumentKind::Unknown,
  )
  // Wrong USCC check character.
  assert_eq(
    @cnid.identify_at("91440300708461136A", today),
    @cnid.DocumentKind::Unknown,
  )
  // Forbidden USCC letter.
  assert_eq(
    @cnid.identify_at("91440300708461136I", today),
    @cnid.DocumentKind::Unknown,
  )
  // Future-dated ID relative to the reference date.
  assert_eq(
    @cnid.identify_at("110105202701010016", today),
    @cnid.DocumentKind::Unknown,
  )
  assert_eq(
    @cnid.identify_at("110105202701010016", { year: 2027, month: 1, day: 1, }),
    @cnid.DocumentKind::IdCard18,
  )
}

///|
test "identify, is_valid and kind keys" {
  assert_eq(
    @cnid.identify("11010519491231002X", today~),
    @cnid.DocumentKind::IdCard18,
  )
  assert_true(@cnid.is_valid_at("11010519491231002X", today))
  assert_true(@cnid.is_valid_at("91440300708461136T", today))
  assert_false(@cnid.is_valid_at("nope", today))
  // Defaults to the system clock.
  assert_true(@cnid.is_valid("11010519491231002X"))
  assert_eq(@cnid.DocumentKind::IdCard18.key(), "id_card_18")
  assert_eq(@cnid.DocumentKind::IdCard15.key(), "id_card_15")
  assert_eq(@cnid.DocumentKind::ResidencePermitHk.key(), "residence_permit_hk")
  assert_eq(
    @cnid.DocumentKind::ResidencePermitMacau.key(),
    "residence_permit_macau",
  )
  assert_eq(
    @cnid.DocumentKind::ResidencePermitTaiwan.key(),
    "residence_permit_tw",
  )
  assert_eq(@cnid.DocumentKind::Uscc.key(), "uscc")
  assert_eq(@cnid.DocumentKind::Unknown.key(), "unknown")
  assert_true(
    @cnid.DocumentKind::Uscc.label().contains("统一社会信用代码"),
  )
  assert_true(@cnid.DocumentKind::Unknown.label().contains("未知"))
}

///|
test "parse_document dispatches to the right domain" {
  match @cnid.parse_document_at("11010519491231002X", today) {
    @cnid.Document::IdCard(card) => {
      assert_eq(card.number, "11010519491231002X")
      assert_eq(card.region.unwrap().name, "朝阳区")
    }
    _ => fail("expected an IdCard document")
  }
  match @cnid.parse_document_at("110105491231002", today) {
    @cnid.Document::IdCard(card) => {
      assert_eq(card.kind, @idcard.IdCardKind::Resident15)
      assert_eq(card.number, "11010519491231002X")
    }
    _ => fail("expected an IdCard document")
  }
  match @cnid.parse_document_at("810000199001010019", today) {
    @cnid.Document::IdCard(card) =>
      assert_eq(
        card.kind,
        @idcard.IdCardKind::ResidencePermit(@idcard.PermitRegion::HongKong),
      )
    _ => fail("expected an IdCard document")
  }
  match @cnid.parse_document_at("91440300708461136T", today) {
    @cnid.Document::Uscc(code) => {
      assert_eq(code.code, "91440300708461136T")
      assert_eq(code.department, Some("工商"))
      assert_eq(code.category, Some("企业"))
    }
    _ => fail("expected a Uscc document")
  }
  match @cnid.parse_document("91350100m000100y43", today~) {
    @cnid.Document::Uscc(code) => assert_eq(code.code, "91350100M000100Y43")
    _ => fail("expected a Uscc document")
  }
}

///|
fn expect_cnid_error(
  value : String,
  options? : @mask.MaskOptions,
) -> @cnid.CnidError raise {
  let none : @cnid.CnidError? = None
  let outcome : @cnid.CnidError? = try {
    match options {
      Some(opts) => ignore(@cnid.mask(value, today~, options=opts))
      None => ignore(@cnid.parse_document_at(value, today))
    }
    none
  } catch {
    @cnid.CnidError::_ as error => Some(error)
  } noraise {
    _ => none
  }
  match outcome {
    Some(error) => error
    None => fail("expected a CnidError for \{value}")
  }
}

///|
test "parse_document raises Unrecognized with input length" {
  let outcome = expect_cnid_error("12345")
  assert_eq(outcome, @cnid.CnidError::Unrecognized(length=5))
  assert_true(outcome.message().contains("5"))
}

///|
test "mask picks per-kind defaults and honors custom options" {
  assert_eq(@cnid.mask("11010519491231002X", today~), "110***********002X")
  assert_eq(@cnid.mask("110105491231002", today~), "110***********002X")
  assert_eq(@cnid.mask("810000199001010019", today~), "810***********0019")
  assert_eq(@cnid.mask("91440300708461136T"), "9144**********136T")
  let custom = @mask.MaskOptions::new(
    keep_prefix=2,
    keep_suffix=3,
    mask_char='#',
  )
  assert_eq(
    @cnid.mask("11010519491231002X", today~, options=custom),
    "11#############02X",
  )
  assert_eq(
    @cnid.mask("91440300708461136T", options=custom),
    "91#############36T",
  )
}

///|
test "mask reports mask and recognition errors" {
  let too_long = @mask.MaskOptions::new(keep_prefix=10, keep_suffix=9)
  let expected_mask_error = @cnid.CnidError::Mask(
    @mask.MaskError::MaskRangeTooLarge(length=18, keep_prefix=10, keep_suffix=9),
  )
  assert_eq(
    expect_cnid_error("11010519491231002X", options=too_long),
    expected_mask_error,
  )
  assert_eq(
    expect_cnid_error("91440300708461136T", options=too_long),
    expected_mask_error,
  )
  assert_eq(
    expect_cnid_error("not-a-number", options=@mask.MaskOptions::new()),
    @cnid.CnidError::Unrecognized(length=12),
  )
  assert_true(
    @cnid.CnidError::Mask(
      @mask.MaskError::NegativeKeep(keep_prefix=-1, keep_suffix=1),
    )
    .message()
    .contains("-1"),
  )
}
