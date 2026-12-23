# cnid

用 MoonBit 编写的中国证件与主体标识工具库：**居民身份证（15 / 18 位）、港澳台居民居住证、统一社会信用代码（GB 32100-2015）、GB/T 2260 行政区划码** 的校验、解析、脱敏、合成测试数据生成与 CSV 批量清洗，附带一个零第三方 CLI 依赖的原生命令行工具。

- 纯 MoonBit 库：`civil` / `mask` / `region` / `idcard` / `uscc` / `cnid` / `batch` 全部可在 `wasm`、`wasm-gc`、`js`、`native` 四个后端运行并通过测试。
- 零依赖库：只有 `cmd/main`（读取 CSV 文件）使用 `moonbitlang/async/fs`，库本身不依赖任何第三方包。
- 确定性：核心 API 的"今天"（`today`）与随机源（`rng`）都可注入；系统时钟只在边缘默认值中使用。
- 文档即测试：README 与 API 文档中的示例都由 `moon check` / `moon test` 实际执行。

> 本项目只验证**编码格式、结构、校验码与行政区划码**，不查询任何官方数据库，不能证明证件或主体真实存在；合成数据仅供测试，不对应真实个人或机构。

## 特性

| 能力 | 包 | 说明 |
| --- | --- | --- |
| `idcard` | `tiancong1930/cnid/idcard` | 18 位身份证、15 位旧证升位、港澳台居民居住证（810000 / 820000 / 830000）；解析生日、性别、顺序码、省市区、周岁；脱敏；可复现的合成号码生成 |
| `uscc` | `tiancong1930/cnid/uscc` | 统一社会信用代码校验（31 字符集 + 加权模 31）、解析登记管理部门 / 机构类别 / 登记机关行政区划 / 主体标识码、GB 11714 组织机构代码校验位检查、脱敏、合成生成 |
| `region` | `tiancong1930/cnid/region` | 截至 2025-12-31 的 GB/T 2260 行政区划表（34 省级 / 333 地级 / 2845 县级，共 3212 行）；代码查询、下级列表、名称/代码前缀检索、层级路径 |
| `cnid` | `tiancong1930/cnid`（根包） | 门面：自动识别有效证件类型、统一解析与统一脱敏 |
| `batch` | `tiancong1930/cnid/batch` | CSV 逐行清洗：保留无效行并附错误原因，输出 CSV 或 JSON Lines，行号与输入一一对应 |
| `civil` / `mask` | `tiancong1930/cnid/civil`、`tiancong1930/cnid/mask` | 共享内核：公历日期（闰年、儒略日换算、UTC+8 的"今天"）与可配置脱敏策略 |

## 安装

```bash
moon add tiancong1930/cnid
```

```moonbit nocheck
///|
import {
  "tiancong1930/cnid",
  "tiancong1930/cnid/idcard",
  "tiancong1930/cnid/uscc",
  "tiancong1930/cnid/region",
}
```

## 快速开始

### 居民身份证

```mbt check
///|
test "README: parse an 18-digit resident ID card" {
  let today = @civil.CivilDate::{ year: 2026, month: 12, day: 21, }
  // 末位小写 x 会被规范化为大写 X
  let card = @idcard.parse_at("11010519491231002x", today)
  assert_eq(card.kind, @idcard.IdCardKind::Resident18)
  assert_eq(card.number, "11010519491231002X")
  assert_eq(card.birth_date.to_string(), "1949-12-31")
  assert_eq(card.sex, @idcard.Sex::Female)
  assert_eq(card.sequence, 2)
  assert_eq(card.region.unwrap().full_name(), "北京市 / 朝阳区")
  assert_eq(card.age_on(today), Some(76))
  // 默认脱敏：保留前 3 后 4
  assert_eq(card.mask(), "110***********002X")
}
```

15 位旧证会自动补 `19` 并计算校验码，解析结果仍为规范的 18 位：

```mbt check
///|
test "README: upgrade a 15-digit legacy ID" {
  let today = @civil.CivilDate::{ year: 2026, month: 12, day: 21, }
  assert_eq(@idcard.upgrade_15("110105491231002"), "11010519491231002X")
  let card = @idcard.parse_at("110105491231002", today)
  assert_eq(card.kind, @idcard.IdCardKind::Resident15)
  assert_eq(card.number, "11010519491231002X")
  assert_eq(
    card.mask(options=@mask.MaskOptions::new(keep_prefix=6, keep_suffix=4)),
    "110105********002X",
  )
}
```

