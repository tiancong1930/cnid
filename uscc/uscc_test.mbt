///|
fn expect_error(
  run : () -> Unit raise @uscc.UsccError,
) -> @uscc.UsccError raise {
  let ok : Result[Unit, @uscc.UsccError] = Ok(())
  let outcome : Result[Unit, @uscc.UsccError] = try {
    run()
    ok
  } catch {
    @uscc.UsccError::_ as error => Err(error)
  } noraise {
    _ => ok
  }
  match outcome {
    Err(error) => error
    Ok(_) => fail("expected a UsccError")
  }
}

///|
test "parse a company code" {
  let code = @uscc.parse("91440300708461136T")
  assert_eq(code.code, "91440300708461136T")
  assert_eq(code.department_code, '9')
  assert_eq(code.department, Some("工商"))
  assert_eq(code.category_code, '1')
  assert_eq(code.category, Some("企业"))
  assert_eq(code.region_code, "440300")
  assert_eq(code.region.unwrap().name, "深圳市")
  assert_eq(code.province.unwrap().name, "广东省")
  assert_eq(code.region_label(), "广东省 / 深圳市")
  assert_eq(code.org_code, "708461136")
  assert_true(code.org_code_valid)
  assert_eq(code.check_digit, 'T')
  assert_eq(code.mask(), "9144**********136T")
}

///|
test "parse other valid codes" {
  let fujian = @uscc.parse("91350100M000100Y43")
  assert_eq(fujian.region.unwrap().name, "福州市")
  assert_eq(fujian.org_code, "M000100Y4")
  assert_true(fujian.org_code_valid)
  assert_eq(fujian.check_digit, '3')
  let hangzhou = @uscc.parse("91330100716105852F")
  assert_eq(hangzhou.region.unwrap().name, "杭州市")
  assert_eq(hangzhou.org_code, "716105852")
  assert_true(hangzhou.org_code_valid)
  let coop = @uscc.parse("93350100M000100Y4W")
  assert_eq(coop.category, Some("农民专业合作社"))
  assert_eq(coop.region.unwrap().name, "福州市")
  let social = @uscc.parse("51100000500000007W")
  assert_eq(social.department, Some("民政"))
  assert_eq(social.category, Some("社会团体"))
  assert_eq(social.region_code, "100000")
  assert_eq(social.region, None)
  assert_eq(social.province, None)
  assert_eq(social.region_label(), "国家级")
  assert_eq(social.org_code, "500000007")
  assert_true(social.org_code_valid)
  let institution = @uscc.parse("1210000040000000XN")
  assert_eq(institution.department, Some("机构编制"))
  assert_eq(institution.category, Some("事业单位"))
  assert_eq(institution.org_code, "40000000X")
  assert_true(institution.org_code_valid)
  let organ = @uscc.parse("1110000040000000XR")
  assert_eq(organ.department, Some("机构编制"))
  assert_eq(organ.category, Some("机关"))
  assert_eq(organ.region_code, "100000")
  assert_eq(organ.region_label(), "国家级")
  assert_true(organ.org_code_valid)
  let private_non_enterprise = @uscc.parse("52310000000000000W")
  assert_eq(private_non_enterprise.department, Some("民政"))
  assert_eq(private_non_enterprise.category, Some("民办非企业单位"))
  assert_eq(private_non_enterprise.region.unwrap().name, "上海市")
}

///|
test "lowercase letters are normalized" {
  let code = @uscc.parse("91440300708461136t")
  assert_eq(code.code, "91440300708461136T")
  let mixed = @uscc.parse("91350100m000100y43")
  assert_eq(mixed.code, "91350100M000100Y43")
  assert_eq(mixed.department, Some("工商"))
  assert_true(mixed.org_code_valid)
}

