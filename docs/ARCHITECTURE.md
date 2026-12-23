# cnid 架构设计

本文档说明 `cnid` 的包边界、依赖方向、领域模型、数据流与关键取舍。目标是让评审与后续维护者能在 10 分钟内理解"为什么这样拆"。

## 1. 设计目标

| 目标 | 落地方式 |
| --- | --- |
| 一套规则，多处复用 | 校验 / 解析 / 脱敏算法只存在于领域包；门面与 CLI 只做编排与展示 |
| 纯函数核心、确定性测试 | `today`、`rng`、`MaskOptions` 全部可注入；系统时钟只在边缘默认值（`today_cst()`、`default_seed()`）出现 |
| 跨后端可运行 | 库包不读文件、不联网、不用 FFI；`wasm` / `wasm-gc` / `js` / `native` 全部跑测试 |
| 可解释的错误 | 每个领域包有自己的 `suberror`，结构化字段 + `message()` 中文说明；门面只做统一包装 |
| 数据可追溯、可年度更新 | 行政区划码由 `tools/gen_region_data.py` 从快照生成，带来源、截止日期与不变量测试 |
| 依赖最小化 | 库包零第三方依赖；仅原生 CLI 为读取 CSV 使用 `moonbitlang/async/fs` |

非目标：不联网核验证件/企业真实性；不做 OCR、人脸、支付、短信；不内置任何真实个人信息。

## 2. 分层与依赖方向

```text
                 ┌──────────────────────────────────────────────┐
                 │                 cmd/main (CLI)                │
                 │  参数解析 · 文本/JSON 展示 · CSV 文件读取       │
                 └───────┬───────────┬──────────┬───────────────┘
                         │           │          │
              ┌──────────▼──┐   ┌────▼─────┐    │
              │    batch    │   │  cnid    │    │  (直接调用领域包)
              │ CSV 逐行清洗 │   │  门面     │    │
              └──┬────┬─────┘   └─┬──────┬─┘    │
                 │    │           │      │      │
        ┌────────▼────▼───────────▼──┐ ┌─▼──────▼─────────┐
        │   idcard  /  uscc          │ │     region       │
        │  证件领域   主体标识领域     │ │  GB/T 2260 表     │
        └───┬───────────┬────────────┘ └──────────────────┘
            │           │   ▲                    ▲
      ┌─────▼───┐  ┌────▼───┴──┐                 │
      │  civil  │  │   mask    │─────────────────┘ (仅被引用，不反向依赖)
      │ 公历日期 │  │ 脱敏策略   │
      └────┬────┘  └───────────┘
           │ @env.now()
     (civil 是唯一读取系统时钟的库包，且只在 today_cst() 中)
```

依赖规则（无环）：

1. `civil`、`mask`、`region` 是叶子包，只依赖标准库（`civil` 额外依赖 `moonbitlang/core/env` 用于取当前时间）。
2. 领域包 `idcard`、`uscc` 只依赖叶子包，互不依赖，也不依赖门面。
3. 门面 `cnid` 只编排 `idcard`、`uscc`、`mask`，不包含校验算法。
4. `batch` 是"数据处理"适配层，依赖领域包；`cmd/main` 是唯一允许做 I/O 与 `exit` 的包。
5. 规则：低层永不 import 高层；若未来新增证件类型（如车牌、护照），新增独立领域包并在门面登记，不修改已有领域包内部。

## 3. 包职责

| 包 | 职责 | 关键类型 / API |
| --- | --- | --- |
| `civil` | 公历日期值对象：闰年、月长、严格解析（`YYYY-MM-DD` / `YYYYMMDD`）、Howard Hinnant 历法算法（`to_days` / `from_days`）、UTC+8 的 Unix 毫秒 → 日期 | `CivilDate`（`Eq`, `Debug`, `Show`, `Compare`）、`today_cst()` |
| `mask` | 通用"保留两端、遮盖中间"策略，按 Unicode 标量计数 | `MaskOptions`、`MaskError`、`mask_middle` |
| `region` | GB/T 2260 行政区划表（3212 行）的只读查询：精确查询、下级枚举、按名称/代码前缀检索、层级路径 | `Region`、`RegionLevel`、`lookup`、`children`、`search`、`Region::path`、`full_name` |
| `idcard` | 居民身份证（18/15 位）与港澳台居民居住证的校验、解析、升位、脱敏、合成生成、周岁计算 | `IdCard`、`IdCardKind`、`Sex`、`PermitRegion`、`IdCardError`、`parse`、`parse_at`、`upgrade_15`、`from_parts`、`generate`、`compute_check_digit` |
| `uscc` | 统一社会信用代码（GB 32100-2015）校验、分字段解析、GB 32100 表 2/3 解码、GB 11714 组织机构代码校验位检查、脱敏、合成生成 | `Uscc`、`UsccError`、`parse`、`validate`、`check_digit`、`complete`、`org_check_digit`、`org_code_valid`、`generate` |
| `cnid`（根包） | 门面：有效号码的类型识别、统一解析（`Document`）、统一脱敏、统一错误 `CnidError` | `DocumentKind`、`Document`、`CnidError`、`identify`、`parse_document`、`mask` |
| `batch` | CSV 单行解析/转义、按列清洗身份证或 USCC、固定表头 CSV 与 JSON Lines 渲染 | `IdCardBatchRow`、`UsccBatchRow`、`clean_idcards`、`clean_usccs`、`*_to_csv`、`*_to_jsonl` |
| `cmd/main` | 原生 CLI：手写参数解析、子命令分发、文本/JSON 输出、退出码约定（0/1/2）、文件读取、xorshift64* PRNG | `cnid id|uscc|region|batch|identify` |

