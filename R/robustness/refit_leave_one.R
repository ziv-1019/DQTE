# 删除单个政策月作为观测行之后，重新拟合倾向得分并重算各期限的效应
# 滞后信息、未来结果和日历保持原始记录。该诊断不构造另一条历史路径。
source("R/functions.R", encoding="UTF-8")
dir.create("results/robustness",recursive=TRUE,showWarnings=FALSE)
# 只复算三档政策的模型
specs <- specs[c("full","base","outer")]
models <- models[c("baseline","nominal","base","outer")]
keys <- keys[keys$model %in% names(models),]
point <- run_once(0L,0L)
refit_one <- function(i){
  draw <- make_draw(0L,0L)
  if (i>0L){
    draw$train <- setdiff(draw$train,i)
    draw$ids <- lapply(draw$ids,function(z)setdiff(z,i))
  }
  fits <- lapply(specs,fit_prob,draw=draw,L=0L,b=0L)
  stopifnot(all(vapply(fits,function(u)is.null(u$error),logical(1))))
  unlist(lapply(names(models),function(name) estimate_model(name, fits[[models[[name]]]],draw)),use.names=FALSE)
}
stopifnot(identical(refit_one(0L),point$theta))
calc <- function() {
 cl <- parallel::makeCluster(workers)
 on.exit(parallel::stopCluster(cl))
 parallel::clusterExport(cl,c(worker_objects,'refit_one'),envir=.GlobalEnv)
 parallel::clusterEvalQ(cl, {loadNamespace("randomForest");NULL})
 parallel::parLapplyLB(cl,seq_len(n-3L),refit_one,chunk.size=3L)
}
all <- do.call(cbind,calc())
stopifnot(all(is.finite(all)))
v<-list()
for (m in c('baseline','outer','base')) for(j in c(-1,1)) for(h0 in horizons){
 k <- which(keys$model==m & keys$policy==j & keys$h==h0)
 i <- which(seq_len(n)<=n-h0)
 vv <- t(all[k,i,drop=FALSE])
 colnames(vv)<-ifelse(keys$tau[k]=='Mean','Mean',paste0("P",100*as.numeric(ifelse(keys$tau[k]=='Mean',NA_character_,keys$tau[k]))))
 v[[length(v)+1]]<-data.frame(model=m,policy=j,h=h0,omitted=panel$time[i],omit_policy=panel$D[i],vv,P90_P10=vv[,"P90"]-vv[,"P10"])
}
write.csv(do.call(rbind,v),'results/robustness/leave_one_refit.csv',row.names=FALSE)
message('DONE')