///|
test "org check digit is reported but does not fail parsing" {
  // Valid USCC check character, but the organization code itself fails GB 11714.
  let code = @uscc.parse("913501007084611371")
  assert_eq(code.code, "913501007084611371")
  assert_eq(code.org_code, "708461137")
  assert_false(code.org_code_valid)
  assert_true(@uscc.validate("913501007084611371"))
  assert_eq(@uscc.org_check_digit("70846113"), '6')
  assert_eq(@uscc.org_check_digit("M000100Y"), '4')
  assert_eq(@uscc.org_check_digit("40000000"), 'X')
  assert_true(@uscc.org_code_valid("40000000X"))
  assert_true(@uscc.org_code_valid("500000007"))
  // 11 - (sum % 11) == 11 becomes '0'
  assert_eq(@uscc.org_check_digit("00000000"), '0')
}

///|
test "retired region code and unknown department do not fail parsing" {
  // 500105 江北区 was retired in 2025 but still belongs to 重庆市 (500000).
  let retired = @uscc.parse("91500105M000100Y44")
  assert_eq(retired.region, None)
  assert_eq(retired.province.unwrap().name, "重庆市")
  assert_eq(retired.region_label(), "重庆市 / 500105")
  // Department 'B' is not in GB 32100; names stay None while the code is still valid.
  let unknown = @uscc.parse("B1350100M000100Y41")
  assert_eq(unknown.code, "B1350100M000100Y41")
  assert_eq(unknown.department_code, 'B')
  assert_eq(unknown.department, None)
  assert_eq(unknown.category, None)
  assert_eq(unknown.region.unwrap().name, "福州市")
  assert_true(unknown.org_code_valid)
}

///|
test "validate" {
  assert_true(@uscc.validate("91440300708461136T"))
  assert_true(@uscc.validate("91350100M000100Y43"))
  assert_false(@uscc.validate("91440300708461136A"))
  assert_false(@uscc.validate("91350100M000100Y4"))
  assert_false(@uscc.validate(""))
  assert_false(@uscc.validate("91350100M000100Y4I"))
}

///|
test "length and character errors" {
  assert_eq(
    expect_error(() => ignore(@uscc.parse("91350100M000100Y4"))),
    @uscc.UsccError::InvalidLength(actual=17, expected="18"),
  )
  assert_eq(
    expect_error(() => ignore(@uscc.parse("91350100M000100Y43X"))),
    @uscc.UsccError::InvalidLength(actual=19, expected="18"),
  )
  assert_eq(
    expect_error(() => ignore(@uscc.parse("91350100M000100Y4I"))),
    @uscc.UsccError::InvalidCharacter(index=18, ch='I'),
  )
  assert_eq(
    expect_error(() => ignore(@uscc.parse("91350100M000100Y4o"))),
    @uscc.UsccError::InvalidCharacter(index=18, ch='o'),
  )
  assert_eq(
    expect_error(() => ignore(@uscc.parse("91350100M000100-43"))),
    @uscc.UsccError::InvalidCharacter(index=16, ch='-'),
  )
  assert_eq(
    expect_error(() => ignore(@uscc.parse("91350100M000100Y4中"))),
    @uscc.UsccError::InvalidCharacter(index=18, ch='中'),
  )
}

///|
test "region and checksum errors" {
  assert_eq(
    expect_error(() => ignore(@uscc.parse("91990100M000100Y4U"))),
    @uscc.UsccError::InvalidRegionCode(code="990100"),
  )
  assert_eq(
    expect_error(() => ignore(@uscc.parse("91000000M000100Y45"))),
    @uscc.UsccError::InvalidRegionCode(code="000000"),
  )
  assert_eq(
    expect_error(() => ignore(@uscc.parse("91000000M000100Y4Q"))),
    @uscc.UsccError::InvalidRegionCode(code="000000"),
  )
  assert_eq(
    expect_error(() => ignore(@uscc.parse("91350100M000100Y44"))),
    @uscc.UsccError::ChecksumMismatch(expected='3', actual='4'),
  )
  assert_eq(
    expect_error(() => ignore(@uscc.parse("91440300708461136A"))),
    @uscc.UsccError::ChecksumMismatch(expected='T', actual='A'),
  )
}

