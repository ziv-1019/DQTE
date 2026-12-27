# ======================================================================
# 1. Shared model specification (Appendix II)
# ======================================================================

indicators <- c("QD1", "QD2", "CX1", "CX2", "JN1", "JN2", "JG1", "JG2")

model_spec <- '
  # 1.1 Measurement model. The first loading sets each factor scale.
  policy     =~ 1*QD1 + QD2
  innovation =~ 1*CX1 + CX2
  labor      =~ 1*JN1 + JN2
  hightech   =~ 1*JG1 + JG2

  # 1.2 Structural paths. Both mediators enter the outcome regression.
  innovation ~ policy
  labor      ~ policy
  hightech   ~ innovation + labor + policy
'

# ======================================================================
# 2. Data preparation
# ======================================================================

require_package <- function(pkg) {
  if (!requireNamespace(pkg, quietly = TRUE)) {
    stop(sprintf("Install the missing package with install.packages('%s').", pkg),
         call. = FALSE)
  }
}

# 2.1 Check before estimation. Never drop rows or coerce text silently.
check_indicators <- function(x) {
  if (anyDuplicated(names(x))) stop("Duplicate column names.")
  absent <- setdiff(indicators, names(x))
  if (length(absent)) stop("Missing columns: ", paste(absent, collapse = ", "))
  x <- as.data.frame(x)[, indicators, drop = FALSE]
  if (nrow(x) <= length(indicators)) stop("Need more than eight observations.")
  valid <- vapply(x, function(z) is.numeric(z) && all(is.finite(z)) &&
                    sd(z) > 0, logical(1))
  if (!all(valid)) stop("Check numeric values, missing cells or constant columns: ",
                        paste(names(x)[!valid], collapse = ", "))
  if (qr(scale(x))$rank < length(indicators)) stop("Linearly dependent indicators.")
  x
}

# 2.2 The study workbook contains z-scores. Do not standardise it twice.
read_study <- function(path) {
  if (!file.exists(path)) stop("File not found: ", path, ". See data/README.md.")
  x <- switch(tolower(tools::file_ext(path)),
    csv = read.csv(path, check.names = FALSE, fileEncoding = "UTF-8-BOM"),
    xlsx = {
      require_package("readxl")
      readxl::read_excel(path, sheet = 1, .name_repair = "minimal")
    },
    stop("Supply a CSV or XLSX file.")
  )
  x <- check_indicators(x)
  if (nrow(x) != 31) warning("The original study covered 31 regions. Check the row count.")
  if (any(abs(colMeans(x)) > 0.05) || any(abs(vapply(x, sd, numeric(1)) - 1) > 0.05))
    warning("Check scaling. The study used z-scores. Values are used as supplied.")
  x
}

# ======================================================================
# 3. Model fitting and diagnostics
# ======================================================================

# 3.1 Maximum-likelihood comparison added for the R implementation.
fit_sem <- function(x, out) {
  require_package("lavaan")
  suppressPackageStartupMessages(library(lavaan))
  fit <- lavaan::sem(model_spec, data = x, estimator = "ML", meanstructure = TRUE)
  if (!lavaan::lavInspect(fit, "converged")) stop("ML estimation did not converge.")
  if (!isTRUE(lavaan::lavInspect(fit, "post.check")))
    warning("Inadmissible ML solution. Inspect variances and covariance matrices.")
  capture.output(summary(fit, fit.measures = TRUE, standardized = TRUE, ci = TRUE),
                 file = file.path(out, "summary.txt"))
  estimates <- lavaan::parameterEstimates(fit, standardized = TRUE, ci = TRUE)
  paths <- estimates[estimates$op == "~", ]
  write.csv(paths, file.path(out, "paths.csv"), row.names = FALSE)
  print(paths[, c("lhs", "rhs", "est", "se", "ci.lower", "ci.upper")])
  invisible(fit)
}

# 3.2 Bayesian estimation. Specify the prior family and scale for Stan.
# The Gamma prior here is on variances, following the appendix comments.
fit_bsem <- function(x, out) {
  require_package("blavaan")
  suppressPackageStartupMessages(library(blavaan))
  priors <- blavaan::dpriors(target = "stan",
    lambda = "normal(0,10)", beta = "normal(0,10)",
    theta = "gamma(1,0.5)[var]", psi = "gamma(1,0.5)[var]")
  capture.output(print(priors), file = file.path(out, "priors.txt"))
  set.seed(1)
  fit <- blavaan::bsem(model_spec, data = x, target = "stan", dp = priors,
                       meanstructure = TRUE, n.chains = 4, burnin = 2000,
                       sample = 5000, seed = 1)
  capture.output(summary(fit, ci = TRUE), file = file.path(out, "summary.txt"))

  # 3.3 Check chain mixing before interpreting posterior intervals.
  rhat <- blavaan::blavInspect(fit, "rhat")
  neff <- blavaan::blavInspect(fit, "neff")
  capture.output(print(list(Rhat = rhat, effective_sample_size = neff)),
                 file = file.path(out, "diagnostics.txt"))
  if (any(!is.finite(rhat)) || any(rhat > 1.01))
    warning("Check R-hat and sampler warnings before interpreting estimates.")
  print(rhat)
  invisible(fit)
}
