///|
let today : @civil.CivilDate = { year: 2026, month: 12, day: 21, }

///|
test "CSV record parsing and formatting round-trip" {
  assert_eq(@batch.parse_record("a,\"b,c\",\"d\"\"e\",f"), [
    "a", "b,c", "d\"e", "f",
  ])
  assert_eq(@batch.parse_record("  x , y "), ["  x ", " y "])
  assert_eq(
    @batch.format_record(["plain", "a,b", "q\"q", "line\nbreak"]),
    "plain,\"a,b\",\"q\"\"q\",\"line\nbreak\"",
  )
  // Parsing a formatted record gives the original fields back.
  let fields = ["张三", "a,b", "he said \"hi\"", ""]
  assert_eq(@batch.parse_record(@batch.format_record(fields)), fields)
}

///|
test "JSON escaping" {
  assert_eq(@batch.json_escape("a\"b\\c"), "a\\\"b\\\\c")
  assert_eq(@batch.json_escape("line1\nline2\t!"), "line1\\nline2\\t!")
  assert_eq(@batch.json_escape("中文"), "中文")
  let ctrl : String = (1).unsafe_to_char().to_string()
  assert_eq(@batch.json_escape(ctrl), "\\u0001")
  assert_eq(@batch.json_string("hi\"there"), "\"hi\\\"there\"")
}

///|
test "clean_idcards with header, blank lines and CRLF" {
  let csv = "id,name\r\n11010519491231002X,张三\r\n\r\n 440305199508201235 ,李四\r\n110105194912310021,王五\r\nbad,赵六\r\n"
  let rows = @batch.clean_idcards(csv, 1, today~)
  assert_eq(rows.length(), 4)
  assert_true(rows[0].ok)
  assert_eq(rows[0].line, 2)
  assert_eq(rows[0].input, "11010519491231002X")
  assert_eq(rows[0].normalized, Some("11010519491231002X"))
  assert_eq(rows[0].kind, Some("resident_18"))
  assert_eq(rows[0].sex, Some("female"))
  assert_eq(rows[0].birth_date, Some("1949-12-31"))
  assert_eq(rows[0].province, Some("北京市"))
  assert_eq(rows[0].region, Some("北京市 / 朝阳区"))
  assert_eq(rows[0].masked, Some("110***********002X"))
  assert_eq(rows[0].error, None)
  assert_true(rows[1].ok)
  assert_eq(rows[1].line, 4)
  assert_eq(rows[1].input, "440305199508201235")
  assert_eq(rows[1].sex, Some("male"))
  assert_eq(rows[1].region, Some("广东省 / 深圳市 / 南山区"))
  assert_false(rows[2].ok)
  assert_eq(rows[2].line, 5)
  assert_true(rows[2].error.unwrap().contains("校验码"))
  assert_false(rows[3].ok)
  assert_true(rows[3].error.unwrap().contains("长度"))
}

///|
test "clean_idcards without header, BOM and quoted fields" {
  let bom : String = (0xFEFF).unsafe_to_char().to_string()
  let csv = bom +
    "\"110105491231002\",\"x,y\"\n810000199001010019,z\n110105202701010016,w\n"
  let rows = @batch.clean_idcards(csv, 1, has_header=false, today~)
  assert_eq(rows.length(), 3)
  assert_true(rows[0].ok)
  assert_eq(rows[0].line, 1)
  assert_eq(rows[0].kind, Some("resident_15"))
  assert_eq(rows[0].normalized, Some("11010519491231002X"))
  assert_true(rows[1].ok)
  assert_eq(rows[1].province, Some("香港特别行政区"))
  assert_eq(rows[1].region, Some("香港特别行政区"))
  assert_false(rows[2].ok)
  assert_true(rows[2].error.unwrap().contains("晚于当前日期"))
}

///|
test "clean_idcards column selection and out-of-range column" {
  let csv = "name,id\n张三,11010519491231002X\n李四\n"
  let rows = @batch.clean_idcards(csv, 2, today~)
  assert_true(rows[0].ok)
  assert_eq(rows[0].input, "11010519491231002X")
  assert_false(rows[1].ok)
  assert_eq(rows[1].input, "")
  assert_true(rows[1].error.unwrap().contains("超出"))
  let wrong = @batch.clean_idcards(csv, 5, today~)
  assert_false(wrong[0].ok)
  assert_true(wrong[0].error.unwrap().contains("超出"))
  // Column 0 is rejected as out of range for every row.
  let zero = @batch.clean_idcards(csv, 0, today~)
  assert_false(zero[0].ok)
  assert_false(zero[1].ok)
}

