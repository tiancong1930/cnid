///|
fn version_string() -> String {
  "cnid 0.1.0"
}

///|
fn help_global_text() -> String {
  let text =
    #|cnid — 中国证件与主体标识校验解析工具（居民身份证 / 港澳台居民居住证 / 统一社会信用代码 / 行政区划码）
    #|
    #|用法:
    #|  cnid <command> [options]
    #|
    #|命令:
    #|  id         居民身份证 / 港澳台居民居住证: validate | parse | mask | upgrade | generate
    #|  uscc       统一社会信用代码（GB 32100-2015）: validate | parse | mask | generate
    #|  region     行政区划代码（GB/T 2260, 2025-12-31）: get | list | search
    #|  batch      CSV 批量清洗: batch id <file.csv> | batch uscc <file.csv>
    #|  identify   自动识别有效证件类型
    #|  version    显示版本
    #|
    #|全局选项:
    #|  -h, --help     显示帮助（也可用于任意子命令）
    #|  -V, --version  显示版本
    #|
    #|示例:
    #|  cnid id parse 11010519491231002X
    #|  cnid id mask 11010519491231002X --keep-prefix 6 --keep-suffix 4
    #|  cnid id upgrade 110105491231002
    #|  cnid id generate --region 110105 --birth 1990-01-01 --sex female --count 3 --seed 42
    #|  cnid uscc parse 91440300708461136T --json
    #|  cnid uscc generate --region 440300 --department 9 --category 1 --seed 7
    #|  cnid region search 南山
    #|  cnid region list --under 44 --level city
    #|  cnid identify 91440300708461136T
    #|  cnid batch id ids.csv --column 1 --json
    #|
    #|退出码: 0 成功；1 校验失败或运行错误；2 用法错误。
    #|
  text
}

///|
fn print_help_global() -> Unit {
  println(help_global_text())
}

///|
fn help_id_text() -> String {
  let text =
    #|用法: cnid id <validate|parse|mask|upgrade|generate> ...
    #|
    #|  validate <证件号> [--json]
    #|      校验 15/18 位居民身份证或港澳台居民居住证号码。
    #|  parse <证件号> [--json]
    #|      解析号码：类型、出生日期、性别、行政区划、周岁、脱敏号码。
    #|  mask <证件号> [--keep-prefix N] [--keep-suffix N] [--mask-char C] [--json]
    #|      校验后脱敏，默认保留前 3 后 4（110***********002X）。
    #|  upgrade <15 位旧证号> [--json]
    #|      校验 15 位旧版号码并升为 18 位（补 19 + 校验码）。
    #|  generate --region <6 位码> --birth <YYYY-MM-DD> --sex <male|female|男|女>
    #|           [--count N] [--seed N] [--json]
    #|      生成校验合法的合成测试号码（不对应真实个人），默认 --seed 取系统时间。
    #|
    #|说明: 校验顺序为长度 → 字符 → 地址码 → 出生日期 → 顺序码 → 校验码；
    #|      18 位末位 x 会规范化为 X；完整 6 位地址码未收录但省级前缀有效时，
    #|      解析结果 region 为空、province 仍可给出（兼容历史区划码）。
    #|
  text
}

///|
fn print_help_id() -> Unit {
  println(help_id_text())
}

///|
fn help_uscc_text() -> String {
  let text =
    #|用法: cnid uscc <validate|parse|mask|generate> ...
    #|
    #|  validate <代码> [--json]
    #|      按 GB 32100-2015 校验 18 位统一社会信用代码。
    #|  parse <代码> [--json]
    #|      解析登记管理部门、机构类别、登记机关行政区划、主体标识码（组织机构代码）
    #|      及其 GB 11714 校验位是否有效。
    #|  mask <代码> [--keep-prefix N] [--keep-suffix N] [--mask-char C] [--json]
    #|      校验后脱敏，默认保留前 4 后 4（9144**********136T）。
    #|  generate --region <6 位码|100000> [--department C] [--category C]
    #|           [--count N] [--seed N] [--json]
    #|      生成结构完整的合成代码；--department 默认 9、--category 默认 1（工商·企业）。
    #|
    #|说明: 可用字符为数字与除 I、O、Z、S、V 外的大写字母（小写会规范化为大写）；
    #|      校验顺序为长度 → 字符 → 行政区划码 → 校验码。
    #|
  text
}

///|
fn print_help_uscc() -> Unit {
  println(help_uscc_text())
}

///|
fn help_region_text() -> String {
  let text =
    #|用法: cnid region <get|list|search> ...
    #|
    #|  get <6 位代码> [--json]
    #|      按代码查询行政区划。
    #|  list [--under <代码或前缀>] [--level province|city|county] [--json]
    #|      列出下级行政区划；不带 --under 时列出全部 34 个省级行政区。
    #|  search <关键词或代码前缀> [--limit N] [--json]
    #|      按名称子串或代码前缀检索，默认最多 20 条。
    #|
    #|数据版本: GB/T 2260 行政区划代码，截至 2025-12-31（民政部 / 国家地名信息库）。
    #|      层级由代码推导：XX0000 省级、XXXX00 地级、其余县级；直辖市区县与省直辖
    #|      县级行政区划直接挂在省级之下。
    #|
  text
}

///|
fn print_help_region() -> Unit {
  println(help_region_text())
}

///|
fn help_batch_text() -> String {
  let text =
    #|用法: cnid batch <id|uscc> <file.csv> [options]
    #|
    #|  batch id <file.csv> [--column N] [--no-header] [--json]
    #|  batch uscc <file.csv> [--column N] [--no-header] [--json]
    #|
    #|选项:
    #|  --column N        要校验的列（从 1 开始，默认 1）
    #|  --no-header       首行不是表头，按数据行处理
    #|  --json            输出 JSON Lines（默认输出 CSV）
    #|  --keep-prefix N / --keep-suffix N / --mask-char C
    #|                    脱敏选项（id 默认 3+4，uscc 默认 4+4）
    #|
    #|说明: 空行跳过；单元格两端空白会被去除；无效行保留并附带 error 说明，
    #|      输出与输入行号（line 列为从 1 开始的物理行号）一一对应。
    #|
  text
}

///|
fn print_help_batch() -> Unit {
  println(help_batch_text())
}

///|
fn help_identify_text() -> String {
  let text =
    #|用法: cnid identify <证件号或统一社会信用代码> [--json]
    #|
    #|自动识别有效号码的类型：居民身份证（18 位 / 15 位）、港澳台居民居住证（香港 / 澳门 /
    #|台湾）或统一社会信用代码。无法识别时退出码为 1。
    #|
  text
}

///|
fn print_help_identify() -> Unit {
  println(help_identify_text())
}
