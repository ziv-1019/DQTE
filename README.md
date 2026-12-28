# Dynamic quantile treatment effects on credit growth

How does the distribution of real bank credit growth change after China tightens or eases macroprudential policy? This R project compares each policy direction with months of zero net policy change at eight horizons from 3 to 24 months.

## Read an estimate

In the [baseline estimates](results/main/03_points.csv), the 90th percentile of real credit growth nine months after tightening is 0.61 percentage points above the corresponding percentile for zero net change. The [pointwise 95% interval](results/main/05_intervals.csv) with two-month blocks runs from −0.03 to 1.92 percentage points.

Explore the full profile in base R using the included results.

```r
est <- read.csv("results/main/03_points.csv")
q90 <- subset(est, model == "baseline" & policy == 1 & tau == "0.9")
plot(q90$h, q90$theta, type = "b", xlab = "Months after tightening",
     ylab = "90th percentile difference (percentage points)")
abline(h = 0, lty = 2)
```

## Estimation

1. **Align months.** Match each policy month to credit growth in the target month. Two policy lags leave 202 months from March 2008 through December 2024.
2. **Estimate policy probabilities.** Cross-fit random forests over three contiguous time blocks with a two-month buffer. Fit on the first 178 months to score the final 24.
3. **Compare quantiles.** Weight each observation by the inverse probability of its observed policy. Within each group, take the first growth rate where cumulative weight reaches the target quantile. Subtract the corresponding quantile for zero net change.
4. **Estimate uncertainty.** Refit the forests in 500 moving-block bootstrap samples per block length (2, 6 and 12 months). The [interval table](results/main/05_intervals.csv) records valid draws, group sizes and reporting status.

[Weight diagnostics](results/main/09_overlap.csv) · [Independent quantile check](R/02_check_points.R) · [Robustness checks](R/robustness/)

## Run the estimator

Prepare [the monthly workbook](data/README.md), then run from the repository root.

```r
install.packages(c("readxl", "randomForest"))
source("run_all.R", encoding = "UTF-8")
```

For a short run, set `B <- 5L` in [R/functions.R](R/functions.R) and source only [R/01_main.R](R/01_main.R). This writes to `results/practice/` and keeps the full estimates in `results/main/`.
