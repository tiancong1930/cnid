///|
fn id_parse(
  value : String,
  today : @civil.CivilDate,
) -> @idcard.IdCard raise CliError {
  try @idcard.parse_at(value, today) catch {
    @idcard.IdCardError::_ as error => raise CliError::IdCard(error)
  } noraise {
    card => card
  }
}

///|
fn id_upgrade(value : String) -> String raise CliError {
  try @idcard.upgrade_15(value) catch {
    @idcard.IdCardError::_ as error => raise CliError::IdCard(error)
  } noraise {
    number => number
  }
}

///|
fn id_generate(
  region_code : String,
  birth : @civil.CivilDate,
  sex : @idcard.Sex,
  rng : () -> UInt64,
  today : @civil.CivilDate,
) -> @idcard.IdCard raise CliError {
  try @idcard.generate(region_code, birth, sex, rng, today~) catch {
    @idcard.IdCardError::_ as error => raise CliError::IdCard(error)
  } noraise {
    card => card
  }
}

///|
fn id_mask(
  card : @idcard.IdCard,
  options : @mask.MaskOptions,
) -> String raise CliError {
  try card.mask(options~) catch {
    @mask.MaskError::_ as error => raise CliError::Mask(error)
  } noraise {
    masked => masked
  }
}

///|
fn uscc_parse(value : String) -> @uscc.Uscc raise CliError {
  try @uscc.parse(value) catch {
    @uscc.UsccError::_ as error => raise CliError::Uscc(error)
  } noraise {
    code => code
  }
}

///|
fn uscc_generate(
  region_code : String,
  department : Char,
  category : Char,
  rng : () -> UInt64,
) -> @uscc.Uscc raise CliError {
  try @uscc.generate(region_code, department, category, rng) catch {
    @uscc.UsccError::_ as error => raise CliError::Uscc(error)
  } noraise {
    code => code
  }
}

///|
fn mask_middle(
  value : String,
  options : @mask.MaskOptions,
) -> String raise CliError {
  try @mask.mask_middle(value, options) catch {
    @mask.MaskError::_ as error => raise CliError::Mask(error)
  } noraise {
    masked => masked
  }
}

///|
fn mask_options_from(
  parsed : Parsed,
  default_prefix : Int32,
  default_suffix : Int32,
) -> @mask.MaskOptions raise CliError {
  let keep_prefix = int_option(parsed, "--keep-prefix", default_prefix, 0, 1000)
  let keep_suffix = int_option(parsed, "--keep-suffix", default_suffix, 0, 1000)
  let mask_char = char_option(parsed, "--mask-char", '*')
  @mask.MaskOptions::new(keep_prefix~, keep_suffix~, mask_char~)
}

///|
fn parse_birth_option(raw : String) -> @civil.CivilDate raise CliError {
  match @civil.CivilDate::parse(raw) {
    Some(date) => date
    None =>
      raise CliError::Usage(
        message="出生日期应为有效日期 YYYY-MM-DD，实际为 \{raw}",
      )
  }
}

///|
fn parse_sex_option(raw : String) -> @idcard.Sex raise CliError {
  match @idcard.Sex::parse(raw) {
    Some(sex) => sex
    None =>
      raise CliError::Usage(
        message="性别应为 male / female / 男 / 女，实际为 \{raw}",
      )
  }
}

///|
fn required_option(parsed : Parsed, name : String) -> String raise CliError {
  match value_of(parsed, name) {
    Some(value) => value
    None => raise CliError::Usage(message="缺少必需选项 \{name}")
  }
}

///|
fn json_string_array(items : Array[String]) -> String {
  let buf = StringBuilder()
  buf.write_string("[\n")
  for index, item in items {
    buf.write_string("  ")
    buf.write_string(item)
    if index + 1 < items.length() {
      buf.write_string(",")
    }
    buf.write_string("\n")
  }
  buf.write_string("]")
  buf.to_string()
}

