///|
fn json_opt_string(value : String?) -> String {
  match value {
    Some(text) => @batch.json_string(text)
    None => "null"
  }
}

///|
fn json_opt_bool(value : Bool?) -> String {
  match value {
    Some(flag) => if flag { "true" } else { "false" }
    None => "null"
  }
}

///|
fn json_opt_int(value : Int32?) -> String {
  match value {
    Some(number) => number.to_string()
    None => "null"
  }
}

///|
fn level_key(level : @region.RegionLevel) -> String {
  match level {
    @region.RegionLevel::Province => "province"
    @region.RegionLevel::City => "city"
    @region.RegionLevel::County => "county"
  }
}

///|
fn level_label(level : @region.RegionLevel) -> String {
  match level {
    @region.RegionLevel::Province => "省级"
    @region.RegionLevel::City => "地级"
    @region.RegionLevel::County => "县级"
  }
}

///|
fn id_masked(card : @idcard.IdCard) -> String {
  try card.mask() catch {
    _ => ""
  } noraise {
    masked => masked
  }
}

///|
fn uscc_masked(code : @uscc.Uscc) -> String {
  try code.mask() catch {
    _ => ""
  } noraise {
    masked => masked
  }
}

///|
fn idcard_province_name(card : @idcard.IdCard) -> String? {
  match card.province {
    Some(province) => Some(province.name)
    None =>
      match card.kind {
        @idcard.IdCardKind::ResidencePermit(@idcard.PermitRegion::Taiwan) =>
          Some("台湾地区")
        _ => None
      }
  }
}

///|
fn idcard_region_name(card : @idcard.IdCard) -> String? {
  match card.region {
    Some(region) => Some(region.full_name())
    None => None
  }
}

///|
fn idcard_place_text(card : @idcard.IdCard) -> String {
  match card.region {
    Some(region) => region.full_name()
    None =>
      match idcard_province_name(card) {
        Some(province) =>
          "\{province}（未收录地址码 \{card.address_code}）"
        None => "未知"
      }
  }
}

///|
fn idcard_json(card : @idcard.IdCard, today : @civil.CivilDate) -> String {
  let province = idcard_province_name(card)
  let province_code = match card.province {
    Some(province) => Some(province.code)
    None => None
  }
  let region_name = idcard_region_name(card)
  let region_code = match card.region {
    Some(region) => Some(region.code)
    None => None
  }
  let age = card.age_on(today)
  let number = @batch.json_string(card.number)
  let kind_label = @batch.json_string(card.kind.label())
  let birth = @batch.json_string(card.birth_date.to_string())
  let masked = @batch.json_string(id_masked(card))
  let result : String =
    $|{
    $|  "kind": "\{card.kind.key()}",
    $|  "kind_label": \{kind_label},
    $|  "number": \{number},
    $|  "address_code": "\{card.address_code}",
    $|  "province": \{json_opt_string(province)},
    $|  "province_code": \{json_opt_string(province_code)},
    $|  "region": \{json_opt_string(region_name)},
    $|  "region_code": \{json_opt_string(region_code)},
    $|  "birth_date": \{birth},
    $|  "age": \{json_opt_int(age)},
    $|  "sex": "\{card.sex.key()}",
    $|  "sex_label": "\{card.sex.label()}",
    $|  "sequence": \{card.sequence},
    $|  "check_digit": "\{card.check_digit}",
    $|  "masked": \{masked}
    $|}
  result
}

///|
fn uscc_json(code : @uscc.Uscc) -> String {
  let province = match code.province {
    Some(province) => Some(province.name)
    None => None
  }
  let region = @batch.json_string(code.region_label())
  let masked = @batch.json_string(uscc_masked(code))
  let result : String =
    $|{
    $|  "code": "\{code.code}",
    $|  "department_code": "\{code.department_code}",
    $|  "department": \{json_opt_string(code.department)},
    $|  "category_code": "\{code.category_code}",
    $|  "category": \{json_opt_string(code.category)},
    $|  "region_code": "\{code.region_code}",
    $|  "region": \{region},
    $|  "province": \{json_opt_string(province)},
    $|  "org_code": "\{code.org_code}",
    $|  "org_code_valid": \{json_opt_bool(Some(code.org_code_valid))},
    $|  "check_digit": "\{code.check_digit}",
    $|  "masked": \{masked}
    $|}
  result
}

///|
fn region_json(region : @region.Region) -> String {
  let full_name = @batch.json_string(region.full_name())
  let name = @batch.json_string(region.name)
  let result : String =
    $|{
    $|  "code": "\{region.code}",
    $|  "name": \{name},
    $|  "level": "\{level_key(region.level)}",
    $|  "level_label": "\{level_label(region.level)}",
    $|  "province_code": "\{region.province_code}",
    $|  "parent_code": \{json_opt_string(region.parent_code)},
    $|  "full_name": \{full_name}
    $|}
  result
}

///|
fn identify_json(kind : @cnid.DocumentKind) -> String {
  let valid = kind != @cnid.DocumentKind::Unknown
  let label = @batch.json_string(kind.label())
  let result : String =
    $|{
    $|  "kind": "\{kind.key()}",
    $|  "label": \{label},
    $|  "valid": \{json_opt_bool(Some(valid))}
    $|}
  result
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
fn print_idcard(card : @idcard.IdCard, today : @civil.CivilDate) -> Unit {
  let age_text = match card.age_on(today) {
    Some(age) => "（\{age} 周岁）"
    None => ""
  }
  println("类型: \{card.kind.label()}")
  println("号码: \{card.number}")
  println("脱敏: \{id_masked(card)}")
  println("地址码: \{card.address_code}（\{idcard_place_text(card)}）")
  println("出生日期: \{card.birth_date.to_string()}\{age_text}")
  println("性别: \{card.sex.label()}")
  println("顺序码: \{pad3(card.sequence)}")
  println("校验码: \{card.check_digit}")
}

///|
fn print_uscc(code : @uscc.Uscc) -> Unit {
  let department = match code.department {
    Some(name) => "\{code.department_code} - \{name}"
    None => "\{code.department_code} - （未收录）"
  }
  let category = match code.category {
    Some(name) => "\{code.category_code} - \{name}"
    None => "\{code.category_code} - （未收录）"
  }
  let org_state = if code.org_code_valid { "有效" } else { "无效" }
  println("代码: \{code.code}")
  println("脱敏: \{uscc_masked(code)}")
  println("登记管理部门: \{department}")
  println("机构类别: \{category}")
  println(
    "登记管理机关行政区划: \{code.region_code}（\{code.region_label()}）",
  )
  println(
    "主体标识码（组织机构代码）: \{code.org_code}（校验位\{org_state}）",
  )
  println("校验码: \{code.check_digit}")
}

///|
fn print_region(region : @region.Region) -> Unit {
  let parent = match region.parent_code {
    Some(code) => code
    None => "无"
  }
  println("代码: \{region.code}")
  println("名称: \{region.name}")
  println("层级: \{level_label(region.level)}")
  println("全称: \{region.full_name()}")
  println("所属省级: \{region.province_code}")
  println("上级代码: \{parent}")
}
