# Monthly policy and credit data

Save `policy_score.xlsx` in `data/`. Use the worksheet `Sheet1` with exactly 16 columns and 204 complete monthly rows, January 2008 through December 2024. Record each date as the first day of the month.

| Column | Definition |
| --- | --- |
| `time` | Month |
| `D_t` | Policy direction, −1 for easing, 0 for zero net change, 1 for tightening |
| `D_2` | Net policy intensity from −2 to 2, with sign equal to `D_t` |
| `real_bank_growth` | Real bank credit growth, calculated as `nominal - cpi` |
| `nominal` | Nominal bank credit growth |
| `cpi` | Consumer price inflation |
| `ind_growth` | Industrial growth |
| `ind_bank_growth` | Interaction term, `ind_growth * real_bank_growth / 100` |
| `house_sale_growth` | Growth in housing sales |
| `csi_300` | CSI 300 market indicator |
| `tm_bond_cn` | Chinese three-month government bond yield |
| `ty_bond_cn` | Chinese ten-year government bond yield |
| `ty_3m_cn` | Term spread, `ty_bond_cn - tm_bond_cn` |
| `foreign_reserve` | Foreign exchange reserve indicator |
| `ty_bond_us` | US ten-year Treasury yield |
| `monetary_policy` | Monetary policy indicator |

[Data preparation](../R/functions.R) checks the calendar, policy codes and calculated columns before constructing lags. For a policy month in March, the one-month lag uses February and the lagged change uses February minus January.
