# 主分析：点估计、分块 Bootstrap、区间与诊断。在仓库根目录运行。
source("R/functions.R", encoding = "UTF-8")

# 06 先看原样本的结果 ============================================================

point <- run_once(0L, 0L, keep = TRUE)
print(point$status)
if (any(point$status != "ok")) stop("原样本第一阶段无法完整估计。请查分折、类别或零票。")

## 6.2 为每一个估计值赋予唯一标签，先核对第九个月的例子 -----------------------------
stopifnot(!anyDuplicated(keys), nrow(keys)==length(point$theta), all(is.finite(point$theta)))
est <- data.frame(keys, theta=point$theta)
save_csv(est, "03_points")
print(subset(est, model=="baseline" & h==9 & policy==1 & tau=="0.9"))

# 07 按重复编号执行 Bootstrap ====================================================

## 7.1 并行只改变执行速度。显式导出函数和数据，避免依赖 RStudio 已有对象 ---------------
worker_objects <- c("master_seed","trees","alpha_vote","horizons","taus","panel","n","n_train",
                    "fold","pairs","specs","models","seed_of","reset_rng","draw_blocks",
                    "tail_length","make_draw","train_for_fold","fit_prob","group_stats",
                    "groups","tau_for","make_weights","estimate_model","run_once")
run_boot <- function(L, count, cores) {
  if (cores == 1L) return(lapply(seq_len(count), run_once, L=L))
  cl <- parallel::makeCluster(min(cores, count))
  on.exit(parallel::stopCluster(cl), add=TRUE)
  parallel::clusterExport(cl, worker_objects, envir=environment(run_once))
  parallel::clusterEvalQ(cl, { loadNamespace("randomForest"); NULL })
  # 固定任务编号，结果始终按 b 递增排列。
  parallel::parLapplyLB(cl, seq_len(count), run_once, L=L, chunk.size=4L)
}

## 7.2 每个块长单独保存全部重复，失败也保留。不要只保存显著项 -------------------------
for (L in block_lengths) {
  message("开始重抽样   L = ", L, "    B = ", B, "    并行进程 = ", workers)
  reps <- run_boot(L, B, workers)
  saveRDS(list(keys=keys, point=point$theta, repeats=reps, L=L, B=B,
               trees=trees, seed=master_seed, alpha=alpha_vote),
          file.path(out, paste0("draws_L", L, ".rds")))
}

# 08 从未舍入的重复估计计算区间 ===================================================

## 8.1 逐点 basic Bootstrap 95% 区间。下界减大分位数，上界减小分位数 -----------------
# CI = [2*theta_hat - q*.975, 2*theta_hat - q*.025]。不能先四舍五入再判断含零。
# 低于最低有效率或仅小规模练习时给出 NA，不把无法推断标作“不显著”。
summarise_draws <- function(obj) {
  stopifnot(identical(keys, obj$keys), identical(point$theta, obj$point),
            length(obj$repeats)==B, obj$trees==trees, obj$alpha==alpha_vote, obj$seed==master_seed)
  M <- do.call(cbind, lapply(obj$repeats, function(z) z$theta))
  valid <- rowSums(is.finite(M))
  status <- ifelse(valid < ceiling(min_rate*B), "low_valid_rate","reported")
  if (B < 500L) status[] <- "practice"
  # 原始组不足 10 个月时仅作描述。10 和 95% 都是预先写明的报告选择，不是理论保证。
  group_n <- vapply(seq_len(nrow(keys)), function(i) {
    v <- if (keys$model[i]=="d2_level") panel$D2 else panel$D
    sum(v[seq_len(n-keys$h[i])] == keys$policy[i])
  }, integer(1))
  status[group_n < 10L] <- "sparse_group"
  lower <- upper <- rep(NA_real_, nrow(M))
  for (i in which(status == "reported")) {
    z <- M[i,is.finite(M[i,])]
    q <- quantile(z, c(.975,.025), names=FALSE)
    lower[i] <- 2*obj$point[i] - q[1]
    upper[i] <- 2*obj$point[i] - q[2]
  }
  stopifnot(all(lower <= upper, na.rm=TRUE))
  data.frame(est, L=obj$L, L_holdout=vapply(n-n_train-est$h, tail_length, numeric(1), L=obj$L),
             n_pairs=n-est$h, group_n=group_n, attempted=B, valid=valid, invalid=B-valid,
             status=status, lower95=lower, upper95=upper,
             excludes_zero=lower>0 | upper<0)
}