## 4. 领域模型

### 4.1 值对象与不变量

- `CivilDate`、`IdCard`、`Uscc`、`Region` 都是不可变语义的值对象（`#derive(Eq, Debug)`）。
- 构造即校验：`IdCard` 只应通过 `parse` / `parse_at` / `from_parts` / `from_parts_at` / `generate` 获得；`Uscc` 只应通过 `parse` / `complete` / `generate` 获得。字段用 `pub(all)` 暴露以便读取，但文档明确要求经由校验构造函数创建，避免隐藏状态。
- 规范化：`IdCard.number` 与 `Uscc.code` 永远是规范形式（18 位 / 大写）。输入的小写 `x`、小写字母在解析时规范化，下游无需重复处理。
- 15 位旧证：`IdCard.kind == Resident15`，但 `number` 已是升位后的 18 位规范形式；`parse_15_at` 复用 `upgrade_15 → parse_18_at`，保证升位与校验永远同一套逻辑。

### 4.2 错误模型

每个领域一个 `suberror`，字段带标签（`label~ : Type`），调用方可结构化匹配，也可调用 `message()` 输出中文说明：

```text
IdCardError::InvalidLength(actual~, expected~)
IdCardError::InvalidCharacter(index~, ch~)          // index 从 1 开始
IdCardError::InvalidRegionCode(code~)
IdCardError::InvalidBirthDate(text~)
IdCardError::BirthDateInFuture(date~, today~)
IdCardError::InvalidSequence(sequence~)
IdCardError::SequenceSexMismatch(sequence~, sex~)   // 预留给调用方做顺序码/性别一致性检查
IdCardError::ChecksumMismatch(expected~, actual~)
```

- 校验顺序固定并有测试钉住：长度 → 字符 → 地址码 → 出生日期 → 顺序码 → 校验码。
- "兼容历史"与"拒绝非法"分离：省级前缀必须有效；完整 6 位未收录不报错（`region = None`），因此历史撤并区划码仍可解析。`generate` / `from_parts_at` 则更严格：必须使用当前表中存在的完整代码。
- USCC 的"容忍"策略：未知登记管理部门/机构类别不失败（`department/category = None`），只有长度、字符集、行政区划码、校验码才判失败；组织机构代码的 GB 11714 校验位单独报告（`org_code_valid`），因为 GB 32100 的法定校验只定义第 18 位。
- 门面错误 `CnidError = Unrecognized(length~) | Mask(MaskError)`：统一入口只关心"能否识别"与"脱敏选项是否合法"；需要精确原因时直接调用领域包。

### 4.3 确定性边界

- 库函数一律提供纯版本（`*_at`、显式 `rng`、显式 `MaskOptions`）；便捷版本只负责把缺省参数解析为：
  - `today` → `@civil.today_cst()`（UTC+8，由 `@env.now()` 毫秒换算）
  - `rng` → 由调用方传入；CLI 用 `Rng::new(seed)`，未给 `--seed` 时以系统时钟混合种子
- 库内没有全局可变状态；测试不依赖真实时间、网络或随机性。

## 5. 数据层：行政区划码

### 5.1 数据管线

```text
国家地名信息库 / 民政部 2025 年县以上行政区划代码（截至 2025-12-31）
        │  yescallop/areacodes codes.json（CC0-1.0，1981–2025 历史 + 在用区间）
        ▼
tools/gen_region_data.py extract   → tools/data/regions-2025.json（3212 行快照，带元数据）
        ▼
tools/gen_region_data.py           → region/region_data.mbt（生成文件，禁止手改）
        ▼
region 包：region_rows : Array[(String, String)]（按代码升序）
```

