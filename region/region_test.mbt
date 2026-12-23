///|
test "metadata" {
  assert_eq(@region.data_version(), "2025-12-31")
  assert_eq(@region.count(), 3212)
  assert_true(@region.data_source().contains("2025"))
}

///|
test "province-level divisions" {
  let provinces = @region.provinces()
  assert_eq(provinces.length(), 34)
  assert_eq(provinces[0].code, "110000")
  assert_eq(provinces[0].name, "北京市")
  assert_eq(provinces[0].level, @region.RegionLevel::Province)
  assert_eq(provinces[0].parent_code, None)
  assert_eq(provinces[33].name, "澳门特别行政区")
  assert_true(
    provinces.any(fn(r) { r.code == "710000" && r.name == "台湾省" }),
  )
  assert_true(
    provinces.any(fn(r) {
      r.code == "810000" && r.name == "香港特别行政区"
    }),
  )
}

///|
test "lookup normal city and county" {
  let shenzhen = @region.lookup("440300").unwrap()
  assert_eq(shenzhen.name, "深圳市")
  assert_eq(shenzhen.level, @region.RegionLevel::City)
  assert_eq(shenzhen.province_code, "440000")
  assert_eq(shenzhen.parent_code, Some("440000"))
  let nanshan = @region.lookup("440305").unwrap()
  assert_eq(nanshan.name, "南山区")
  assert_eq(nanshan.level, @region.RegionLevel::County)
  assert_eq(nanshan.province_code, "440000")
  assert_eq(nanshan.parent_code, Some("440300"))
  assert_eq(nanshan.full_name(), "广东省 / 深圳市 / 南山区")
}

///|
test "municipality districts are directly under the province" {
  let chaoyang = @region.lookup("110105").unwrap()
  assert_eq(chaoyang.name, "朝阳区")
  assert_eq(chaoyang.level, @region.RegionLevel::County)
  assert_eq(chaoyang.province_code, "110000")
  assert_eq(chaoyang.parent_code, Some("110000"))
  assert_eq(chaoyang.full_name(), "北京市 / 朝阳区")
  assert_eq(@region.lookup("110100"), None) // 民政部表不列“市辖区”占位码
  assert_eq(@region.cities("110000").length(), 0)
  assert_eq(@region.children("110000").length(), 16)
}

///|
test "province-administered county-level divisions" {
  // 湖北省直辖县级行政区划
  let xiantao = @region.lookup("429004").unwrap()
  assert_eq(xiantao.name, "仙桃市")
  assert_eq(xiantao.level, @region.RegionLevel::County)
  assert_eq(xiantao.parent_code, Some("420000"))
  assert_eq(xiantao.full_name(), "湖北省 / 仙桃市")
  // 河南省济源市
  let jiyuan = @region.lookup("419001").unwrap()
  assert_eq(jiyuan.name, "济源市")
  assert_eq(jiyuan.parent_code, Some("410000"))
  // 新疆生产建设兵团 白杨市 (2023)
  let baiyang = @region.lookup("659012").unwrap()
  assert_eq(baiyang.name, "白杨市")
  assert_eq(baiyang.parent_code, Some("650000"))
  // 海南省直辖县
  let wuzhishan = @region.lookup("469001").unwrap()
  assert_eq(wuzhishan.name, "五指山市")
  assert_eq(wuzhishan.parent_code, Some("460000"))
}

///|
test "2025 year-end changes are reflected" {
  // 2025: 重庆两江新区 (500157) added; 江北区 (500105) and 渝北区 (500112) retired.
  let liangjiang = @region.lookup("500157").unwrap()
  assert_eq(liangjiang.name, "两江新区")
  assert_eq(liangjiang.level, @region.RegionLevel::County)
  assert_eq(liangjiang.parent_code, Some("500000"))
  assert_eq(@region.lookup("500105"), None)
  assert_eq(@region.lookup("500112"), None)
  // 2024: 和康县、和安县
  assert_eq(@region.lookup("653228").unwrap().name, "和康县")
  assert_eq(@region.lookup("653229").unwrap().name, "和安县")
}

///|
test "cities without county-level children" {
  for code in ["441900", "442000", "460400", "620200"] {
    let city = @region.lookup(code).unwrap()
    assert_eq(city.level, @region.RegionLevel::City)
    assert_eq(@region.children(code).length(), 0)
    assert_eq(@region.counties(code).length(), 0)
  }
  assert_eq(@region.lookup("441900").unwrap().name, "东莞市")
}

///|
test "province_of works for county codes and retired codes" {
  assert_eq(@region.province_of("440305").unwrap().code, "440000")
  assert_eq(@region.province_of("419001").unwrap().name, "河南省")
  assert_eq(@region.province_of("110105").unwrap().name, "北京市")
  // 旧码（已撤销）仍可按前两位解析到省。
  assert_eq(
    @region.province_of("500105"),
    Some(@region.lookup("500000").unwrap()),
  )
  // 完整地址码已不存在，但省级前缀仍可解析。
  assert_eq(@region.province_of("110199").unwrap().name, "北京市")
  assert_eq(@region.province_of("990101"), None)
  assert_eq(@region.province_of("1101"), None)
  assert_eq(@region.province_of("abcdef"), None)
}

