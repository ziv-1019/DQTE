# Run from the repository root. With no arguments, show the input requirements.
source("R/model.R")

main <- function(args = character()) {
  if (!length(args)) {
    message("Usage: Rscript run.R <check|sem|bsem> <path.csv|path.xlsx>",
            "\nSupply eight standardised indicators. See data/README.md.")
    return(invisible(NULL))
  }
  if (length(args) != 2L || !args[1] %in% c("check", "sem", "bsem"))
    stop("Usage: Rscript run.R <check|sem|bsem> <path.csv|path.xlsx>", call. = FALSE)

  task <- args[1]
  x <- read_study(args[2])
  message("Read ", nrow(x), " regions and ", ncol(x), " indicators.")
  if (task == "check") return(invisible(NULL))

  require_package(if (task == "sem") "lavaan" else "blavaan")
  out <- file.path("results", task)
  dir.create(out, recursive = TRUE, showWarnings = FALSE)
  if (task == "sem") fit_sem(x, out) else fit_bsem(x, out)
  capture.output(sessionInfo(), file = file.path(out, "session.txt"))
  message("Saved results in ", out)
}

if (sys.nframe() == 0L) main(commandArgs(trailingOnly = TRUE))
