# 设定、数据对齐与公共函数。其余脚本通过 source("R/functions.R") 调用。

# 01 运行设定 ==================================================================

## 1.1 可以修改的参数。练习时先把 B 改成 5，测试模式不会报告区间 --------------------
B <- 500L                       # 每个块长尝试次数，不补抽失败样本
trees <- 500L                   # 每个森林的树数，和 B 相互独立
block_lengths <- c(2L,6L,12L)   # 2 为原主块长，6 和 12 作敏感性对照。只跑主结果可填 2L
workers <- max(1L, min(6L, parallel::detectCores() - 1L), na.rm = TRUE)  # 改变核数不改变抽样和种子
master_seed <- 20261223L
alpha_vote <- 1                 # 每个类别加 1 票，避免某类得票为零时出现无限权重
min_rate <- 0.95                # 有效重复不足 95% 时不输出区间，属报告规则
horizons <- seq(3L, 24L, 3L)
grid <- c(.05,.10,.15,.20,.25,.30,.50,.70,.75,.80,.85,.90,.95)
taus <- list(loose = grid, tight = grid)   # 两个政策方向使用同一组分位点
n_stat <- length(grid) + 1L                # 分位点个数加一个均值
cut_date <- as.Date("2023-01-01")
stopifnot(B >= 1, B <= 99999, trees >= 1, alpha_vote >= 0, workers >= 1,
          length(block_lengths) > 0, !anyDuplicated(block_lengths),
          all(block_lengths %in% 1:24), min_rate > 0, min_rate <= 1)
for (pkg in c("readxl","randomForest")) {
  if (!requireNamespace(pkg, quietly = TRUE)) stop("请先安装 ", pkg)
}
file_in <- "data/policy_score.xlsx"
if (!file.exists(file_in)) stop("请把工作目录设为仓库根目录，并按 data/README.md 放置数据")
out <- file.path("results", if (B >= 500L) "main" else "practice")
dir.create(out, recursive = TRUE, showWarnings = FALSE)
save_csv <- function(d, file) {
  write.csv(d, file.path(out, paste0(file, ".csv")), row.names = FALSE, na = "")
}

## 1.2 可复现的随机数。每个任务都有固定编号，与执行顺序无关 -------------------------
# b=0 为原样本，b>=1 为重抽样。不同块长、重复、森林、折使用不同的种子。
# 每次拟合前和抽块前分别设置，改树数或并行调度不会改变抽到的月份。
reset_rng <- function(seed) {
  set.seed(seed, kind = "Mersenne-Twister", normal.kind = "Inversion", sample.kind = "Rejection")
}
seed_of <- function(L, b, slot) {
  seed <- master_seed + 10000000 * L + 100 * b + slot
  stopifnot(is.finite(seed), seed > 0, seed < .Machine$integer.max, slot >= 0, slot < 100)
  as.integer(seed)
}

# 02 月份与信息集 ===============================================================

## 2.1 原表一行一个月。先核验编码和口径，禁止缺月后直接按行号做滞后 -------------------
raw <- as.data.frame(readxl::read_excel(file_in, sheet = "Sheet1"))
raw$time <- as.Date(raw$time)
raw <- raw[order(raw$time), ]
calendar <- seq(as.Date("2008-01-01"), as.Date("2024-12-01"), by = "month")
stopifnot(identical(raw$time, calendar), ncol(raw) == 16L, !anyNA(raw),
          all(raw$D_2 %in% -2:2), all(sign(raw$D_2) == raw$D_t),
          max(abs(raw$real_bank_growth - (raw$nominal - raw$cpi))) < 1e-9,
          max(abs(raw$ind_bank_growth - raw$ind_growth * raw$real_bank_growth / 100)) < 1e-9,
          max(abs(raw$ty_3m_cn - raw$ty_bond_cn + raw$tm_bond_cn)) < 1e-9)
print(table(raw$D_t, raw$D_2))