///|
test "clean_idcards custom mask and invalid mask options" {
  let csv = "id\n11010519491231002X\n"
  let rows = @batch.clean_idcards(
    csv,
    1,
    today~,
    mask_options=@mask.MaskOptions::new(keep_prefix=6, keep_suffix=4),
  )
  assert_eq(rows[0].masked, Some("110105********002X"))
  let none : @mask.MaskError? = None
  let err : @mask.MaskError? = try {
    ignore(
      @batch.clean_idcards(
        csv,
        1,
        today~,
        mask_options=@mask.MaskOptions::new(keep_prefix=20, keep_suffix=20),
      ),
    )
    none
  } catch {
    @mask.MaskError::_ as error => Some(error)
  } noraise {
    _ => none
  }
  assert_eq(
    err,
    Some(
      @mask.MaskError::MaskRangeTooLarge(
        length=18,
        keep_prefix=20,
        keep_suffix=20,
      ),
    ),
  )
}

///|
test "idcard batch CSV and JSONL output" {
  let csv = "id\n11010519491231002X\nbad\n"
  let rows = @batch.clean_idcards(csv, 1, today~)
  let out_csv = @batch.idcard_batch_to_csv(rows)
  let lines = out_csv.split("\n").map(fn(line) { line.to_owned() }).collect()
  assert_eq(
    lines[0],
    "line,input,ok,normalized,kind,sex,birth_date,province,region,masked,error",
  )
  assert_true(lines[1].contains("11010519491231002X"))
  assert_true(lines[1].contains("110***********002X"))
  assert_true(lines[2].contains("false"))
  let out_jsonl = @batch.idcard_batch_to_jsonl(rows)
  let expected = "{\"line\":2,\"input\":\"11010519491231002X\",\"ok\":true,\"normalized\":\"11010519491231002X\",\"kind\":\"resident_18\",\"sex\":\"female\",\"birth_date\":\"1949-12-31\",\"province\":\"北京市\",\"region\":\"北京市 / 朝阳区\",\"masked\":\"110***********002X\",\"error\":null}\n" +
    "{\"line\":3,\"input\":\"bad\",\"ok\":false,\"normalized\":null,\"kind\":null,\"sex\":null,\"birth_date\":null,\"province\":null,\"region\":null,\"masked\":null,\"error\":\"证件号长度应为 15 或 18 位，实际为 3 位\"}\n"
  assert_eq(out_jsonl, expected)
}

///|
test "clean_usccs with header and invalid rows" {
  let csv = "code,note\n91440300708461136T,ok\n91350100m000100y43,lowercase\n91350100M000100Y44,bad\n\n"
  let rows = @batch.clean_usccs(csv, 1)
  assert_eq(rows.length(), 3)
  assert_true(rows[0].ok)
  assert_eq(rows[0].line, 2)
  assert_eq(rows[0].normalized, Some("91440300708461136T"))
  assert_eq(rows[0].department, Some("工商"))
  assert_eq(rows[0].category, Some("企业"))
  assert_eq(rows[0].region, Some("广东省 / 深圳市"))
  assert_eq(rows[0].org_code_valid, Some(true))
  assert_eq(rows[0].masked, Some("9144**********136T"))
  assert_true(rows[1].ok)
  assert_eq(rows[1].normalized, Some("91350100M000100Y43"))
  assert_false(rows[2].ok)
  assert_true(rows[2].error.unwrap().contains("校验码"))
}

///|
test "uscc batch CSV and JSONL output" {
  let csv = "code\n91440300708461136T\n91350100M000100Y44\n"
  let rows = @batch.clean_usccs(csv, 1, has_header=true)
  let out_csv = @batch.uscc_batch_to_csv(rows)
  let lines = out_csv.split("\n").map(fn(line) { line.to_owned() }).collect()
  assert_eq(
    lines[0],
    "line,input,ok,normalized,department,category,region,org_code_valid,masked,error",
  )
  assert_true(lines[1].contains("91440300708461136T"))
  assert_true(lines[1].contains("true"))
  let out_jsonl = @batch.uscc_batch_to_jsonl(rows)
  let expected = "{\"line\":2,\"input\":\"91440300708461136T\",\"ok\":true,\"normalized\":\"91440300708461136T\",\"department\":\"工商\",\"category\":\"企业\",\"region\":\"广东省 / 深圳市\",\"org_code_valid\":true,\"masked\":\"9144**********136T\",\"error\":null}\n" +
    "{\"line\":3,\"input\":\"91350100M000100Y44\",\"ok\":false,\"normalized\":null,\"department\":null,\"category\":null,\"region\":null,\"org_code_valid\":null,\"masked\":null,\"error\":\"校验码应为 '3'，实际为 '4'\"}\n"
  assert_eq(out_jsonl, expected)
}

///|
test "uscc batch rejects invalid mask options" {
  let csv = "code\n91440300708461136T\n"
  let none : @mask.MaskError? = None
  let err : @mask.MaskError? = try {
    ignore(
      @batch.clean_usccs(
        csv,
        1,
        mask_options=@mask.MaskOptions::new(keep_prefix=-1),
      ),
    )
    none
  } catch {
    @mask.MaskError::_ as error => Some(error)
  } noraise {
    _ => none
  }
  assert_eq(
    err,
    Some(@mask.MaskError::NegativeKeep(keep_prefix=-1, keep_suffix=1)),
  )
}