## 8.2 记录每次哪些森林缺类、多少个原始月份实际类别零票、最大权重多少 ------------------
# 每个状态对应一个森林设定。若某一折没有某类别，整套该设定标记失败，其他设定照算。
# 不同模型可以有不同有效次数，具体到每格看 valid。没有处理组月份时该格也会缺失。
all_ci <- list()
for (L in block_lengths) {
  obj <- readRDS(file.path(out, paste0("draws_L", L, ".rds")))
  all_ci[[as.character(L)]] <- summarise_draws(obj)
  fit_record <- do.call(rbind, lapply(seq_len(B), function(b) {
    a <- obj$repeats[[b]]
    data.frame(b=b, draw_seed=seed_of(L,b,0), forest=names(a$status),
               status=a$status, zero_vote_months=a$zeros, max_ipw=a$maxima)
  }))
  save_csv(fit_record, paste0("04_log_L",L))
  print(with(fit_record, table(forest, status=="ok")))
}
results <- do.call(rbind, all_ci)
save_csv(results, "05_intervals")
print(with(results, table(model, status)))

# 09 权重诊断与独立验算 =========================================================

## 9.1 留下原始票率和加票后概率，分开检查训练期交叉拟合与留出期 ------------------------
prob_tables <- list()
metrics <- list()
for (s in names(specs)) {
  a <- point$fits[[s]]
  actual <- specs[[s]]$y
  prob_tables[[s]] <- do.call(rbind, lapply(colnames(a$prob), function(label) {
    data.frame(forest=s, time=panel$time, fold=fold, observed=as.character(actual),
               label=label, raw_vote_rate=a$raw[,label], probability=a$prob[,label])
  }))
  for (period in c("cross_fit", "holdout")) {
    idx <- if (period=="cross_fit") which(fold!=4) else which(fold==4)
    p <- a$prob[idx,,drop=FALSE]
    truth <- as.integer(actual[idx])
    one_hot <- diag(ncol(p))[truth,,drop=FALSE]
    seen <- p[cbind(seq_along(idx),truth)]
    stopifnot(!anyNA(p), all(is.finite(seen)), all(seen > 0))
    # 多分类 Brier = 每月所有类别预测误差平方和的平均，越低越好。不同类别数不宜直接比较。
    metrics[[length(metrics)+1L]] <- data.frame(
      forest=s, period=period, n=length(idx), min_seen=min(seen),
      zero_seen=sum(a$raw[cbind(idx,truth)]==0),
      brier=mean(rowSums((p-one_hot)^2)), log_loss=mean(-log(seen)))
  }
}
save_csv(do.call(rbind,prob_tables), "06_probabilities")
save_csv(do.call(rbind,metrics), "07_prob_metrics")

## 9.2 有效样本量 ESS = (Σw)^2 / Σ(w^2)，仅反映权重集中，未折算自相关 ---------------
diag_rows <- monthly_rows <- list()
for (name in names(models)) {
  obj <- make_weights(name,point$fits[[models[[name]]]])
  monthly_rows[[name]] <- data.frame(model=name,time=panel$time,policy=obj$d,p=obj$p,w=obj$w)
  for (h in horizons) for (j in c(0, groups(name))) {
    i <- which(obj$d[seq_len(n-h)]==j)
    w <- obj$w[i]
    diag_rows[[length(diag_rows)+1L]] <- data.frame(
      model=name,h=h,policy=j,months=length(i),ESS=sum(w)^2/sum(w^2),
      max_share=max(w)/sum(w),max_month=panel$time[i[which.max(w)]],min_p=min(obj$p[i]))
  }
}
diagnostics <- do.call(rbind,diag_rows)
save_csv(do.call(rbind,monthly_rows), "08_monthly_weights")
save_csv(diagnostics, "09_overlap")
print(subset(diagnostics,model=="baseline" & h==9))