## 2.2 一次性构造历史信息，不先删行再做 lag -------------------------------------
# 若 t=2008-03，宏观水平取 2 月，差分取 2 月减 1 月，政策滞后取 2 月和 1 月。
# 论文的 t-1 表示统计所属月。实际发布日期、季转月插值和数据修订仍须向源头核实。
r <- seq.int(3L, nrow(raw))
lagged_x <- data.frame(
  D_l1 = factor(raw$D_t[r-1], levels = -1:1),
  D_l2 = factor(raw$D_t[r-2], levels = -1:1),
  ind_l1 = raw$ind_growth[r-1],
  interact_l1 = raw$ind_bank_growth[r-1],
  cpi_l1 = raw$cpi[r-1],
  real_l1 = raw$real_bank_growth[r-1],
  short_diff_l1 = raw$tm_bond_cn[r-1] - raw$tm_bond_cn[r-2],
  house_l1 = raw$house_sale_growth[r-1],
  valuation_l1 = raw$csi_300[r-1],
  reserve_l1 = raw$foreign_reserve[r-1],
  us_diff_l1 = raw$ty_bond_us[r-1] - raw$ty_bond_us[r-2],
  monetary_diff_l1 = raw$monetary_policy[r-1] - raw$monetary_policy[r-2]
)
panel <- data.frame(time = raw$time[r], D = raw$D_t[r], D2 = raw$D_2[r],
                    real = raw$real_bank_growth[r], nominal = raw$nominal[r])
n <- nrow(panel)
n_train <- sum(panel$time < cut_date)
stopifnot(n == 202L, n_train == 178L, n - n_train == 24L, !anyNA(lagged_x))
# 每个日期只属于一折。前 178 月分成连续三段，末 24 月为独立留出段。
fold <- c(as.integer(cut(seq_len(n_train), breaks = 3, labels = FALSE)), rep(4L, n-n_train))
save_csv(data.frame(panel, fold, lagged_x), "01_panel")

## 2.3 同一个政策月可对应八个结果月，全部在原始日历上预先配好 ------------------------
# Y_(t+h) 是第 h 个月的单月增速，不累计。抽块后只能整行索引，禁止在新序列上 lead。
pairs <- lapply(horizons, function(h) {
  i <- seq_len(n - h)
  data.frame(id = i, t = panel$time[i], outcome_month = panel$time[i+h],
             real = panel$real[i+h], nominal = panel$nominal[i+h])
})
month_id <- function(d) as.integer(format(d,"%Y"))*12L + as.integer(format(d,"%m"))
for (k in seq_along(horizons)) {
  p <- pairs[[k]]
  stopifnot(all(month_id(p$outcome_month) - month_id(p$t) == horizons[k]))
}
save_csv(do.call(rbind, Map(function(p,h) data.frame(h=h,p), pairs,horizons)), "02_calendar_pairs")

# 03 抽样设计 ===================================================================

## 3.1 重叠移动块。每次从所有可能的块起点等概率、有放回抽取 -------------------------
draw_blocks <- function(size, L) {
  if (size == 0L) return(integer())
  starts <- sample.int(size - L + 1L, ceiling(size/L), replace = TRUE)
  # 每一列是连续的 L 个原始行号。按列展开后截取前 size 个。
  as.vector(outer(seq_len(L)-1L, starts, "+"))[seq_len(size)]
}

## 3.2 保持 2023 年的切分。训练期和留出期分别抽，不拼接两段来构造结果 ---------------
# h 最大 24，所有训练期政策月均有结果。每次重复只需重拟合一套森林供所有 h 共用。
# 留出段可用 24-h 个月。为避免短段只有一个起点，块长最多为该段长度的一半。
# h=24 无留出政策月。不同 h 共用训练期抽样，区间只作逐点解读。
tail_length <- function(m, L) if (m == 0L) 0L else min(L, max(1L, m %/% 2L))
make_draw <- function(L, b) {
  if (b == 0L) return(list(train = seq_len(n_train), ids = lapply(pairs, function(p) p$id)))
  reset_rng(seed_of(L, b, 0L))
  train <- draw_blocks(n_train, L)
  ids <- lapply(seq_along(horizons), function(k) {
    tail_n <- n - n_train - horizons[k]
    reset_rng(seed_of(L, b, k))
    tail_idx <- draw_blocks(tail_n, tail_length(tail_n, L))
    use <- c(train, n_train + tail_idx)
    stopifnot(length(use) == n - horizons[k], all(use >= 1L), all(use <= nrow(pairs[[k]])))
    use
  })
  list(train = train, ids = ids)
}

# 04 第一阶段 | 分时间段交叉拟合随机森林 =========================================