港澳台居民居住证与合成测试号码：

```mbt check
///|
test "README: residence permits and synthetic IDs" {
  let today = @civil.CivilDate::{ year: 2026, month: 12, day: 21, }
  let hk = @idcard.parse_at("810000199001010019", today)
  assert_eq(
    hk.kind,
    @idcard.IdCardKind::ResidencePermit(@idcard.PermitRegion::HongKong),
  )
  assert_eq(hk.province.unwrap().name, "香港特别行政区")
  let tw = @idcard.parse_at("830000199203150013", today)
  assert_eq(
    tw.kind,
    @idcard.IdCardKind::ResidencePermit(@idcard.PermitRegion::Taiwan),
  )
  assert_eq(tw.province, None)

  // 合成号码：rng 可注入（测试里传常量闭包即可完全确定）
  let fake = @idcard.generate(
    "440305",
    @civil.CivilDate::{ year: 1995, month: 8, day: 20, },
    @idcard.Sex::Male,
    fn() { 0UL },
    today~,
  )
  assert_eq(fake.number, "440305199508200013")
  assert_true(@idcard.validate_at(fake.number, today))
}
```

### 统一社会信用代码（GB 32100-2015）

```mbt check
///|
test "README: parse a Unified Social Credit Code" {
  let code = @uscc.parse("91440300708461136t") // 小写字母自动规范化为大写
  assert_eq(code.code, "91440300708461136T")
  assert_eq(code.department, Some("工商"))
  assert_eq(code.category, Some("企业"))
  assert_eq(code.region.unwrap().full_name(), "广东省 / 深圳市")
  assert_eq(code.org_code, "708461136")
  assert_true(code.org_code_valid) // GB 11714 组织机构代码校验位
  assert_eq(code.mask(), "9144**********136T")

  // 国家级登记机关行政区划码 100000，以及合成生成
  let national = @uscc.parse("51100000500000007W")
  assert_eq(national.region_label(), "国家级")
  let fake = @uscc.generate("440300", '9', '1', fn() { 7UL })
  assert_eq(fake.org_code_valid, true)
  assert_true(@uscc.validate(fake.code))
}
```

### 自动识别与统一脱敏（门面）

```mbt check
///|
test "README: identify and mask any supported document" {
  let today = @civil.CivilDate::{ year: 2026, month: 12, day: 21, }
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
    @cnid.identify_at("91440300708461136T", today),
    @cnid.DocumentKind::Uscc,
  )
  assert_eq(
    @cnid.identify_at("91440300708461136A", today),
    @cnid.DocumentKind::Unknown,
  )

  assert_eq(@cnid.mask("11010519491231002X", today~), "110***********002X")
  assert_eq(@cnid.mask("91440300708461136T"), "9144**********136T")
  match @cnid.parse_document_at("91440300708461136T", today) {
    @cnid.Document::Uscc(code) => assert_eq(code.category, Some("企业"))
    _ => fail("expected a Uscc document")
  }
}
```

### 行政区划码

```moonbit nocheck
///|
let region = @region.lookup("440305").unwrap()
// region.name == "南山区"
// region.level == @region.RegionLevel::County
// region.full_name() == "广东省 / 深圳市 / 南山区"

///|
let results = @region.search("南山", limit=5)
```

## 命令行工具

`cmd/main` 是原生 CLI（`moon run cmd/main -- <args>`，或 `moon build cmd/main --target native --release` 后直接运行可执行文件）。

```text
cnid id parse 11010519491231002X
类型: 居民身份证
号码: 11010519491231002X
脱敏: 110***********002X
地址码: 110105（北京市 / 朝阳区）
出生日期: 1949-12-31（76 周岁）
性别: 女
顺序码: 002
校验码: X
```

```text
cnid uscc parse 91440300708461136T
代码: 91440300708461136T
脱敏: 9144**********136T
登记管理部门: 9 - 工商
机构类别: 1 - 企业
登记管理机关行政区划: 440300（广东省 / 深圳市）
主体标识码（组织机构代码）: 708461136（校验位有效）
校验码: T
```

