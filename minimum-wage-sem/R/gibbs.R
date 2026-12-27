# ======================================================================
# 1. Single-factor measurement model
# ======================================================================

# Supply a centred numeric matrix with three indicators (Appendix I).
# 1.1 Gibbs sampler. Fix lambda_1 = 1 to identify the scale.
# Free loadings ~ N(0,1), psi_j ~ IG(1,1), phi ~ IG(1/2,1/2).
# IG(a,b) means that the reciprocal has Gamma(shape = a, rate = b).
sample_factor <- function(y, iterations = 5000L, warmup = 1000L, seed = 2L) {
  stopifnot(is.matrix(y), ncol(y) == 3L, all(is.finite(y)), nrow(y) > 1L,
            warmup >= 0, iterations > warmup, iterations == as.integer(iterations),
            warmup == as.integer(warmup))
  set.seed(seed)
  n <- nrow(y)
  lambda <- c(1, 0.5, 0.5)
  psi <- rep(1, 3)
  phi <- 1
  draws <- matrix(NA_real_, iterations - warmup, 6,
                  dimnames = list(NULL, c("lambda2", "lambda3", "psi1",
                                          "psi2", "psi3", "phi")))

  for (s in seq_len(iterations)) {
    # (i) Factor scores
    v <- 1 / (1 / phi + sum(lambda^2 / psi))
    mu <- v * drop(y %*% (lambda / psi))
    omega <- rnorm(n, mu, sqrt(v))
    ss <- sum(omega^2)

    # (ii) Free loadings
    # Regress each non-anchor indicator on the sampled scores.
    v <- 1 / (1 + ss / psi[2:3])
    mu <- v * drop(crossprod(omega, y[, 2:3])) / psi[2:3]
    lambda[2:3] <- rnorm(2, mu, sqrt(v))

    # (iii) Indicator residual variances
    rss <- colSums((y - outer(omega, lambda))^2)
    psi <- 1 / rgamma(3, shape = 1 + n / 2, rate = 1 + rss / 2)

    # (iv) Factor variance
    phi <- 1 / rgamma(1, shape = (n + 1) / 2, rate = (ss + 1) / 2)
    if (s > warmup) draws[s - warmup, ] <- c(lambda[2:3], psi, phi)
  }
  draws
}
