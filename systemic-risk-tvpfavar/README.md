# 全球经济政策不确定性与中国系统性金融风险

两步法 TVP-FAVAR 测度风险因子，区制转换 VAR 考察其与全球经济政策不确定性的关系。本仓库是对原项目的修订版，结果与原报告不同。

## 运行

需要 R 以及 `readxl`、`tseries`、`Rcpp`、`RcppArmadillo`。Windows 另需安装 Rtools。原始数据未公开，请按下表放入 `data/`，再运行 `source("run_all.R", encoding = "UTF-8")`。

| 文件名 | 内容 |
|---|---|
| `indicators.xlsx` | 月度指标 |
| `msvar_inputs.xlsx` | DATE、GEPU、短期跨境资本流动、原风险指数 |
| `fintech_counts.xlsx` | 银行与关键词的年度新闻条数 |
| `bank_assets.xlsx` | 银行总资产 |

## 主要修订

后验均值改为只使用预烧期后的抽样；修正滞后系数矩阵的排列；平稳化变换进入因子提取；加入季节调整和固定随机种子；抽样算法改为模拟平滑；MS-VAR 改为 R 实现。

## 已知局限

部分超参数未充分收敛。政策不确定性的脉冲响应对变量排序和样本敏感。短期跨境资本流动序列有待核对，未用于结论。慢快变量划分为研究者设定。

## 参考

方法参照 Bernanke, Boivin and Eliasz (2005)、Primiceri (2005)、Koop and Korobilis 的公开实现，以及 Durbin and Koopman (2002) 的模拟平滑。
