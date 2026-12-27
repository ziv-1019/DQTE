# 单项效应的 basic 与 percentile 区间对照。先运行 R/01_main.R。
dir.create("results/robustness",recursive=TRUE,showWarnings=FALSE)
for(L in c(2,6,12)){
 z <- readRDS(sprintf("results/main/draws_L%d.rds",L))
 use <- which(z$keys$model %in% c("baseline","nominal","base","outer"))
 k <- z$keys[use,]
 m <- sapply(z$repeats,"[[","theta")[use,]
 ci <- t(apply(m,1,quantile,c(.025,.975)))
 k$effect <- z$point[use]
 k$L <- L
 k$pl <- ci[,1]
 k$pu <- ci[,2]
 k$bl <- 2*k$effect-k$pu
 k$bu <- 2*k$effect-k$pl
 k$neg <- rowMeans(m<0)
 k$med <- apply(m,1,median)
 write.csv(k,sprintf("results/robustness/individual%d.csv",L),row.names=FALSE)
}