- 在用判定采用半开区间：`start <= 2025 && (end is None || 2025 < end)`。上游说明"各年数据截至当年 12 月 31 日"，因此 `end == 2025` 的记录（如江北区、渝北区）不再出现在 2025 年末表内。
- 快照与生成脚本都入库，评审可复现；`region_data.mbt` 头部写明来源、截止日期、行数与重新生成命令。

### 5.2 查询算法与结构

- 只存 `(code, name)` 两列；`Region` 的 `level / province_code / parent_code` 由代码结构**推导**：
  - `XX0000` → 省级；`XXXX00` → 地级；其余 → 县级；
  - 县级：若 `XXXX00` 存在则为其上级（`parent_code = Some(city)`），否则直接挂省级（直辖市区县、省直辖县级行政区划，共 117 个）。
- 精确查询：对有序表做二分查找（`lower_bound` + 字符串逐码元比较，无分配）。
- 下级枚举：利用定长代码的前缀有序性，从 `lower_bound(prefix)` 顺序扫描到前缀不再匹配；省级分支再按 `parent_code == province` 过滤，只返回直接下级。
- `search`：名称子串（`String::contains`）或代码前缀；`path` / `full_name` 由 `parent_code` 向上回溯。
- 关键不变量由测试保证：34 省 / 333 地级 / 2845 县级 / 117 省直辖县级 / 合计 3212，且从 34 个省级递归能恰好覆盖全部行一次。

## 6. 校验算法

### 6.1 居民身份证（GB 11643 / ISO 7064 MOD 11-2）

- 权重：`7 9 10 5 8 4 2 1 6 3 7 9 10 5 8 4 2`；余数 0..10 映射 `10X98765432`（`idcard/checksum.mbt`）。
- 18 位：前 6 位地址码、7–14 位出生日期、15–17 位顺序码、18 位校验码；顺序码奇男偶女，`000` 非法。
- 15 位：地址码 6 + 年（两位）月日 6 + 顺序码 3；升位即在年份前补 `19` 并计算校验码。
- 地址码策略：
  - 大陆 31 个省（11–65）：要求完整 6 位在表中（生成时）/ 省级前缀有效（解析时）；
  - `810000` / `820000` / `830000`：港澳台居民居住证，`kind = ResidencePermit(...)`；
  - `830000` 不属于 GB/T 2260，`province = None`、`region = None`；`810000`/`820000` 命中表中的省级条目；
  - `710000`、`810001`、`830001` 等拒绝为 `InvalidRegionCode`。

### 6.2 统一社会信用代码（GB 32100-2015）

- 31 字符集：`0123456789ABCDEFGHJKLMNPQRTUWXY`（去掉 I、O、Z、S、V）；**字符值 = 在字符集中的序号（0..30）**，例如 `J = 18`、`Y = 30`。
- 校验：`C18 = (31 − Σ(value_i × weight_i) mod 31) mod 31`，权重 `1 3 9 27 19 26 16 17 20 29 25 13 8 24 10 30 28`。
- 主体标识码（组织机构代码）校验位遵循 GB 11714-1997：字母按 `A=10 … Z=35` 取值（与 USCC 字符值不同！`uscc/checksum.mbt` 中单独实现 `org_char_value`），权重 `3 7 9 10 5 8 4 2`，`11 − sum mod 11`：`11→0`、`10→X`。
- 生成：随机取 8 位字母表字符 + 计算 GB 11714 校验位 + 计算 USCC 校验位；默认部门/类别为 `9`（工商）与 `1`（企业），可指定；区域必须为 `100000` 或表中存在的 6 位码。

## 7. 门面设计

- `identify_at`：先尝试身份证/居住证解析（合法才返回对应 `IdCard*` 类型），否则尝试 USCC；都不合法返回 `Unknown`。
- 身份证优先于 USCC：身份证约束更强（地址码 + 日期 + 校验），两者形状重叠概率极低；规则在文档中明确。
- `mask`：按识别出的类别套用各自默认策略（身份证 3+4，USCC 4+4）或统一使用调用方给的 `MaskOptions`；选项错误统一为 `CnidError::Mask`。
- `parse_document` 返回 `Document = IdCard(IdCard) | Uscc(Uscc)`，方便上层模式匹配。

## 8. CLI 设计（`cmd/main`）