## 4.1 协变量白名单。更换结果时保持相同的时点、概率、权重和抽样 ----------------------
# full、base、outer 对应论文 full、base、no_monetary。
# 五分类用真实 D2，并将两阶政策滞后也改为五档，不重复删月。
x5 <- lagged_x
x5$D_l1 <- factor(raw$D_2[r-1], levels = -2:2)
x5$D_l2 <- factor(raw$D_2[r-2], levels = -2:2)
d3 <- factor(panel$D, levels = -1:1)
specs <- list(
  full = list(x = lagged_x, y = d3, code = 1L),
  base = list(x = lagged_x[,1:7], y = d3, code = 2L),
  outer = list(x = lagged_x[,1:11], y = d3, code = 3L),
  d2 = list(x = x5, y = factor(panel$D2, levels = -2:2), code = 4L)
)

## 4.2 防止同一原始月份的复制行同时出现在训练和预测中 -------------------------------
# 以原始日期决定折，随后排除验证段前后两个月，避免政策滞后项直接带入验证标签。
# 前三折是回顾性估计，允许用其他时段（包括更晚的训练期月份），并非实时预测。
# 末段仅用 2023 年前的训练样本。随机森林不需要全样本标准化。
train_for_fold <- function(train, f) {
  if (f == 4L) return(train)
  held <- which(fold == f)
  train[train < min(held) - 2L | train > max(held) + 2L]
}

## 4.3 模型公式 D_t ~ X_(t-1) + D_(t-1) + D_(t-2) --------------------------------
fit_prob <- function(spec, draw, L, b) {
  labels <- levels(spec$y)
  K <- length(labels)
  prob <- matrix(NA_real_, n, K, dimnames = list(NULL, labels))
  # 原样本要给全部 24 个留出月份评分，末三个月虽无未来结果，仍可检验分类概率。
  # 重抽样只预测实际配对所涉及的日期，重复日期只算一次概率，第二阶段保留重复次数。
  used <- if (b == 0L) seq_len(n) else unique(unlist(draw$ids, use.names = FALSE))
  for (f in 1:4) {
    test <- used[fold[used] == f]
    if (!length(test)) next
    train <- train_for_fold(draw$train, f)
    stopifnot(!any(test %in% train), all(train <= n_train))
    # 若某类在该折训练中完全消失，无法估计那一类倾向概率。记录原因，禁止补造该类。
    missing <- labels[tabulate(as.integer(spec$y[train]), nbins = K) == 0L]
    if (length(missing)) return(list(error = paste("fold", f, "missing", paste(missing, collapse="/"))))

    reset_rng(seed_of(L, b, spec$code * 10L + f))
    # x 是预测矩阵，y 是政策因子。因子触发分类森林，ntree 指每次拟合的树数。
    # 不额外使用逆频数 classwt，避免将类别平衡目标混入原始概率估计。
    rf <- randomForest::randomForest(x = spec$x[train,,drop=FALSE], y = spec$y[train],
                                     ntree = trees, keep.forest = TRUE)
    # type="vote" 且 norm.votes=FALSE 返回票数。按列名匹配，禁止用政策值直接作列号。
    votes <- predict(rf, newdata = spec$x[test,,drop=FALSE], type = "vote",
                     norm.votes = FALSE)[,labels,drop=FALSE]
    stopifnot(all(rowSums(votes) == trees))
    prob[test,] <- votes / trees
  }
  # 加票平滑 p_j = (votes_j + a)/(trees + K*a)。保留原始票率用于诊断。
  # 这是有限树数的数值处理，不能证明政策组存在充分重叠，也不等同概率校准。
  smooth <- (prob * trees + alpha_vote) / (trees + K * alpha_vote)
  actual <- cbind(used, as.integer(spec$y[used]))
  if (any(smooth[actual] <= 0)) return(list(error = "zero_observed_probability"))
  stopifnot(all(abs(rowSums(smooth[used,,drop=FALSE]) - 1) < 1e-10))
  list(error = NULL, prob = smooth, raw = prob, zeros = sum(prob[actual] == 0),
       max_ipw = max(1/smooth[actual]))
}

# 05 第二阶段 | 逆概率加权的分位数差 =============================================