///|
test "children, cities and counties" {
  let cities = @region.cities("440000")
  assert_eq(cities.length(), 21)
  assert_eq(cities[0].name, "广州市")
  assert_eq(cities[20].name, "云浮市")
  let counties = @region.counties("440300")
  assert_eq(counties.length(), 9)
  assert_eq(counties.map(fn(r) { r.name }), [
    "罗湖区", "福田区", "南山区", "宝安区", "龙岗区", "盐田区",
    "龙华区", "坪山区", "光明区",
  ])
  // 河南省：17 个地级市 + 1 个省直辖县级市（济源市）。
  let henan = @region.children("410000")
  assert_eq(henan.length(), 18)
  assert_eq(
    henan.filter(fn(r) { r.level == @region.RegionLevel::City }).length(),
    17,
  )
  assert_eq(henan[17].name, "济源市")
  // 非法的 / 县级节点没有下级。
  assert_eq(@region.children("999999").length(), 0)
  assert_eq(@region.children("440305").length(), 0)
  assert_eq(@region.children("4403").length(), 0)
}

///|
test "table structure invariants" {
  // 34 provinces; every non-province row sits below a province; the recursive
  // walk covers every row exactly once.
  let mut total = 0
  let mut province_count = 0
  let mut city_count = 0
  let mut county_count = 0
  let mut direct_county_count = 0
  for province in @region.provinces() {
    province_count += 1
    total += 1
    for child in @region.children(province.code) {
      total += 1
      match child.level {
        @region.RegionLevel::City => {
          city_count += 1
          for county in @region.children(child.code) {
            assert_eq(county.level, @region.RegionLevel::County)
            assert_eq(county.parent_code, Some(child.code))
            county_count += 1
            total += 1
          }
        }
        @region.RegionLevel::County => {
          direct_county_count += 1
          assert_eq(child.parent_code, Some(province.code))
        }
        @region.RegionLevel::Province => fail("province cannot be a child")
      }
    }
  }
  assert_eq(province_count, 34)
  assert_eq(city_count, 333)
  assert_eq(county_count + direct_county_count, 2845)
  assert_eq(direct_county_count, 117)
  assert_eq(total, 3212)
  assert_eq(total, @region.count())
}

///|
test "search by name and by code prefix" {
  let by_name = @region.search("南山")
  // 深圳市南山区 (440305) 与鹤岗市南山区 (230404)
  assert_eq(by_name.length(), 2)
  assert_true(
    by_name.any(fn(r) { r.code == "440305" && r.name == "南山区" }),
  )
  assert_true(
    by_name.any(fn(r) { r.code == "230404" && r.name == "南山区" }),
  )
  let by_code = @region.search("1101", limit=3)
  assert_eq(by_code.map(fn(r) { r.code }), ["110101", "110102", "110105"])
  assert_eq(@region.search("").length(), 0)
  assert_eq(@region.search("   ").length(), 0)
  assert_eq(@region.search("南山", limit=0).length(), 0)
  // 重名地区都能被搜到。
  let chaoyang = @region.search("朝阳区")
  assert_true(chaoyang.length() >= 2)
  assert_true(chaoyang.any(fn(r) { r.code == "110105" }))
  assert_true(chaoyang.any(fn(r) { r.code == "220104" }))
}

///|
test "path and full_name" {
  assert_eq(@region.lookup("110000").unwrap().full_name(), "北京市")
  assert_eq(
    @region.lookup("440300").unwrap().full_name(),
    "广东省 / 深圳市",
  )
  assert_eq(
    @region.lookup("440305").unwrap().full_name(),
    "广东省 / 深圳市 / 南山区",
  )
  assert_eq(@region.lookup("440305").unwrap().path().map(fn(r) { r.code }), [
    "440000", "440300", "440305",
  ])
  assert_eq(
    @region.lookup("659001").unwrap().full_name(),
    "新疆维吾尔自治区 / 石河子市",
  )
  assert_eq(
    @region.lookup("810000").unwrap().full_name(),
    "香港特别行政区",
  )
}

///|
test "level derivation rejects malformed codes" {
  assert_eq(
    @region.RegionLevel::of_code("110000"),
    Some(@region.RegionLevel::Province),
  )
  assert_eq(
    @region.RegionLevel::of_code("440300"),
    Some(@region.RegionLevel::City),
  )
  assert_eq(
    @region.RegionLevel::of_code("440305"),
    Some(@region.RegionLevel::County),
  )
  assert_eq(
    @region.RegionLevel::of_code("710000"),
    Some(@region.RegionLevel::Province),
  )
  assert_eq(@region.RegionLevel::of_code("11000"), None)
  assert_eq(@region.RegionLevel::of_code("1100000"), None)
  assert_eq(@region.RegionLevel::of_code("11000a"), None)
  assert_eq(@region.RegionLevel::of_code(""), None)
}

///|
test "lookup rejects malformed and unknown codes" {
  assert_eq(@region.lookup(""), None)
  assert_eq(@region.lookup("11000"), None)
  assert_eq(@region.lookup("1101010"), None)
  assert_eq(@region.lookup("11010x"), None)
  assert_eq(@region.lookup("999999"), None)
  assert_eq(@region.lookup("830000"), None) // 台湾居民居住证地址码不属于 GB/T 2260
  assert_false(@region.exists("999999"))
  assert_true(@region.exists("310101"))
  assert_eq(@region.lookup("310101").unwrap().name, "黄浦区")
}
