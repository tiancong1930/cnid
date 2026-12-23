# Third-party data and dependencies / 第三方数据与依赖

`cnid` 自有代码采用 Apache License 2.0（见 `LICENSE`）。以下第三方数据、标准与依赖需要单独说明。

## 1. 行政区划代码数据（`region/region_data.mbt`、`tools/data/regions-2025.json`）

- **原始发布**：中华人民共和国民政部 / 中国·国家地名信息库，《2025 年中华人民共和国县以上行政区划代码》（截至 2025-12-31），
  <https://dmfw.mca.gov.cn/XzqhVersionPublish.html>。行政区划代码是依法公布的公共事实数据（《行政区划代码管理办法》，民政部令第 79 号）。
- **整理来源**：`yescallop/areacodes`，<https://github.com/yescallop/areacodes>，许可证 **CC0 1.0 Universal**（公有领域贡献）。
  本仓库的 `tools/data/regions-2025.json` 是从其 `codes.json` 中按半开区间规则提取的 2025 年末在用快照（3212 行）。
- **使用方式**：`tools/gen_region_data.py` 生成 `region/region_data.mbt`；数据仅包含代码与名称两列事实信息。
- **引用标准**：GB/T 2260《中华人民共和国行政区划代码》。

## 2. 统一社会信用代码规则（`uscc/`）

- **引用标准**：GB 32100-2015《法人和其他组织统一社会信用代码编码规则》（现行强制性国家标准）。
  代码中实现了：
  - 第 18 位校验码公式：31 字符集、权重表、模 31 计算；
  - 表 2「登记管理部门代码」与表 3「机构类别代码」的**事实性代码对照**（`department_name` / `category_name`）。
- **引用标准**：GB 11714-1997《全国组织机构代码编制规则》的校验码算法（权重 3 7 9 10 5 8 4 2，字符值 A=10..Z=35）。
- 本仓库**未复制**任何标准文本；仅实现公开算法与代码对照事实。标准文本版权归国家标准化管理委员会所有。

## 3. 居民身份证规则（`idcard/`）

- **引用标准**：GB 11643《公民身份号码》与 ISO 7064:1983 MOD 11-2 校验算法；15 位旧证升 18 位规则；港澳台居民居住证地址码 810000 / 820000 / 830000 的公开规定。
- 测试用的号码均为公开示例号码或由本仓库算法生成的合成号码；示例企业代码（如 `91440300708461136T`、`91330100716105852F`、`91350100M000100Y43`）为公开工商登记信息中广泛引用的示例，仅用于验证校验算法。

## 4. 工具链与依赖

| 组件 | 版本 | 许可证 | 用途 |
| --- | --- | --- | --- |
| MoonBit 工具链（`moon`） | `0.1.20261207`（构建于 2026-12-07） | 见 MoonBit 官方许可 | 编译、测试、文档 |
| `moonbitlang/core` | 随工具链 | Apache-2.0 | 标准库（`env`、`json`、`string` 等） |
| `moonbitlang/async` | `0.22.11`（缓存版本） | Apache-2.0 | 仅 `cmd/main` 读取 CSV 文件使用 `async/fs` |

## 5. 项目模板

`moon new` 生成的项目模板文件（`AGENTS.md`、`LICENSE`、`.gitignore`、`.github/workflows/stable_check.yml`、`.githooks/`）来自 MoonBit 官方模板（Apache-2.0）。
