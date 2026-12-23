///|
/// Administrative level of a GB/T 2260 region code.
///
/// The level is derived from the code itself: `XX0000` is a province-level
/// division, `XXXX00` is a city/prefecture-level division, everything else is
/// county-level. Municipal districts and province-administered counties are
/// county-level even though they have no city-level row between them and the
/// province.
#derive(Eq, Debug)
pub(all) enum RegionLevel {
  Province
  City
  County
}

///|
/// One entry of the GB/T 2260 administrative division table (as of 2025-12-31).
///
/// `parent_code` is the immediate upper division present in the table:
/// province -> `None`, city -> province code, county -> its city code, or the
/// province code when the county is directly under the province (municipality
/// districts/counties and 省直辖县级行政区划).
#derive(Eq, Debug)
pub(all) struct Region {
  code : String
  name : String
  level : RegionLevel
  province_code : String
  parent_code : String?
}

///|
/// The date the bundled administrative division table refers to.
///
/// ```mbt check
/// test {
///   assert_eq(@region.data_version(), "2025-12-31")
/// }
/// ```
pub fn data_version() -> String {
  "2025-12-31"
}

///|
/// Where the bundled table comes from.
pub fn data_source() -> String {
  "民政部 / 国家地名信息库 2025 年县以上行政区划代码，经 yescallop/areacodes (CC0-1.0) 整理"
}

///|
/// Number of rows in the bundled table (provinces + cities + counties).
///
/// ```mbt check
/// test {
///   assert_eq(@region.count(), 3212)
/// }
/// ```
pub fn count() -> Int32 {
  region_rows.length()
}

///|
fn compare_text(a : StringView, b : StringView) -> Int32 {
  let n = if a.length() < b.length() { a.length() } else { b.length() }
  for i in 0..<n {
    let x = a[i].to_int()
    let y = b[i].to_int()
    if x < y {
      return -1
    }
    if x > y {
      return 1
    }
  }
  let al = a.length()
  let bl = b.length()
  if al < bl {
    -1
  } else if al > bl {
    1
  } else {
    0
  }
}

///|
fn is_six_digits(code : StringView) -> Bool {
  if code.length() != 6 {
    return false
  }
  for i in 0..<6 {
    let unit = code[i].to_int()
    if unit < '0'.to_int() || unit > '9'.to_int() {
      return false
    }
  }
  true
}

///|
/// Derives the administrative level from the shape of a six-digit region code.
///
/// ```mbt check
/// test {
///   assert_eq(
///     @region.RegionLevel::of_code("110000"),
///     Some(@region.RegionLevel::Province),
///   )
///   assert_eq(
///     @region.RegionLevel::of_code("440300"),
///     Some(@region.RegionLevel::City),
///   )
///   assert_eq(
///     @region.RegionLevel::of_code("440305"),
///     Some(@region.RegionLevel::County),
///   )
///   assert_eq(@region.RegionLevel::of_code("11010"), None)
/// }
/// ```
pub fn RegionLevel::of_code(code : StringView) -> RegionLevel? {
  if !is_six_digits(code) {
    return None
  }
  if code[2] == '0' && code[3] == '0' && code[4] == '0' && code[5] == '0' {
    Some(RegionLevel::Province)
  } else if code[4] == '0' && code[5] == '0' {
    Some(RegionLevel::City)
  } else {
    Some(RegionLevel::County)
  }
}

///|
/// Index of the first row whose code is greater than or equal to `target`.
fn lower_bound(target : StringView) -> Int32 {
  let mut lo = 0
  let mut hi = region_rows.length()
  while lo < hi {
    let mid = (lo + hi) / 2
    if compare_text(region_rows[mid].0, target) < 0 {
      lo = mid + 1
    } else {
      hi = mid
    }
  }
  lo
}

///|
fn province_code_of(code : StringView) -> String {
  code[0:2].to_owned() + "0000"
}

///|
fn make_region(code : String, name : String) -> Region? {
  match RegionLevel::of_code(code) {
    None => None
    Some(level) => {
      let province_code = province_code_of(code)
      let parent_code = match level {
        RegionLevel::Province => None
        RegionLevel::City => Some(province_code)
        RegionLevel::County => {
          let city_code = code[0:4].to_owned() + "00"
          if lookup(city_code) is Some(_) {
            Some(city_code)
          } else {
            Some(province_code)
          }
        }
      }
      Some({ code, name, level, province_code, parent_code, })
    }
  }
}

///|
fn region_at(index : Int32) -> Region? {
  if index < 0 || index >= region_rows.length() {
    return None
  }
  let (code, name) = region_rows[index]
  make_region(code, name)
}

///|
/// Looks up a six-digit GB/T 2260 code.
///
/// ```mbt check
/// test {
///   let region = @region.lookup("440305").unwrap()
///   assert_eq(region.name, "南山区")
///   assert_eq(region.level, @region.RegionLevel::County)
///   assert_eq(region.parent_code, Some("440300"))
///   assert_eq(@region.lookup("999999"), None)
/// }
/// ```
pub fn lookup(code : StringView) -> Region? {
  if !is_six_digits(code) {
    return None
  }
  let index = lower_bound(code)
  if index < region_rows.length() &&
    compare_text(region_rows[index].0, code) == 0 {
    region_at(index)
  } else {
    None
  }
}

///|
/// Returns whether `code` is a six-digit code present in the bundled table.
pub fn exists(code : StringView) -> Bool {
  lookup(code) is Some(_)
}

