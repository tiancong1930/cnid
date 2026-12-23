///|
/// Generates a synthetic valid USCC for the given registration region,
/// department and category.
///
/// The 8-character organization-code body is drawn from `rng` using the
/// GB 32100 alphabet; its GB 11714 check character and the USCC check character
/// are then appended, so generated codes are structurally complete. They do not
/// correspond to any real organization.
///
/// ```mbt check
/// test {
///   let code = @uscc.generate("440300", '9', '1', fn() { 0UL })
///   assert_eq(code.code, "91440300000000000E")
///   assert_true(code.org_code_valid)
/// }
/// ```
pub fn generate(
  region_code : StringView,
  department_code : Char,
  category_code : Char,
  rng : () -> UInt64,
) -> Uscc raise UsccError {
  let dept = to_upper(department_code)
  let cat = to_upper(category_code)
  match department_name(dept) {
    None => raise UsccError::InvalidDepartment(code=department_code)
    Some(_) => ()
  }
  match category_name(dept, cat) {
    None => raise UsccError::InvalidCategory(department=dept, category=cat)
    Some(_) => ()
  }
  if region_code.length() != 6 {
    raise UsccError::InvalidRegionCode(code=region_code.to_owned())
  }
  if region_code != "100000" && !@region.exists(region_code) {
    raise UsccError::InvalidRegionCode(code=region_code.to_owned())
  }
  let body = StringBuilder()
  for _ in 0..<8 {
    let index = (rng() % 31UL).to_int()
    match uscc_charset.get_char(index) {
      Some(ch) => body.write_char(ch)
      None => body.write_char('0')
    }
  }
  let body8 = body.to_string()
  let org_check = org_check_digit(body8)
  let prefix17 = dept.to_string() +
    cat.to_string() +
    region_code.to_owned() +
    body8 +
    org_check.to_string()
  parse(complete(prefix17))
}
