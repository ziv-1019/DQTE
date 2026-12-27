# Run without a dataset or optional packages from the repository root.
source("run.R")
source("R/gibbs.R")
stopifnot(is.function(fit_sem), is.function(fit_bsem), is.function(sample_factor),
          length(indicators) == 8L, !anyDuplicated(indicators))
for (code in indicators) {
  stopifnot(grepl(code, model_spec, fixed = TRUE),
            any(grepl(code, readLines("data/README.md", encoding = "UTF-8"), fixed = TRUE)))
}
stopifnot(inherits(try(read_study(tempfile()), silent = TRUE), "try-error"))
message("Source files and indicator names checked. No model fitted.")
