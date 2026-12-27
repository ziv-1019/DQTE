# Provincial indicators · 省级指标说明

[English overview](../README.md) · [中文说明](../README.zh-CN.md)

Use one row per region and the eight numeric headers below. The original study covered 31 provincial-level regions in China in 2016. The column definitions follow Table 1 of the group report.

| Column | Factor | Indicator | 指标口径 |
| --- | --- | --- | --- |
| QD1 | Policy | Minimum wage relative to average wages in urban units | 省最低工资标准／城镇单位就业人员平均工资 |
| QD2 | Policy | Average annual growth rate of the minimum wage | 最低工资标准年均增长率 |
| CX1 | Innovation | Intramural R&D expenditure as a share of provincial GDP | 全省 R&D 经费内部支出／地区生产总值 |
| CX2 | Innovation | Invention patents granted per 10,000 residents | 每万人发明专利授权量 |
| JN1 | Skills | Share of the population aged six and over with junior college education or above | 大专及以上学历人口／6 岁及以上人口 |
| JN2 | Skills | Vocational skills certificate recipients relative to employment | 获得职业技能鉴定证书人数／全省从业人员总数 |
| JG1 | Employment | High-tech industry R&D personnel in full-time equivalents relative to employment | 高技术产业 R&D 人员全时当量／全省从业人员总数 |
| JG2 | Employment | All R&D personnel in full-time equivalents relative to employment | R&D 人员全时当量／全省从业人员总数 |

## Input requirements · 数据要求

- Supply **one file** in CSV (UTF-8) or XLSX format. For Excel, use the first worksheet. Use the eight codes above as headers in row 1 and one region per row.
- Provide numeric z-scores calculated across regions. The scripts use these values directly and ignore additional columns such as region names. Missing, constant or linearly dependent indicators are rejected.
- 准备一个本地文件即可。原研究为 2016 年中国 31 个省级地区的截面数据，每行一个地区，首行使用表中八个字段名。Excel 只读取第一张工作表。
- 各指标按地区进行标准化后再输入。程序不会重复标准化，可以保留地区名称列。请检查缺失值、常数列及线性相关列。

## Sources by indicator · 原报告列明的数据来源

| 指标 | 来源 |
| --- | --- |
| QD1、JN2 | 《中国劳动年鉴》 |
| QD2 | 各省人社部门最低工资标准调整文件 |
| CX1、JG2 | 《中国科技年鉴》 |
| CX2 | 国家知识产权局省级数据 |
| JN1 | 人口普查 1% 抽样资料 |
| JG1 | 《中国高技术产业统计年鉴》 |

原报告未说明同一省内多档最低工资的取值规则，也未注明 QD2 的年均增长率计算区间。重建指标时应记录这两项口径。

The report does not specify how to select among multiple wage tiers in a province or which years to use for QD2. Record both choices when reconstructing these indicators.

