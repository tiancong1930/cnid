# Changelog

## 0.1.0 (2026-12-21)

首个版本：`cnid` —— 中国证件与主体标识校验解析工具库。

### Added

- `civil`：`CivilDate` 公历日期值对象（闰年、月长、`YYYY-MM-DD` / `YYYYMMDD` 严格解析、Howard Hinnant 历法换算、UTC+8 的 Unix 毫秒转换与 `today_cst()`）。
- `mask`：`MaskOptions` / `MaskError` / `mask_middle`（按 Unicode 字符计数、可配置保留前缀/后缀/掩码字符）。
- `region`：GB/T 2260 行政区划码（截至 2025-12-31，34 省级 / 333 地级 / 2845 县级，共 3212 行）；`lookup`、`exists`、`province_of`、`provinces`、`children`、`cities`、`counties`、`search`、`Region::path`、`Region::full_name`；数据快照 `tools/data/regions-2025.json` 与生成脚本 `tools/gen_region_data.py`。
- `idcard`：18 位居民身份证、15 位旧证升位、港澳台居民居住证（810000 / 820000 / 830000）；`parse` / `parse_at` / `validate` / `validate_at` / `upgrade_15` / `compute_check_digit` / `from_parts` / `from_parts_at` / `generate` / `IdCard::mask` / `age_on` / `is_adult_on`；`IdCardError` 结构化错误与中文 `message()`；`Sex::parse` 等辅助函数。
- `uscc`：GB 32100-2015 统一社会信用代码 `parse` / `validate` / `check_digit` / `complete` / `generate`；GB 32100 表 2 / 表 3 解码（`department_name` / `category_name`）；GB 11714 组织机构代码校验位（`org_check_digit` / `org_code_valid`）；`Uscc::mask`、`Uscc::region_label`。
- 根包 `cnid`：`DocumentKind`、`Document`、`CnidError`；`identify` / `identify_at` / `is_valid` / `is_valid_at` / `parse_document_at` / `parse_document` / `mask`。
- `batch`：CSV 单行解析与格式化、`json_escape`；`clean_idcards` / `clean_usccs`；CSV 与 JSON Lines 输出（`idcard_batch_to_csv`、`idcard_batch_to_jsonl`、`uscc_batch_to_csv`、`uscc_batch_to_jsonl`）。
- `cmd/main`：原生 CLI —— `id`（validate / parse / mask / upgrade / generate）、`uscc`（validate / parse / mask / generate）、`region`（get / list / search）、`batch`、`identify`；`--json` 输出、`--seed` 可复现生成、退出码 0/1/2。
- 文档：`README.md`、`README.mbt.md`（可执行示例）、`docs/ARCHITECTURE.md`、`docs/ACCEPTANCE.md`、`THIRD_PARTY.md`。
- 测试：137 个测试（含文档测试），在 `wasm`、`wasm-gc`、`js`、`native` 四个后端全部通过；CI 配置沿用官方模板（`moon check --deny-warn`、格式检查、四后端 debug/release 测试）。
