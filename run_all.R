# 按顺序运行全部分析。工作目录须为仓库根目录。
for (f in c("R/01_main.R", "R/02_check_points.R",
            "R/robustness/paired_effects.R", "R/robustness/individual_intervals.R",
            "R/robustness/calendar_check.R", "R/robustness/refit_leave_one.R")) {
  message("运行 ", f)
  source(f, encoding = "UTF-8")
}