///|
fn cmd_id(args : ArrayView[String]) -> Int32 raise CliError {
  if args.length() == 0 || args[0] == "-h" || args[0] == "--help" {
    print_help_id()
    return 0
  }
  let sub = args[0]
  let rest = args[1:]
  match sub {
    "validate" => {
      let parsed = parse_args(rest, [], ["--json"])
      if has_switch(parsed, "--help") {
        print_help_id()
        return 0
      }
      let value = require_positional(parsed, 0, "<证件号>")
      let today = @civil.today_cst()
      let json_mode = has_switch(parsed, "--json")
      let mut failure : @idcard.IdCardError? = None
      let parsed_card : @idcard.IdCard? = try
        Some(@idcard.parse_at(value, today))
      catch {
        @idcard.IdCardError::_ as error => {
          failure = Some(error)
          None
        }
      } noraise {
        card => card
      }
      match parsed_card {
        Some(card) => {
          if json_mode {
            let label = @batch.json_string(card.kind.label())
            println(
              "{\n  \"valid\": true,\n  \"kind\": \"\{card.kind.key()}\",\n  \"label\": \{label}\n}",
            )
          } else {
            println("有效: \{card.kind.label()}（\{card.kind.key()}）")
          }
          0
        }
        None => {
          let message_text = match failure {
            Some(error) => error.message()
            None => "无效证件号"
          }
          if json_mode {
            let message = @batch.json_string(message_text)
            println(
              "{\n  \"valid\": false,\n  \"kind\": \"unknown\",\n  \"error\": \{message}\n}",
            )
          } else {
            eprintln("无效: \{message_text}")
          }
          1
        }
      }
    }
    "parse" => {
      let parsed = parse_args(rest, [], ["--json"])
      if has_switch(parsed, "--help") {
        print_help_id()
        return 0
      }
      let value = require_positional(parsed, 0, "<证件号>")
      let today = @civil.today_cst()
      let card = id_parse(value, today)
      if has_switch(parsed, "--json") {
        println(idcard_json(card, today))
      } else {
        print_idcard(card, today)
      }
      0
    }
    "mask" => {
      let parsed = parse_args(
        rest,
        ["--keep-prefix", "--keep-suffix", "--mask-char"],
        ["--json"],
      )
      if has_switch(parsed, "--help") {
        print_help_id()
        return 0
      }
      let value = require_positional(parsed, 0, "<证件号>")
      let options = mask_options_from(parsed, 3, 4)
      let card = id_parse(value, @civil.today_cst())
      let masked = id_mask(card, options)
      if has_switch(parsed, "--json") {
        println("{\n  \"masked\": \{@batch.json_string(masked)}\n}")
      } else {
        println(masked)
      }
      0
    }
    "upgrade" => {
      let parsed = parse_args(rest, [], ["--json"])
      if has_switch(parsed, "--help") {
        print_help_id()
        return 0
      }
      let value = require_positional(parsed, 0, "<15 位旧证号>")
      let upgraded = id_upgrade(value)
      if has_switch(parsed, "--json") {
        println("{\n  \"upgraded\": \{@batch.json_string(upgraded)}\n}")
      } else {
        println(upgraded)
      }
      0
    }
    "generate" => {
      let parsed = parse_args(
        rest,
        ["--region", "--birth", "--sex", "--count", "--seed"],
        ["--json"],
      )
      if has_switch(parsed, "--help") {
        print_help_id()
        return 0
      }
      let region = required_option(parsed, "--region")
      let birth = parse_birth_option(required_option(parsed, "--birth"))
      let sex = parse_sex_option(required_option(parsed, "--sex"))
      let count = int_option(parsed, "--count", 1, 1, 1000)
      let seed = match uint64_option(parsed, "--seed") {
        Some(value) => value
        None => default_seed()
      }
      let today = @civil.today_cst()
      let rng = Rng::new(seed)
      let next : () -> UInt64 = fn() { rng.next() }
      let json_mode = has_switch(parsed, "--json")
      let items : Array[String] = []
      for _ in 0..<count {
        let card = id_generate(region, birth, sex, next, today)
        if json_mode {
          items.push(idcard_json(card, today))
        } else {
          println(card.number)
        }
      }
      if json_mode {
        println(json_string_array(items))
      }
      0
    }
    _ => raise CliError::Usage(message="未知的 id 子命令 \{sub}")
  }
}