## 9.3 手算一格。分组排序、累加、找第一次达到 90% 的月份，与批量函数核对 -------------
example <- pairs[[which(horizons==9L)]]
example$D <- panel$D[example$id]
example$w <- monthly_rows$baseline$w[example$id]
trace <- do.call(rbind, lapply(c(1,0),function(j) {
  g <- example[example$D==j,]
  g <- g[order(g$real),]
  g$share <- g$w/sum(g$w)
  g$cdf <- cumsum(g$w)/sum(g$w)
  g$hit <- seq_len(nrow(g))==which(g$cdf>=.90)[1]
  g
}))
save_csv(trace, "10_example_h9")
hit <- trace$real[trace$hit]
from_table <- subset(est,model=="baseline" & h==9 & policy==1 & tau=="0.9")$theta
stopifnot(length(hit)==2, length(from_table)==1, abs(hit[1]-hit[2]-from_table)<1e-10)

## 9.4 固定其余权重，依次移除一个处理月，记录分位数差的变化
loo <- list()
for (m in c("baseline","base","outer")) for (k in seq_along(horizons)) for (j in c(-1,1)) {
  x <- pairs[[k]]
  a <- monthly_rows[[m]][x$id,]
  q <- if(j==1) c(.05,.10,.15,.20,.25) else c(.05,.10,.85,.90,.95)
  value <- function(u,d) group_stats(x$real[u],a$policy[u],a$w[u],d,q)[seq_along(q)]
  idx <- which(a$policy==j)
  ref <- value(which(a$policy==0),0)
  full <- value(idx,j)-ref
  for (i in idx) {
    loo[[length(loo)+1]] <- data.frame(model=m,h=horizons[k],policy=j,tau=q,
      omitted_policy_month=x$t[i],theta=full,after=value(setdiff(idx,i),j)-ref)
  }
}
save_csv(do.call(rbind,loo),"11_leave_one")

# 10 复现自检与记录 ==============================================================

## 10.1 重新运行第一次抽样，核对并行结果，检查原始日期与复制行 -------------------------
for (L in block_lengths) {
  saved <- readRDS(file.path(out,paste0("draws_L",L,".rds")))
  replay <- run_once(L,1L)
  stopifnot(identical(replay, saved$repeats[[1]]))
  d1 <- make_draw(L,1L)
  audit <- do.call(rbind,lapply(seq_along(horizons),function(k) {
    id <- d1$ids[[k]]
    p <- pairs[[k]][id,]
    gap <- month_id(p$outcome_month)-month_id(p$t)
    stopifnot(all(gap==horizons[k]), identical(as.integer(p$id),as.integer(id)))
    data.frame(h=horizons[k],order_in_draw=seq_along(id),source_id=id,
               policy_month=p$t,outcome_month=p$outcome_month,actual_gap=gap,fold=fold[id])
  }))
  save_csv(audit,paste0("12_draw1_L",L))
}
log_info <- capture.output({
  print(list(B=B, trees=trees, blocks=block_lengths, master_seed=master_seed, workers=workers,
             alpha_vote=alpha_vote, min_rate=min_rate, cutoff=cut_date))
  print(tools::md5sum(file_in))
  print(sessionInfo())
})
writeLines(enc2utf8(log_info),file.path(out,"session.txt"),useBytes=TRUE)
message("自检通过。结果位于 ",out)
