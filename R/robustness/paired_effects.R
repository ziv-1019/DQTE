# 同一次重抽样内构造分位距与政策间差异的区间。先运行 R/01_main.R。
home <- "results/main"
target <- "results/robustness"
dir.create(target,recursive=TRUE,showWarnings=FALSE)
calc_metrics <- function(block){
  obj <- readRDS(file.path(home,paste0("draws_L",block,".rds")))
  use <- which(obj$keys$model %in% c("baseline","nominal","base","outer"))
  mat <- cbind(obj$point,do.call(cbind,lapply(obj$repeats,'[[','theta')))
  k <- obj$keys[use,]
  mat <- mat[use,]
  stopifnot(obj$L==block, ncol(mat)==obj$B+1L,all(is.finite(mat)),!anyDuplicated(k))
  v <- list()
  for (m in unique(k$model)) for (h0 in unique(k$h)){
    get <- function(j){
      idx <- which(k$model==m & k$h==h0 & k$policy==j)
      z <- mat[idx,,drop=FALSE]
      rownames(z) <- k$tau[idx]
      z
    }
    t <- get(1)
    e <- get(-1)
    stopifnot(identical(rownames(t),rownames(e)))
    gaps <- function(x){
      rbind(P90_P10=x["0.9",]-x["0.1",],P95_P05=x["0.95",]-x["0.05",],
        P75_P25=x["0.75",]-x["0.25",],P90_P50=x["0.9",]-x["0.5",],P50_P10=x["0.5",]-x["0.1",],
        P90_Mean=x["0.9",]-x["Mean",],P10_Mean=x["0.1",]-x["Mean",])
    }
    z0 <- c("0.05","0.1","0.25","0.5","0.75","0.9","0.95","Mean")
    matlist <- list(tighten=gaps(t),ease=gaps(e),mirror_sum=(t+e)[z0,],tighten_minus_ease=(t-e)[z0,],width_difference=gaps(t)-gaps(e))
    for (nm in names(matlist)) {
      x <- matlist[[nm]]
      bs <- x[,-1,drop=FALSE]
      ci <- t(apply(bs,1,quantile,probs=c(.025,.975),names=FALSE))
      lower <- 2*x[,1]-ci[,2]
      upper <- 2*x[,1]-ci[,1]
      v[[length(v)+1]] <- data.frame(model=m,L=block,h=h0,quantity=nm,measure=rownames(x),effect=x[,1],
        lower=lower,upper=upper,excl0=as.integer(lower>0 | upper<0),percentile_lower=ci[,1],percentile_upper=ci[,2],
        percentile_excl0=as.integer(ci[,1]>0 | ci[,2]<0),boot_median=apply(bs,1,median),
        positive_share=rowMeans(bs>0),row.names=NULL)
    }
  }
  do.call(rbind,v)
}
vv <- do.call(rbind,lapply(c(2,6,12),calc_metrics))
write.csv(vv,file.path(target,"paired.csv"),row.names=FALSE)
stopifnot(!anyNA(vv),!anyDuplicated(vv[,1:5]))
print(dim(vv))
