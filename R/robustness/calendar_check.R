# 固定原样本权重的月份构成诊断。以政策组月份构成作为比较对象，不改变原样本估计。
root <- "results/main"
out <- "results/robustness"
dir.create(out,recursive=TRUE,showWarnings=FALSE)
weights <- read.csv(file.path(root,'08_monthly_weights.csv'))
pairs <- read.csv(file.path(root,'02_calendar_pairs.csv'))
panel <- read.csv(file.path(root,'01_panel.csv'))
orig <- read.csv(file.path(root,'03_points.csv'))
mm <- function(d) as.integer(substr(as.character(d),6,7))
tau <- c(.05,.1,.25,.5,.75,.85,.9,.95)
stats <- function(y,w){
 o <- order(y)
 ws <- w[o]/sum(w)
 q <- sapply(tau,function(t)y[o[which(cumsum(ws)>=t)[1]]])
 names(q) <- paste0('P',tau*100)
 c(q,Mean=weighted.mean(y,w),P90_P10=unname(q[7]-q[2]),P75_P25=unname(q[5]-q[3]))
}
shares <- function(x,w) as.numeric(tapply(w,factor(x,levels=1:12),sum,default=0))/sum(w)
v <- list()
P <- list()
J <- list()
for(m in c("baseline","base","outer")){
 ww <- weights[weights$model==m,]
 for(h0 in unique(pairs$h)){
  u <- pairs[pairs$h==h0,]
  stopifnot(identical(u$t,ww$time[u$id]))
  month <- mm(u$outcome_month)
  w <- ww$w[u$id]
  g <- ww$policy[u$id]
  y <- u$real
  # 月份均值仅作回顾性诊断，按当期期限的所有可配对结果月计算。
  centered <- y-ave(y,month,FUN=mean)
  B <- which(g==0)
  b <- stats(y[B],w[B])
  bs <- shares(month[B],w[B])
  stopifnot(all(bs>0))
  for(d in c(1,-1)){
   A <- which(g==d)
   a <- stats(y[A],w[A])
   as0 <- shares(month[A],w[A])
   wref <- w[B]*as0[month[B]]/bs[month[B]]
   stopifnot(max(abs(shares(month[B],wref)-as0))<1e-10)
   equalized <- stats(y[B],wref)
   P[[length(P)+1]] <- data.frame(model=m,h=h0,policy=d,month=1:12,
      policy_count=as.vector(table(factor(month[A],levels=1:12))),
      ref_count=as.vector(table(factor(month[B],levels=1:12))),
      policy_weight=as0,ref_weight=bs,adjusted_ref_weight=shares(month[B],wref))
   delta <- a-b
   k <- subset(orig,model==m & h==h0 & policy==d)
   stopifnot(max(abs(k$theta[match(c(as.character(tau),'Mean'),k$tau)]-delta[1:9]))<1e-10)
   v[[length(v)+1]] <- data.frame(model=m,h=h0,policy=d,measure=names(a),policy_value=a,reference=b,effect=delta,
      matched_ref=equalized,equal_month_mix=a-equalized,
      monthly_demean=stats(centered[A],w[A])-stats(centered[B],w[B]),
      equal_ref_ESS=sum(wref)^2/sum(wref^2),policy_ESS=sum(w[A])^2/sum(w[A]^2),row.names=NULL)
   # 固定权重后删一个政策月或参照月，追踪所有分位距变化。
   loo <- t(vapply(c(A,B),function(i) {
     if (g[i]==0) a-stats(y[setdiff(B,i)],w[setdiff(B,i)]) else stats(y[setdiff(A,i)],w[setdiff(A,i)])-b
   },numeric(length(a))))
   colnames(loo)<-names(a)
   J[[length(J)+1]]<-data.frame(model=m,h=h0,policy=d,omit=u$t[c(A,B)],omit_policy=g[c(A,B)],loo)
  }
 }
}
write.csv(do.call(rbind,v),file.path(out,'calendar.csv'),row.names=FALSE)
write.csv(do.call(rbind,P),file.path(out,'month_weights.csv'),row.names=FALSE)
write.csv(do.call(rbind,J),file.path(out,'influence.csv'),row.names=FALSE)