///|
test "check_digit and complete" {
  assert_eq(@uscc.check_digit("91440300708461136"), 'T')
  assert_eq(@uscc.check_digit("91330100716105852"), 'F')
  assert_eq(@uscc.check_digit("91350100m000100y4"), '3')
  assert_eq(@uscc.check_digit("51100000500000007"), 'W')
  assert_eq(@uscc.complete("91350100m000100y4"), "91350100M000100Y43")
  assert_eq(@uscc.complete("51100000500000007"), "51100000500000007W")
  assert_eq(
    expect_error(() => ignore(@uscc.check_digit("91350100M000100Y"))),
    @uscc.UsccError::InvalidLength(actual=16, expected="17"),
  )
  assert_eq(
    expect_error(() => ignore(@uscc.check_digit("91350100M000100YI"))),
    @uscc.UsccError::InvalidCharacter(index=17, ch='I'),
  )
  assert_eq(
    expect_error(() => ignore(@uscc.complete("91350100M000100Y"))),
    @uscc.UsccError::InvalidLength(actual=16, expected="17"),
  )
}

///|
test "alphabet, char_value and decode tables" {
  assert_eq(@uscc.alphabet().length(), 31)
  assert_eq(@uscc.char_value('0'), Some(0))
  assert_eq(@uscc.char_value('9'), Some(9))
  assert_eq(@uscc.char_value('A'), Some(10))
  assert_eq(@uscc.char_value('H'), Some(17))
  assert_eq(@uscc.char_value('J'), Some(18))
  assert_eq(@uscc.char_value('K'), Some(19))
  assert_eq(@uscc.char_value('Y'), Some(30))
  assert_eq(@uscc.char_value('a'), Some(10))
  assert_eq(@uscc.char_value('I'), None)
  assert_eq(@uscc.char_value('O'), None)
  assert_eq(@uscc.char_value('Z'), None)
  assert_eq(@uscc.char_value('S'), None)
  assert_eq(@uscc.char_value('V'), None)
  assert_eq(@uscc.char_value('中'), None)
  assert_eq(@uscc.department_name('1'), Some("机构编制"))
  assert_eq(@uscc.department_name('2'), Some("外交"))
  assert_eq(@uscc.department_name('3'), Some("司法行政"))
  assert_eq(@uscc.department_name('4'), Some("文化"))
  assert_eq(@uscc.department_name('5'), Some("民政"))
  assert_eq(@uscc.department_name('6'), Some("旅游"))
  assert_eq(@uscc.department_name('7'), Some("宗教"))
  assert_eq(@uscc.department_name('8'), Some("工会"))
  assert_eq(@uscc.department_name('9'), Some("工商"))
  assert_eq(
    @uscc.department_name('A'),
    Some("中央军委改革和编制办公室"),
  )
  assert_eq(@uscc.department_name('N'), Some("农业"))
  assert_eq(@uscc.department_name('Y'), Some("其他"))
  assert_eq(@uscc.department_name('b'), None)
  assert_eq(@uscc.category_name('9', '1'), Some("企业"))
  assert_eq(@uscc.category_name('9', '2'), Some("个体工商户"))
  assert_eq(@uscc.category_name('9', '3'), Some("农民专业合作社"))
  assert_eq(@uscc.category_name('9', '4'), None)
  assert_eq(
    @uscc.category_name('1', '3'),
    Some("中央编办直接管理机构编制的群众团体"),
  )
  assert_eq(@uscc.category_name('3', '5'), Some("仲裁委员会"))
  assert_eq(@uscc.category_name('5', '3'), Some("基金会"))
  assert_eq(
    @uscc.category_name('6', '2'),
    Some("港澳台地区旅游部门常驻内地（大陆）代表机构"),
  )
  assert_eq(@uscc.category_name('7', '2'), Some("宗教院校"))
  assert_eq(@uscc.category_name('8', '1'), Some("基层工会"))
  assert_eq(@uscc.category_name('A', '1'), Some("军队事业单位"))
  assert_eq(@uscc.category_name('N', '2'), Some("村级集体经济组织"))
  assert_eq(@uscc.category_name('Y', '1'), Some("其他"))
  assert_eq(@uscc.category_name('Y', '2'), None)
  assert_eq(@uscc.category_name('2', '2'), None)
  assert_eq(@uscc.category_name('4', '2'), None)
}

