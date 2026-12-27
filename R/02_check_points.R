# 独立验算。需在运行过 R/01_main.R 的同一会话中执行。
# 本文件不拟合新森林，也不改变主结果。只对照点估计，不能用来替换区间。
if (!exists("point") || !exists("estimate_model") || !exists("keys")) {
  stop("先在同一会话运行 R/01_main.R。")
}

# 01 从定义重新计算加权分位数 ===================================================

## 1.1 不用主脚本的 findInterval。对每个候选增速，直接算小于等于它的权重份额 --------
manual_group <- function(y, d, w, j, tau) {
  i <- which(d == j)
  grid <- sort(unique(y[i]))
  cdf <- vapply(grid, function(y0) sum(w[i[y[i] <= y0]]) / sum(w[i]), numeric(1))
  q <- vapply(tau, function(u) grid[which(cdf >= u)[1]], numeric(1))
  c(q, weighted.mean(y[i], w[i]))
}

## 1.2 未来结果直接按原面板的 t+h 取，逐格对照主脚本 --------------------------------
check_points <- function() {
  for (nm in names(models)) {
    z <- make_weights(nm,point$fits[[models[[nm]]]])
    if (nm=="nominal") stopifnot(identical(z$w,make_weights("baseline",point$fits$full)$w))
    for (h in horizons) {
      ids <- seq_len(n-h)
      outcome <- if (nm=="nominal") "nominal" else "real"
      y <- panel[[outcome]][ids+h]
      for (j in groups(nm)) {
        treated <- manual_group(y,z$d[ids],z$w[ids],j,tau_for(j))
        control <- manual_group(y,z$d[ids],z$w[ids],0,tau_for(j))
        reported <- est$theta[est$model==nm & est$h==h & est$policy==j]
        stopifnot(length(reported)==n_stat, max(abs(treated-control-reported))<1e-9)
      }
    }
  }
  message("逐格验证通过，共 ",nrow(est)," 个点估计。")
}
check_points()

# 02 检查加票平滑会怎样影响估计 =================================================

## 2.1 固定树和原始票数，只换加票常数。某组概率为零时不强行求逆 ---------------------
smooth_check <- function(a) {
  draw <- make_draw(0L,0L)
  rows <- list()
  for (nm in names(models)) {
    fit <- point$fits[[models[[nm]]]]
    K <- ncol(fit$raw)
    fit$prob <- (fit$raw*trees+a)/(trees+K*a)
    z <- make_weights(nm,fit)
    # 仅检查可能进入任一期估计的政策月。若有实际类别零票，该设定整组标记缺失。
    used <- seq_len(n-min(horizons))
    ok <- all(z$p[used]>0)
    tab <- est[est$model==nm,]
    tab$added_votes <- a
    tab$min_p <- min(z$p[used])
    tab$theta_alternative <- if (ok) estimate_model(nm,fit,draw) else NA_real_
    tab$difference <- tab$theta_alternative-tab$theta
    rows[[nm]] <- tab
  }
  do.call(rbind,rows)
}
vote_grid <- sort(unique(c(0,0.5,1,2,alpha_vote)))
smoothing <- do.call(rbind,lapply(vote_grid,smooth_check))
stopifnot(max(abs(smoothing$difference[smoothing$added_votes==alpha_vote])) < 1e-9)
save_csv(smoothing,"13_smoothing_points")
print(subset(smoothing, model=="baseline" & h==9 & policy==1 & tau=="0.9"))

# 03 重建所有抽样索引，不用重新训练森林 ==========================================

## 3.1 按种子恢复每次块抽样，核对日历间隔、切分和每折的重复月份 ----------------------
audit_dates <- function() {
  gap <- lapply(pairs,function(p) month_id(p$outcome_month)-month_id(p$t))
  count <- 0
  for (L in block_lengths) for (b in seq_len(B)) {
    draw <- make_draw(L,b)
    for (f in 1:4) {
      train <- train_for_fold(draw$train,f)
      stopifnot(!any(fold[train]==f),all(train<=n_train))
    }
    for (k in seq_along(horizons)) {
      id <- draw$ids[[k]]
      stopifnot(all(gap[[k]][id]==horizons[k]),all(id[seq_len(n_train)]==draw$train))
      count <- count + length(id)
    }
  }
  message("日期检查通过，共 ",count," 对。")
}
audit_dates()
