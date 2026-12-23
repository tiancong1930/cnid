# 验收说明（Reproducible Demo）

本文件给出可复现的运行步骤、功能清单、测试数据与质量证据，便于评审在数分钟内完成验证。

## 1. 项目信息

| 项 | 内容 |
| --- | --- |
| 项目名 | `cnid` |
| MoonBit 模块 | `tiancong1930/cnid`（`moon.mod`） |
| 仓库结构 | 根包 `cnid`（门面）+ `civil` / `mask` / `region` / `idcard` / `uscc` / `batch` 库包 + `cmd/main` 原生 CLI |
| 主要语言 | MoonBit（MoonBit 1.0 RC2 语法：`moon.mod` / `moon.pkg` 新格式，`moon 0.1.20261207` 验证） |
| 许可证 | Apache-2.0（数据来源与第三方见 `THIRD_PARTY.md`） |
| 第三方依赖 | 仅 CLI 使用 `moonbitlang/async/fs` 读取 CSV；所有库包零第三方依赖 |
| 运行后端 | 库：`wasm` / `wasm-gc` / `js` / `native`；CLI：`native` |

## 2. 环境与基础验证

```bash
moon version --all
moon check --deny-warn
moon fmt --check
moon test --target all
```

已验证结果（2026-12-21，Windows x64，`moon 0.1.20261207`）：

- `moon check --deny-warn`：0 错误 0 警告。
- `moon fmt` 后工作区无差异。
- `moon test --target all`：**137 个测试全部通过**，四个后端一致：

```text
Total tests: 137, passed: 137, failed: 0. [wasm]
Total tests: 137, passed: 137, failed: 0. [wasm-gc]
Total tests: 137, passed: 137, failed: 0. [js]
Total tests: 137, passed: 137, failed: 0. [native]
```

## 3. CLI 构建与演示

```bash
moon build cmd/main --target native --release
# 可执行文件：_build/native/release/build/cmd/main/main.exe（Windows）
# 也可直接用：moon run cmd/main -- <args>
```

### 3.1 居民身份证：解析、脱敏、升位、校验

```text
$ cnid id parse 11010519491231002X
类型: 居民身份证
号码: 11010519491231002X
脱敏: 110***********002X
地址码: 110105（北京市 / 朝阳区）
出生日期: 1949-12-31（76 周岁）
性别: 女
顺序码: 002
校验码: X

$ cnid id upgrade 440305950820123
440305199508201235

$ cnid id mask 11010519491231002X --keep-prefix 6 --keep-suffix 4
110105********002X

$ cnid id validate 110105194912310021 --json
{
  "valid": false,
  "kind": "unknown",
  "error": "校验码应为 'X'，实际为 '1'"
}
# 退出码 1
```

`--json` 解析输出包含 `kind / number / address_code / province / region / birth_date / age / sex / sequence / check_digit / masked` 等字段（见 `cnid id parse 11010519491231002X --json`）。

### 3.2 合成测试数据（可复现）

```text
$ cnid id generate --region 110105 --birth 1990-01-01 --sex female --count 3 --seed 42
110105199001012024
11010519900101998X
110105199001016949

$ cnid uscc generate --region 440300 --seed 7 --count 2
91440300NKU3B4Y56J
91440300PE3773MQ4D
```

同 `--seed` 输出完全一致；生成结果均通过对应 `parse` 校验（含组织机构代码 GB 11714 校验位）。

### 3.3 统一社会信用代码

```text
$ cnid uscc parse 91440300708461136T
代码: 91440300708461136T
脱敏: 9144**********136T
登记管理部门: 9 - 工商
机构类别: 1 - 企业
登记管理机关行政区划: 440300（广东省 / 深圳市）
主体标识码（组织机构代码）: 708461136（校验位有效）
校验码: T

$ cnid uscc parse 51100000500000007W --json
{
  "code": "51100000500000007W",
  "department_code": "5",
  "department": "民政",
  "category_code": "1",
  "category": "社会团体",
  "region_code": "100000",
  "region": "国家级",
  "province": null,
  "org_code": "500000007",
  "org_code_valid": true,
  "check_digit": "W",
  "masked": "5110**********007W"
}
```

### 3.4 行政区划码