///|
/// Resolves the province-level division that `code` belongs to.
///
/// Only the first two digits are significant, so retired county-level codes
/// still resolve to their province as long as the province prefix is valid.
///
/// ```mbt check
/// test {
///   assert_eq(@region.province_of("440305").unwrap().name, "广东省")
///   // 419001 济源市 is a province-administered county-level city.
///   assert_eq(@region.province_of("419001").unwrap().code, "410000")
///   assert_eq(@region.province_of("990101"), None)
/// }
/// ```
pub fn province_of(code : StringView) -> Region? {
  if !is_six_digits(code) {
    return None
  }
  lookup(province_code_of(code))
}

///|
/// All 34 province-level divisions, ordered by code.
///
/// ```mbt check
/// test {
///   let provinces = @region.provinces()
///   assert_eq(provinces.length(), 34)
///   assert_eq(provinces[0].name, "北京市")
///   assert_eq(provinces[33].name, "澳门特别行政区")
/// }
/// ```
pub fn provinces() -> Array[Region] {
  let result : Array[Region] = []
  for row in region_rows {
    if RegionLevel::of_code(row.0) == Some(RegionLevel::Province) {
      if make_region(row.0, row.1) is Some(region) {
        result.push(region)
      }
    }
  }
  result
}

///|
/// Immediate children of a division in the table.
///
/// * Province: city-level divisions plus county-level divisions directly under
///   the province (municipality districts/counties, 省直辖县级行政区划).
/// * City: its counties.
/// * County: empty.
///
/// ```mbt check
/// test {
///   assert_eq(@region.children("110000").length(), 16) // 北京 16 区
///   assert_eq(@region.children("440300").length(), 9) // 深圳 9 区
///   assert_eq(@region.children("440305").length(), 0)
/// }
/// ```
pub fn children(code : StringView) -> Array[Region] {
  let result : Array[Region] = []
  match lookup(code) {
    None => ()
    Some(region) =>
      match region.level {
        RegionLevel::County => ()
        RegionLevel::Province => {
          let prefix = code[0:2]
          let mut index = lower_bound(province_code_of(code))
          while index < region_rows.length() &&
                compare_text(region_rows[index].0[:2], prefix) == 0 {
            if region_rows[index].0 != region.code {
              if make_region(region_rows[index].0, region_rows[index].1)
                is Some(child) &&
                child.parent_code == Some(region.code) {
                result.push(child)
              }
            }
            index += 1
          }
        }
        RegionLevel::City => {
          let prefix = code[0:4]
          let mut index = lower_bound(code[0:4].to_owned() + "00")
          while index < region_rows.length() &&
                compare_text(region_rows[index].0[:4], prefix) == 0 {
            if region_rows[index].0 != region.code {
              if make_region(region_rows[index].0, region_rows[index].1)
                is Some(child) {
                result.push(child)
              }
            }
            index += 1
          }
        }
      }
  }
  result
}

///|
/// City/prefecture-level children of a province code (empty for municipalities).
pub fn cities(province_code : StringView) -> Array[Region] {
  children(province_code).filter(fn(region) {
    region.level == RegionLevel::City
  })
}

///|
/// County-level children of a city code.
pub fn counties(city_code : StringView) -> Array[Region] {
  children(city_code).filter(fn(region) { region.level == RegionLevel::County })
}

///|
fn starts_with_text(text : StringView, prefix : StringView) -> Bool {
  if prefix.length() > text.length() {
    return false
  }
  compare_text(text[:prefix.length()], prefix) == 0
}

///|
/// Substring search over names, or code-prefix search when `keyword` is digits.
///
/// Results are ordered by code and capped by `limit` (default 50).
///
/// ```mbt check
/// test {
///   let found = @region.search("南山")
///   assert_true(found.any(fn(r) { r.code == "440305" }))
///   let by_code = @region.search("1101")
///   assert_eq(by_code[0].code, "110101")
/// }
/// ```
pub fn search(keyword : StringView, limit~ : Int32 = 50) -> Array[Region] {
  let trimmed = keyword.trim()
  let result : Array[Region] = []
  if trimmed.length() == 0 || limit <= 0 {
    return result
  }
  for row in region_rows {
    if result.length() >= limit {
      break
    }
    if row.1.contains(trimmed) || starts_with_text(row.0, trimmed) {
      if make_region(row.0, row.1) is Some(region) {
        result.push(region)
      }
    }
  }
  result
}

///|
/// Ancestor chain from province to this region (inclusive).
///
/// ```mbt check
/// test {
///   let path = @region.lookup("440305").unwrap().path()
///   assert_eq(path.map(fn(r) { r.name }), ["广东省", "深圳市", "南山区"])
///   let direct = @region.lookup("429004").unwrap().path()
///   assert_eq(direct.map(fn(r) { r.name }), ["湖北省", "仙桃市"])
/// }
/// ```
pub fn Region::path(self : Region) -> Array[Region] {
  match self.level {
    RegionLevel::Province => [self]
    RegionLevel::City => {
      let result : Array[Region] = []
      if lookup(self.province_code) is Some(p) {
        result.push(p)
      }
      result.push(self)
      result
    }
    RegionLevel::County => {
      let result : Array[Region] = []
      if lookup(self.province_code) is Some(p) {
        result.push(p)
      }
      let city_parent : Region? = match self.parent_code {
        Some(parent) =>
          match lookup(parent) {
            Some(region) if region.level == RegionLevel::City => Some(region)
            _ => None
          }
        None => None
      }
      if city_parent is Some(city) {
        result.push(city)
      }
      result.push(self)
      result
    }
  }
}

///|
/// Human-readable path such as `广东省 / 深圳市 / 南山区`.
pub fn Region::full_name(self : Region) -> String {
  let names = self.path().map(fn(region) { region.name })
  names.join(" / ")
}