| 命令 | 作用 |
| --- | --- |
| `cnid id validate <号码> [--json]` | 校验身份证 / 居住证，无效时退出码 1 |
| `cnid id parse <号码> [--json]` | 解析号码并输出文本或 JSON |
| `cnid id mask <号码> [--keep-prefix N] [--keep-suffix N] [--mask-char C] [--json]` | 校验后脱敏（默认 3 + 4） |
| `cnid id upgrade <15 位旧证号> [--json]` | 15 位升 18 位 |
| `cnid id generate --region <码> --birth <YYYY-MM-DD> --sex <male\|female\|男\|女> [--count N] [--seed N] [--json]` | 生成合成测试号码 |
| `cnid uscc validate\|parse\|mask <代码>` | 统一社会信用代码校验 / 解析 / 脱敏（默认 4 + 4） |
| `cnid uscc generate --region <码> [--department 9] [--category 1] [--count N] [--seed N] [--json]` | 生成合成 USCC |
| `cnid region get <6 位码> [--json]` | 代码 → 行政区划 |
| `cnid region list [--under <码或前缀>] [--level province\|city\|county] [--json]` | 列出下级行政区划（默认全部省级） |
| `cnid region search <关键词或代码前缀> [--limit N] [--json]` | 名称 / 代码前缀检索 |
| `cnid identify <号码> [--json]` | 自动识别有效证件类型 |
| `cnid batch id\|uscc <file.csv> [--column N] [--no-header] [--json] [脱敏选项]` | CSV 批量清洗 |

更多示例：

```text
$ cnid id generate --region 110105 --birth 1990-01-01 --sex female --count 3 --seed 42
110105199001012024
11010519900101998X
110105199001016949

$ cnid uscc generate --region 440300 --seed 7 --count 2
91440300NKU3B4Y56J
91440300PE3773MQ4D

$ cnid region search 南山
230404  南山区  [县级]  黑龙江省 / 鹤岗市 / 南山区
440305  南山区  [县级]  广东省 / 深圳市 / 南山区

$ cnid identify 91440300708461136T
统一社会信用代码（uscc）
```

CSV 批量清洗（`--json` 输出 JSON Lines；默认输出 CSV）：

```text
$ cnid batch id ids.csv --column 2
line,input,ok,normalized,kind,sex,birth_date,province,region,masked,error
2,11010519491231002X,true,11010519491231002X,resident_18,female,1949-12-31,北京市,北京市 / 朝阳区,110***********002X,
3,110105194912310021,false,,,,,,,,校验码应为 'X'，实际为 '1'
```

退出码：`0` 成功；`1` 校验失败或运行错误；`2` 用法错误。任何命令加 `--help` 都可查看子命令帮助。

## 校验规则与边界约定

**居民身份证 / 港澳台居民居住证**

- 长度：15 或 18（15 位仅限大陆地址码，校验通过后升级为 18 位规范形式）。
- 18 位字符：前 17 位必须是数字，末位为数字或 `x`/`X`（小写会规范化为 `X`）。
- 地址码：必须是有效的省级前缀（11–65，或 81/82/83 对应的居住证）。`810000` / `820000` / `830000` 识别为香港 / 澳门 / 台湾居民居住证；`710000`、`830001` 等不作为居民身份证地址码。
- 完整 6 位地址码未收录（历史撤并代码）但省级前缀有效时，校验通过，`region = None`、`province = Some(...)`。
- 出生日期：必须是公历真实日期，年份 1900–2099，且不晚于参考日期 `today`（默认按 UTC+8 取系统日期）。
- 顺序码：001–999，`000` 无效；奇数男、偶数女。
- 校验码：ISO 7064:1983 MOD 11-2（权重 7 9 10 5 8 4 2 1 6 3 7 9 10 5 8 4 2，余数映射 `10X98765432`）。
- 校验顺序：长度 → 字符 → 地址码 → 出生日期 → 顺序码 → 校验码，抛出第一个失败原因。

**统一社会信用代码**

- 长度 18；字符集为数字与大写字母去掉 `I O Z S V`（共 31 个字符），输入小写会规范化。
- 校验码：前 17 位按字符集序号（0–30）乘以权重 `1 3 9 27 19 26 16 17 20 29 25 13 8 24 10 30 28`，`C = (31 − Σ mod 31) mod 31`。
- 行政区划码：`100000`（国家级）或前两位为有效省级前缀；完整 6 位未收录时 `region = None`，保留 `province`。
- 登记管理部门 / 机构类别查 GB 32100 表 2 / 表 3 解码；表中没有的代码不会导致校验失败，只是解码为 `None`。
- 第 9–17 位主体标识码（组织机构代码）的 GB 11714 校验位**不影响 USCC 校验结果**，通过 `org_code_valid` 单独报告；`generate` 生成的代码两个校验位都有效。