///|
test "generate synthetic codes" {
  let zero = @uscc.generate("440300", '9', '1', fn() { 0UL })
  assert_eq(zero.code, "91440300000000000E")
  assert_eq(zero.department, Some("工商"))
  assert_eq(zero.category, Some("企业"))
  assert_eq(zero.region.unwrap().name, "深圳市")
  assert_eq(zero.org_code, "000000000")
  assert_true(zero.org_code_valid)
  assert_true(@uscc.validate(zero.code))
  let max_char = @uscc.generate("100000", '5', '1', fn() { 30UL })
  assert_eq(max_char.code, "51100000YYYYYYYY78")
  assert_eq(max_char.org_code, "YYYYYYYY7")
  assert_eq(max_char.region_label(), "国家级")
  assert_true(max_char.org_code_valid)
  assert_true(@uscc.validate(max_char.code))
  // Lowercase department/category inputs are normalized.
  let lower = @uscc.generate("110105", 'n', '2', fn() { 5UL })
  assert_eq(lower.code, "N2110105555555552W")
  assert_eq(lower.org_code, "555555552")
  assert_eq(lower.department, Some("农业"))
  assert_eq(lower.category, Some("村级集体经济组织"))
  assert_true(lower.org_code_valid)
  assert_true(@uscc.validate(lower.code))
}

///|
test "generate rejects invalid inputs" {
  assert_eq(
    expect_error(() => ignore(@uscc.generate("440300", 'B', '1', fn() { 0UL }))),
    @uscc.UsccError::InvalidDepartment(code='B'),
  )
  assert_eq(
    expect_error(() => ignore(@uscc.generate("440300", '9', '4', fn() { 0UL }))),
    @uscc.UsccError::InvalidCategory(department='9', category='4'),
  )
  assert_eq(
    expect_error(() => ignore(@uscc.generate("999999", '9', '1', fn() { 0UL }))),
    @uscc.UsccError::InvalidRegionCode(code="999999"),
  )
  assert_eq(
    expect_error(() => ignore(@uscc.generate("44030", '9', '1', fn() { 0UL }))),
    @uscc.UsccError::InvalidRegionCode(code="44030"),
  )
}

///|
test "masking" {
  let code = @uscc.parse("91440300708461136T")
  assert_eq(code.mask(), "9144**********136T")
  assert_eq(
    code.mask(options=@mask.MaskOptions::new(keep_prefix=2, keep_suffix=6)),
    "91**********61136T",
  )
  assert_eq(
    code.mask(
      options=@mask.MaskOptions::new(
        keep_prefix=0,
        keep_suffix=0,
        mask_char='#',
      ),
    ),
    "##################",
  )
}

///|
test "error messages" {
  assert_true(
    @uscc.UsccError::InvalidLength(actual=17, expected="18")
    .message()
    .contains("17"),
  )
  assert_true(
    @uscc.UsccError::InvalidCharacter(index=3, ch='I')
    .message()
    .contains("第 3 位"),
  )
  assert_true(
    @uscc.UsccError::InvalidRegionCode(code="990100")
    .message()
    .contains("990100"),
  )
  assert_true(
    @uscc.UsccError::InvalidDepartment(code='B').message().contains("B"),
  )
  assert_true(
    @uscc.UsccError::InvalidCategory(department='9', category='4')
    .message()
    .contains("94"),
  )
  assert_true(
    @uscc.UsccError::ChecksumMismatch(expected='T', actual='A')
    .message()
    .contains("T"),
  )
}
