# Minimum Wages and High-Tech Employment in China

[中文说明](README.zh-CN.md) · [Data dictionary](data/README.md) · [Model specification](R/model.R)

How does the intensity of minimum wage policy relate to high-tech employment across Chinese provinces? This Bayesian statistics group project examines two possible channels, investment in innovation and workforce skills, using a 2016 cross-section of 31 provincial-level regions.

The R code fits the same four-factor structural equation model by maximum likelihood and Bayesian estimation. A separate Gibbs sampler illustrates how to estimate the measurement model for a single latent factor.

```mermaid
flowchart LR
    P["Minimum wage policy"] --> I["Innovation investment"]
    P --> S["Workforce skills"]
    I --> H["High-tech employment"]
    S --> H
    P --> H
```

Each factor has two indicators. The arrows represent hypothesised associations. The cross-sectional design does not identify causal effects.

## What the study found

The original maximum-likelihood model fit poorly (CFI 0.627, TLI 0.478). The Bayesian chains mixed poorly for the paths from policy to each proposed mediator (R̂ 2.557 for innovation and 2.530 for skills). These diagnostics leave the direction and magnitude of the associations unresolved.

These diagnostics come from the original course report. The revised R scripts have not been run on the original observations.

## Data and estimation

This repository contains code only. The [input checklist](data/README.md) lists the eight indicators, units and sources. Supply one local file with standardised indicators, either `data/study.csv` or `data/study.xlsx`.

Install the packages needed for the chosen model in R. Use `lavaan` for maximum likelihood, `blavaan` for Bayesian estimation and `readxl` for Excel input.

```r
install.packages(c("lavaan", "blavaan", "readxl"))
```

Run these commands from the repository root. Substitute your own file path if needed.

```sh
Rscript run.R check data/study.csv
Rscript run.R sem data/study.csv
Rscript run.R bsem data/study.csv
```

In RStudio, run `source("run.R")` and then `main(c("sem", "data/study.csv"))`. Replace `sem` with `check` to validate the file or `bsem` for Bayesian estimation.

| Output directory | Contents |
| --- | --- |
| `results/sem/` | Fit indices, estimates and a table of five structural paths |
| `results/bsem/` | Prior settings, posterior summaries, R̂ and effective sample sizes |

Each run records the R session and replaces prior output for the chosen model. Review sampler warnings and convergence diagnostics before interpreting posterior intervals.

## Implementation notes

- [model.R](R/model.R) preserves the report's structural paths and adds an ML comparison in R. The Bayesian model uses four Stan chains, each with 2,000 warm-up iterations and 5,000 retained draws. Free loadings and regression coefficients have normal priors with mean 0 and standard deviation 10. Variances have Gamma priors with shape 1 and rate 0.5. These settings follow the appendix's stated intent. The priors that took effect in the original run could not be verified.
- [gibbs.R](R/gibbs.R) implements the separate single-factor sampler from Appendix I, including the loading and residual variance updates omitted from the listing. It accepts a centred, three-column numeric matrix and runs independently of the provincial model.
- `Rscript tests/check.R` checks the source files and indicator names without requiring a dataset or fitting either model.