```text
$ cnid region get 440305
代码: 440305
名称: 南山区
层级: 县级
全称: 广东省 / 深圳市 / 南山区
所属省级: 440000
上级代码: 440300

$ cnid region search 南山
230404  南山区  [县级]  黑龙江省 / 鹤岗市 / 南山区
440305  南山区  [县级]  广东省 / 深圳市 / 南山区

$ cnid region list --under 44 --level city
440100  广州市  [地级]  广东省 / 广州市
440200  韶关市  [地级]  广东省 / 韶关市
...（共 21 个地级市）

$ cnid region get 500157
代码: 500157
名称: 两江新区
层级: 县级
全称: 重庆市 / 两江新区
所属省级: 500000
上级代码: 500000
```

### 3.5 自动识别

```text
$ cnid identify 91440300708461136T
统一社会信用代码（uscc）

$ cnid identify 110105491231002 --json
{
  "kind": "id_card_15",
  "label": "旧版居民身份证（15 位）",
  "valid": true
}

$ cnid identify bad
未知：不是有效的居民身份证号、港澳台居民居住证号或统一社会信用代码
# 退出码 1
```

### 3.6 CSV 批量清洗（仓库自带样例 `examples/sample.csv`）

```text
$ cnid batch id examples/sample.csv --column 2
line,input,ok,normalized,kind,sex,birth_date,province,region,masked,error
2,11010519491231002X,true,11010519491231002X,resident_18,female,1949-12-31,北京市,北京市 / 朝阳区,110***********002X,
3,110105491231002,true,11010519491231002X,resident_15,female,1949-12-31,北京市,北京市 / 朝阳区,110***********002X,
4,110105194912310021,false,,,,,,,,校验码应为 'X'，实际为 '1'
5,440305199508201235,true,440305199508201235,resident_18,male,1995-08-20,广东省,广东省 / 深圳市 / 南山区,440***********1235,

$ cnid batch uscc examples/sample.csv --column 3
line,input,ok,normalized,department,category,region,org_code_valid,masked,error
2,91440300708461136T,true,91440300708461136T,工商,企业,广东省 / 深圳市,true,9144**********136T,
3,91350100M000100Y43,true,91350100M000100Y43,工商,企业,福建省 / 福州市,true,9135**********0Y43,
4,91350100M000100Y44,false,,,,,false,,校验码应为 '3'，实际为 '4'
5,91350100m000100y43,true,91350100M000100Y43,工商,企业,福建省 / 福州市,true,9135**********0Y43,
```

`--json` 时输出等价的 JSON Lines（逐字断言见 `batch/batch_test.mbt`）。`--no-header` 可把首行当数据；`--column` 从 1 开始；空行跳过；无效行保留并附 `error`。

## 4. 功能对照表

| 需求 | 实现位置 | 验证方式 |
| --- | --- | --- |
| 18 位居民身份证校验与解析 | `idcard/idcard.mbt`、`checksum.mbt` | `idcard_test.mbt`（正常/全部错误变体/边界） |
| 15 位旧证升位 | `idcard/checksum.mbt::upgrade_15` | `generate_test.mbt`、`idcard_test.mbt` |
| 港澳台居民居住证（810000/820000/830000） | `idcard/idcard.mbt::parse_18_at` | `idcard_test.mbt`、`cnid_test.mbt` |
| 历史区划码兼容（省级有效、区县未收录） | `idcard/idcard.mbt` | `idcard_test.mbt`（`110199…`） |
| 脱敏（可配置策略，按 Unicode 字符计数） | `mask/mask.mbt`、各包 `mask.mbt`、门面 `mask` | `mask_test.mbt`、`idcard/generate_test.mbt`、`uscc_test.mbt`、`cnid_test.mbt` |
| 合成号码生成（可注入 RNG、可复现） | `idcard/generate.mbt`、`uscc/generate.mbt` | `generate_test.mbt`、`uscc_test.mbt`、CLI `--seed` 演示 |
| USCC 校验与分字段解析（GB 32100 表 2/3） | `uscc/uscc.mbt`、`checksum.mbt` | `uscc_test.mbt`（含 100000 国家级、未知部门、小写、退役区划） |
| 组织机构代码 GB 11714 校验位 | `uscc/checksum.mbt::org_check_digit` | `uscc_test.mbt`（有效/无效分别覆盖） |
| 行政区划表 2025-12-31（3212 行） | `region/region.mbt`、`region_data.mbt` | `region_test.mbt`（含 2024/2025 变更与全表不变量） |
| 自动识别 / 统一解析 / 统一脱敏 | `cnid.mbt` | `cnid_test.mbt`、`README.mbt.md` |
| CSV 批量清洗（CSV / JSONL 输出） | `batch/batch.mbt`、`csv.mbt` | `batch_test.mbt`、CLI 演示 |
| 原生 CLI（id/uscc/region/batch/identify） | `cmd/main/*.mbt` | 本文档第 3 节演示 + 手工冒烟 |
| 文档可执行 | `README.mbt.md`、各包 `///` 文档注释 | `moon test`（文档测试计入 137 个） |

