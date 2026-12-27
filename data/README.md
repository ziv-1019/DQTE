# 数据

原始数据未随仓库公开。运行前请把 `policy_score.xlsx` 放在本目录，使用工作表 `Sheet1`，每行一个月，范围为 2008-01 至 2024-12。

| 变量 | 含义 |
|---|---|
| `time` | 月份 |
| `D_t` | 政策方向：1 紧缩，0 不变，−1 宽松 |
| `D_2` | 五档政策强度，−2 至 2 |
| `real_bank_growth` | 实际信贷增速，等于 `nominal - cpi` |
| `nominal` | 名义信贷增速 |
| `cpi` | CPI 增速 |
| `ind_growth` | 工业增长指标 |
| `ind_bank_growth` | `ind_growth * real_bank_growth / 100` |
| `house_sale_growth` | 房屋销售增速 |
| `csi_300` | 沪深 300 相关指标，口径待核实 |
| `tm_bond_cn`、`ty_bond_cn` | 中国两个期限的国债收益率，具体期限待核实 |
| `ty_3m_cn` | 等于 `ty_bond_cn - tm_bond_cn` |
| `foreign_reserve` | 外汇储备指标 |
| `ty_bond_us` | 美国国债收益率 |
| `monetary_policy` | 货币政策指标 |

数据来源与单位：待补充。