## 5.1 每个组只使用实际政策的概率，组内重新归一化 -----------------------------------
# F_j(y) = Σ 1(D_t=j) w_t 1(Y_(t+h)≤y) / Σ 1(D_t=j) w_t，w_t = 1/p_j(X_t)。
# Q_j(τ) 取累计权重第一次达到 τ 的结果。最后一个数为均值，不是分位点。
group_stats <- function(y, d, w, j, tau) {
  i <- which(d == j)
  if (!length(i)) return(rep(NA_real_, length(tau)+1L))
  i <- i[order(y[i])]
  Fw <- cumsum(w[i]) / sum(w[i])
  pos <- findInterval(tau, Fw, left.open=TRUE) + 1L
  c(y[i[pos]], sum(w[i]*y[i])/sum(w[i]))
}
stopifnot(isTRUE(all.equal(group_stats(c(1,2,4),rep(1,3),c(1,2,1),1,c(.25,.75,.90)),
                           c(1,2,4,2.25))))

## 5.2 每个规格同时算两个方向，五档模型额外分开算四个强度 ----------------------------
# d2_direction 先在五分类森林输出中合并对应的概率，再对方向估计 IPW。
# d2_level 直接比较 -2、-1、1、2 各自与 0。两类估计回答的问题不同。
models <- list(baseline = "full", nominal = "full", base = "base", outer = "outer",
               d2_direction = "d2", d2_level = "d2")
groups <- function(name) if (name == "d2_level") c(-2,-1,1,2) else c(-1,1)
tau_for <- function(j) if (j < 0) taus$loose else taus$tight
make_weights <- function(name, fit) {
  d <- if (name == "d2_level") panel$D2 else panel$D
  p <- fit$prob
  if (name == "d2_direction") {
    p <- cbind("-1" = p[,"-2"] + p[,"-1"], "0" = p[,"0"], "1" = p[,"1"] + p[,"2"])
  }
  p_seen <- p[cbind(seq_len(n), match(as.character(d), colnames(p)))]
  list(d = d, p = p_seen, w = 1/p_seen)
}
estimate_model <- function(name, fit, draw) {
  directions <- groups(name)
  theta <- numeric(length(horizons)*length(directions)*n_stat)
  if (!is.null(fit$error)) return(rep(NA_real_,length(theta)))
  obj <- make_weights(name, fit)
  outcome <- if (name == "nominal") "nominal" else "real"
  offset <- 0L
  for (k in seq_along(horizons)) {
    id <- draw$ids[[k]]
    y <- pairs[[k]][[outcome]][id]   # 每个 id 指向早已配好的未来结果
    d <- obj$d[id]
    w <- obj$w[id]
    stopifnot(all(is.finite(w)), all(w > 0), !anyNA(y))
    for (j in directions) {
      tau <- tau_for(j)
      # θ_j(h,τ) = Q_j(h,τ) − Q_0(h,τ)。均值差使用相同的权重和对照组。
      theta[offset + seq_len(n_stat)] <- group_stats(y,d,w,j,tau) - group_stats(y,d,w,0,tau)
      offset <- offset + n_stat
    }
  }
  theta
}

## 6.1 原样本与每次重抽样调用完全相同的拟合流程 -------------------------------------
run_once <- function(L, b, keep = FALSE) {
  draw <- make_draw(L, b)
  # 每个重抽样都重新拟合。名义与实际增速共用 full 的森林，五档的两种报告共用 d2。
  fits <- lapply(specs, fit_prob, draw = draw, L = L, b = b)
  theta <- unlist(lapply(names(models), function(name) {
    estimate_model(name, fits[[models[[name]]]], draw)
  }), use.names = FALSE)
  status <- vapply(fits, function(f) if (is.null(f$error)) "ok" else f$error, character(1))
  zeros <- vapply(fits, function(f) if (is.null(f$error)) f$zeros else NA_real_, numeric(1))
  maxima <- vapply(fits, function(f) if (is.null(f$error)) f$max_ipw else NA_real_, numeric(1))
  result <- list(theta=theta, status=status, zeros=zeros, maxima=maxima)
  if (keep) result$fits <- fits
  result
}
## 估计值的标签 ---------------------------------------------------------------
key_rows <- list()
for (name in names(models)) for (h in horizons) for (j in groups(name)) {
  key_rows[[length(key_rows)+1L]] <- data.frame(
    model=name, h=h, policy=j, tau=c(as.character(tau_for(j)), "Mean"))
}
keys <- do.call(rbind, key_rows)

## 7.1 并行只改变执行速度。显式导出函数和数据，避免依赖 RStudio 已有对象 ---------------
worker_objects <- c("master_seed","trees","alpha_vote","horizons","taus","panel","n","n_train",
                    "fold","pairs","specs","models","seed_of","reset_rng","draw_blocks",
                    "tail_length","n_stat","make_draw","train_for_fold","fit_prob","group_stats",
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