///|
fn cmd_uscc(args : ArrayView[String]) -> Int32 raise CliError {
  if args.length() == 0 || args[0] == "-h" || args[0] == "--help" {
    print_help_uscc()
    return 0
  }
  let sub = args[0]
  let rest = args[1:]
  match sub {
    "validate" => {
      let parsed = parse_args(rest, [], ["--json"])
      if has_switch(parsed, "--help") {
        print_help_uscc()
        return 0
      }
      let value = require_positional(parsed, 0, "<统一社会信用代码>")
      let json_mode = has_switch(parsed, "--json")
      let mut failure : @uscc.UsccError? = None
      let parsed_code : @uscc.Uscc? = try Some(@uscc.parse(value)) catch {
        @uscc.UsccError::_ as error => {
          failure = Some(error)
          None
        }
      } noraise {
        code => code
      }
      match parsed_code {
        Some(code) => {
          if json_mode {
            let dept = match code.department {
              Some(name) => @batch.json_string(name)
              None => "null"
            }
            println(
              "{\n  \"valid\": true,\n  \"code\": \{@batch.json_string(code.code)},\n  \"department\": \{dept}\n}",
            )
          } else {
            println("有效: 统一社会信用代码（uscc）")
          }
          0
        }
        None => {
          let message_text = match failure {
            Some(error) => error.message()
            None => "无效统一社会信用代码"
          }
          if json_mode {
            let message = @batch.json_string(message_text)
            println(
              "{\n  \"valid\": false,\n  \"code\": \"unknown\",\n  \"error\": \{message}\n}",
            )
          } else {
            eprintln("无效: \{message_text}")
          }
          1
        }
      }
    }
    "parse" => {
      let parsed = parse_args(rest, [], ["--json"])
      if has_switch(parsed, "--help") {
        print_help_uscc()
        return 0
      }
      let value = require_positional(parsed, 0, "<统一社会信用代码>")
      let code = uscc_parse(value)
      if has_switch(parsed, "--json") {
        println(uscc_json(code))
      } else {
        print_uscc(code)
      }
      0
    }
    "mask" => {
      let parsed = parse_args(
        rest,
        ["--keep-prefix", "--keep-suffix", "--mask-char"],
        ["--json"],
      )
      if has_switch(parsed, "--help") {
        print_help_uscc()
        return 0
      }
      let value = require_positional(parsed, 0, "<统一社会信用代码>")
      let options = mask_options_from(parsed, 4, 4)
      let code = uscc_parse(value)
      let masked = mask_middle(code.code, options)
      if has_switch(parsed, "--json") {
        println("{\n  \"masked\": \{@batch.json_string(masked)}\n}")
      } else {
        println(masked)
      }
      0
    }
    "generate" => {
      let parsed = parse_args(
        rest,
        ["--region", "--department", "--category", "--count", "--seed"],
        ["--json"],
      )
      if has_switch(parsed, "--help") {
        print_help_uscc()
        return 0
      }
      let region = required_option(parsed, "--region")
      let department = char_option(parsed, "--department", '9')
      let category = char_option(parsed, "--category", '1')
      let count = int_option(parsed, "--count", 1, 1, 1000)
      let seed = match uint64_option(parsed, "--seed") {
        Some(value) => value
        None => default_seed()
      }
      let rng = Rng::new(seed)
      let next : () -> UInt64 = fn() { rng.next() }
      let json_mode = has_switch(parsed, "--json")
      let items : Array[String] = []
      for _ in 0..<count {
        let code = uscc_generate(region, department, category, next)
        if json_mode {
          items.push(uscc_json(code))
        } else {
          println(code.code)
        }
      }
      if json_mode {
        println(json_string_array(items))
      }
      0
    }
    _ => raise CliError::Usage(message="未知的 uscc 子命令 \{sub}")
  }
}