- **零框架**：手写 `parse_args`，支持 `--flag value`、`--flag=value`、`--`、`-h/--help`；未知选项/缺值报用法错误（退出码 2）。
- **分层输出**：`format.mbt` 负责文本与 JSON 渲染（JSON 字符串统一走 `@batch.json_string` 转义）；命令实现只调用领域 API。
- **错误到退出码**：`CliError` 包装各领域错误；`main` 统一捕获 → `--json` 时输出 `{"ok":false,"error":...}`，否则 `eprintln`；用法错误 2，其余 1。`validate` / `identify` 失败返回 1 并给出结构化结果。
- **生成**：`Rng` 为 xorshift64*，支持 `--seed` 复现；未指定时用系统时钟混合种子。生成上限 `--count 1000`，避免误用。
- **批量**：`batch id|uscc <file.csv>` 通过 `@fs.read_file(path).text()` 读入，调用 `@batch.clean_*`，按 `--json` 输出 JSONL 或默认 CSV；`--column` 从 1 开始；`--no-header` 把首行当数据。
- 仅 CLI 声明 `supported_targets = "native"`；库包保持全后端。

## 9. 测试策略

| 层级 | 位置 | 关注点 |
| --- | --- | --- |
| 文档测试 | 各包 `///` 注释与 `README.mbt.md` 的 `mbt check` 块 | API 用法示例即测试，保证文档不腐烂 |
| 黑盒单元测试 | `*_test.mbt`（只用公开 API，`@pkg.` 前缀） | 正常路径、全部错误变体、边界值、逐字输出比对 |
| 性质/遍历型测试 | `civil_test`（闰年 366 天往返）、`generate_test`（多种子遍历奇偶与合法性）、`region_test`（全表结构不变量） | 捕捉手写用例覆盖不到的边界 |
| 多后端 | `moon test --target all` | wasm / wasm-gc / js / native 行为一致 |
| 生成门禁 | CI：`moon check --deny-warn`、`moon fmt` 后 `git diff --exit-code`、`moon test --target all`（debug + release） | 接口（`.mbti`）稳定、格式统一、无警告 |

测试编写约定：期望失败用 `try ... catch { ... } noraise { ... }` 并匹配具体 `suberror` 变体；断言用 `assert_eq` / `assert_true`；黑盒测试构造结构体用 `@pkg.Type::{ ... }` 或类型标注。

## 10. 扩展指南

- **新增一种标识（如车牌、护照）**：
  1. 新建领域包（如 `plate/`），只依赖叶子包，定义自己的类型、`suberror`、`parse/validate/mask/generate`；
  2. 在根包 `cnid.mbt` 增加 `DocumentKind` 变体、`Document` 变体与识别/解析分支；
  3. 在 `batch/` 增加对应行类型与清洗函数（或抽公共 CSV 管线）；
  4. 在 `cmd/main/commands.mbt` 增加子命令并更新 `help.mbt`。
- **年度行政区划更新**：更新 `tools/data/regions-*.json` 快照 → 运行生成脚本 → 更新 `region::data_version()` → 跑 `moon test`（不变量测试自动校验挂接与数量）→ 如年度调整涉及 `idcard` 测试向量（例如新增/撤销区县）同步更新测试。
- **新增脱敏策略**：只改 `mask` 包；领域包默认值在各自 `default_mask_options()` 中调整。

## 11. 关键取舍

| 取舍 | 选择 | 理由 |
| --- | --- | --- |
| 结构化错误 vs `Result` 返回值 | 领域 API 用 `raise suberror`；仅测试/批处理内部用临时 `Result` 捕获 | 符合 MoonBit 1.0 习惯（`result_error_return` 警告），调用方不被 `Result` 包裹干扰 |
| 历史区划码 | 解析容忍（省级前缀有效即可），生成严格（必须存在） | 真实旧证件可能含已撤并地址码；合成数据应使用现行代码 |
| 组织机构代码校验位 | 只报告、不判失败 | GB 32100 的法定校验仅是第 18 位；兼容历史/特殊主体 |
| 小写输入 | 规范化而非拒绝 | 便于表单/表格真实数据；输出始终规范大写 |
| 数据 31 字符集字符值 | 0..30 序号（`J=18`） | 与 GB 32100 模 31 公式一致；与 GB 11714 的 `A=10..Z=35` 明确区分并分别实现 |
| JSON 渲染 | 手写模板 + 统一转义 | 输出字段顺序稳定，便于快照测试；避免依赖额外序列化派生 |
| CLI 参数解析 | 手写解析器 | 保持零第三方依赖、行为可测、错误信息中文可控 |
| `today` 默认值 | UTC+8 系统日期；可传 `today` 覆盖 | 业务面向中国大陆；测试完全确定 |