## 5. 测试数据说明

- 正常样例：
  - 身份证：`11010519491231002X`（公开教学示例）、`440305199508201235`（本仓库算法合成）、`110105491231002`（15 位旧证，升位后同上）、`810000199001010019` / `820000198501010020` / `830000199203150013`（居住证，合成）。
  - USCC：`91440300708461136T`、`91330100716105852F`、`91350100M000100Y43`（公开常见示例）；`51100000500000007W`、`1110000040000000XR`、`93350100M000100Y4W`、`91500105M000100Y44` 等为按标准公式构造的测试向量。
- 所有合成号码仅用于测试，不对应真实个人；示例企业代码仅用于验证算法，不代表任何当前登记状态。
- 测试数据来源与许可见 `THIRD_PARTY.md`。

## 6. 质量与可维护性证据

- **测试规模**：137 个测试（含文档测试）；`idcard` 33、`uscc` 27、`region` 23、`civil` 15、`batch` 14、根包 16（含 README）、`mask` 9。
- **错误路径**：每个 `suberror` 变体都有独立断言；`catch` 分支穷举变体，避免漏测。
- **性质型测试**：闰年 366 天逐日往返；64 组种子生成遍历；行政区划全表递归不变量（34/333/2845/117/3212）。
- **多后端一致**：`wasm` / `wasm-gc` / `js` / `native` 全部通过；库包不依赖平台特定 API。
- **接口稳定**：`moon info` 生成 `pkg.generated.mbti` 并入库，CI 中 `moon fmt` 后检查 `git diff --exit-code`。
- **文档同步**：README 与 API 文档中的示例均为 `mbt check` 文档测试，改坏实现会直接导致测试失败。

## 7. AI 使用与可解释性

- 本项目的架构、包边界、错误模型、数据管线、校验顺序与测试向量均记录在 `docs/ARCHITECTURE.md`，核心取舍有明确理由（见其第 11 节）。
- 所有实现遵循公开标准：GB 11643 / ISO 7064 MOD 11-2（身份证校验码）、GB 32100-2015（USCC 字符集 / 权重 / 表 2 / 表 3）、GB 11714-1997（组织机构代码校验位）、GB/T 2260（行政区划代码）。
- 代码组织遵循 MoonBit 1.0 约定：`///|` 块、`moon.mod` / `moon.pkg` 新格式、`raise suberror` 类型化错误、`#derive(Eq, Debug)`、包级黑盒测试与 `mbt check` 文档测试；使用 `moon ide doc` 核对标准库 API、`moon check --deny-warn` / `moon fmt` / `moon test --target all` 验证。
- 第三方代码：无移植代码；行政区划数据与标准对照表来源、许可证和提取规则见 `THIRD_PARTY.md` 与 `tools/gen_region_data.py`。

## 8. 已知限制

- 仅离线验证格式与校验码，不联网核验真实身份、企业登记或行政区划现状。
- 行政区划冻结为 2025-12-31；2026 年新设区划需按 `docs/ARCHITECTURE.md` 第 10 节更新数据快照并重新生成。
- 15 位旧证解析按 `19YY` 补全；不对已撤销旧地址码做新旧代码映射（只保留省级归属与 `region = None`）。
- USCC 的未知部门/类别不报错（`None`），如需严格限定可在上层用 `department.is_none()` 判断。
- 合成数据使用伪随机 xorshift64*，不适用于任何安全或密码学用途。