**行政区划码**

- 数据截至 2025-12-31：34 省级 + 333 地级 + 2845 县级 = 3212 行。
- 层级由代码推导：`XX0000` 省级、`XXXX00` 地级、其余县级；直辖市区县与省直辖县级行政区划直接挂在省级下（`parent_code` 为省级代码）。
- 2024–2025 年调整已反映：两江新区 `500157`（2025 新增）、江北区 `500105` / 渝北区 `500112` 已撤销；和康县 `653228`、和安县 `653229`（2024 新增）。

## 数据来源与更新

行政区划表来自 [yescallop/areacodes](https://github.com/yescallop/areacodes)（CC0-1.0）对民政部 / 国家地名信息库 2025 年县以上行政区划代码的整理：

```bash
# 从上游 codes.json 重新提取 2025-12-31 快照（半开区间：start <= 2025 且 (end 为空或 2025 < end)）
python tools/gen_region_data.py extract path/to/codes.json
# 由 tools/data/regions-2025.json 生成 region/region_data.mbt
python tools/gen_region_data.py
```

- 快照：`tools/data/regions-2025.json`
- 生成文件：`region/region_data.mbt`（请勿手改）
- 年均更新流程：替换快照 → 重新生成 → `moon test`（结构不变量测试会校验总数、层级与挂接关系）→ 更新 `region::data_version()`。

## 测试与质量

```bash
moon check --deny-warn
moon fmt --check
moon test --target all          # wasm / wasm-gc / js / native 四个后端
moon coverage analyze           # 可选：查看未覆盖分支
```

- 137 个测试（含文档测试）在四个后端全部通过。
- 覆盖正常路径、全部错误变体、边界日期（闰年、1900/2099、未来日期）、15 位升位往返、历史区划码、非法区域码、校验码单字符篡改、随机种子遍历、CSV 引号 / BOM / CRLF、JSON 输出逐字比对。
- 数据不变量测试：从 34 个省级出发递归遍历，精确校验 34 / 333 / 2845 / 117（省直辖县级）/ 3212 的数量关系。

## 项目结构

```text
cnid/
├── cnid.mbt / cnid_test.mbt    # 根包 cnid：自动识别、统一解析、统一脱敏
├── civil/                      # CivilDate：闰年、儒略日换算、UTC+8 "今天"
├── mask/                       # MaskOptions / MaskError / mask_middle
├── region/                     # GB/T 2260 行政区划码（region_data.mbt 为生成文件）
├── idcard/                     # 居民身份证 / 港澳台居民居住证
├── uscc/                       # 统一社会信用代码 GB 32100-2015
├── batch/                      # CSV 批量清洗与 JSONL/CSV 输出
├── cmd/main/                   # 原生 CLI（参数解析、文本/JSON 输出、文件读取）
├── tools/                      # 行政区划数据快照与生成脚本
└── docs/ARCHITECTURE.md        # 架构设计说明
```

详见 [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)。

## 限制

- 不联网核验真实身份、企业登记状态或行政区划现状；仅按公开标准做离线格式/校验码验证。
- 合成数据由伪随机数生成，仅用于测试、演示与数据脱敏演练。
- GB 32100 的登记管理部门 / 机构类别表来自公开标准文本；标准修订新增的代码会被容忍（解码为 `None`），不影响校验。

## English summary

`cnid` is a pure-MoonBit toolkit for Chinese identity documents: 15/18-digit resident ID cards, Hong Kong/Macau/Taiwan residence permits, Unified Social Credit Codes (GB 32100-2015), and the GB/T 2260 administrative division table (as of 2025-12-31, 3,212 entries). It provides validation, parsing, configurable masking, deterministic synthetic-data generation, a facade for auto-detection, and CSV batch cleaning, plus a native CLI. Core packages are dependency-free and tested on `wasm`, `wasm-gc`, `js` and `native`. Validation is offline and structural only — it does not prove that a document or organization exists.

## License

Apache-2.0. See [LICENSE](LICENSE) and [THIRD_PARTY.md](THIRD_PARTY.md).