///|
fn parse_level_option(parsed : Parsed) -> @region.RegionLevel? raise CliError {
  match value_of(parsed, "--level") {
    None => None
    Some(raw) =>
      match raw {
        "province" => Some(@region.RegionLevel::Province)
        "city" => Some(@region.RegionLevel::City)
        "county" => Some(@region.RegionLevel::County)
        _ =>
          raise CliError::Usage(
            message="选项 --level 应为 province / city / county，实际为 \{raw}",
          )
      }
  }
}

///|
fn print_region_lines(regions : Array[@region.Region]) -> Unit {
  for region in regions {
    println(
      "\{region.code}  \{region.name}  [\{level_label(region.level)}]  \{region.full_name()}",
    )
  }
}

///|
fn cmd_region(args : ArrayView[String]) -> Int32 raise CliError {
  if args.length() == 0 || args[0] == "-h" || args[0] == "--help" {
    print_help_region()
    return 0
  }
  let sub = args[0]
  let rest = args[1:]
  match sub {
    "get" => {
      let parsed = parse_args(rest, [], ["--json"])
      if has_switch(parsed, "--help") {
        print_help_region()
        return 0
      }
      let code = require_positional(parsed, 0, "<6 位行政区划代码>")
      match @region.lookup(code) {
        Some(region) => {
          if has_switch(parsed, "--json") {
            println(region_json(region))
          } else {
            print_region(region)
          }
          0
        }
        None =>
          raise CliError::NotFound(
            message="未找到行政区划代码 \{code}",
          )
      }
    }
    "list" => {
      let parsed = parse_args(rest, ["--under", "--level"], ["--json"])
      if has_switch(parsed, "--help") {
        print_help_region()
        return 0
      }
      let level = parse_level_option(parsed)
      let base : Array[@region.Region] = match value_of(parsed, "--under") {
        None => @region.provinces()
        Some(raw) => {
          let code = if raw.length() == 2 {
            raw + "0000"
          } else if raw.length() == 4 {
            raw + "00"
          } else {
            raw
          }
          match @region.lookup(code) {
            Some(region) => @region.children(region.code)
            None =>
              raise CliError::NotFound(
                message="未找到行政区划代码 \{raw}",
              )
          }
        }
      }
      let filtered : Array[@region.Region] = match level {
        None => base
        Some(wanted) => base.filter(fn(region) { region.level == wanted })
      }
      if has_switch(parsed, "--json") {
        let items = filtered.map(fn(region) { region_json(region) })
        println(json_string_array(items))
      } else {
        print_region_lines(filtered)
      }
      0
    }
    "search" => {
      let parsed = parse_args(rest, ["--limit"], ["--json"])
      if has_switch(parsed, "--help") {
        print_help_region()
        return 0
      }
      let keyword = require_positional(parsed, 0, "<关键词或代码前缀>")
      let limit = int_option(parsed, "--limit", 20, 1, 500)
      let found = @region.search(keyword, limit~)
      if has_switch(parsed, "--json") {
        let items = found.map(fn(region) { region_json(region) })
        println(json_string_array(items))
      } else if found.length() == 0 {
        println("未找到匹配的行政区划")
      } else {
        print_region_lines(found)
      }
      0
    }
    _ => raise CliError::Usage(message="未知的 region 子命令 \{sub}")
  }
}

///|
fn cmd_identify(args : ArrayView[String]) -> Int32 raise CliError {
  let parsed = parse_args(args, [], ["--json"])
  if has_switch(parsed, "--help") {
    print_help_identify()
    return 0
  }
  let value = require_positional(
    parsed, 0, "<证件号或统一社会信用代码>",
  )
  let kind = @cnid.identify(value)
  if has_switch(parsed, "--json") {
    println(identify_json(kind))
  } else if kind == @cnid.DocumentKind::Unknown {
    println(
      "未知：不是有效的居民身份证号、港澳台居民居住证号或统一社会信用代码",
    )
  } else {
    println("\{kind.label()}（\{kind.key()}）")
  }
  if kind == @cnid.DocumentKind::Unknown {
    1
  } else {
    0
  }
}
