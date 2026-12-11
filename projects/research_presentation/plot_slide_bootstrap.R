# Slide-sized circular block bootstrap distributions for the three Focus horizons.
panel <- read.csv("../../projects/data/ipca_rolling_horizon_comparison_200111_202501.csv")
summary <- read.csv("../../projects/data/ipca_forecast_error_block_bootstrap_summary.csv")
stopifnot(nrow(panel) == 279L)
horizons <- c("3m", "6m", "12m")
lengths <- list("3m" = c(3L, 6L, 9L),
                "6m" = c(6L, 12L, 18L),
                "12m" = c(12L, 18L, 24L))
primary <- c("3m" = 6L, "6m" = 12L, "12m" = 18L)
B <- 10000L

circular_means <- function(x, L, B) {
  n <- length(x)
  blocks <- ceiling(n / L)
  offsets <- rep(0:(L - 1L), times = blocks)
  means <- numeric(B)
  for (b in seq_len(B)) {
    starts <- sample.int(n, size = blocks, replace = TRUE)
    indices <- ((rep(starts, each = L) + offsets - 1L) %% n) + 1L
    means[b] <- mean(x[indices[seq_len(n)]])
  }
  means
}

set.seed(20261209)
draws <- list()
rows <- list()
for (h in horizons) {
  x <- panel[[paste0("error_", h, "_pp")]]
  stopifnot(length(x) == 279L, all(is.finite(x)))
  for (L in lengths[[h]]) {
    means <- circular_means(x, L, B)
    if (L == primary[[h]]) draws[[h]] <- means
  }
  row <- subset(summary, sample == "full" & horizon == h &
                        block_length == primary[[h]])
  stopifnot(nrow(row) == 1L,
            max(abs(unname(quantile(draws[[h]], c(.025, .975))) -
                    c(row$boot_ci_low, row$boot_ci_high))) < 1e-10)
  rows[[h]] <- row
}

png("figures/ipca_bootstrap_three_horizons.png",
    width = 1440, height = 1160, res = 180, pointsize = 16, bg = "white")
oldpar <- par(mfrow = c(3, 1), mar = c(2.3, 2.7, 1.4, 0.6),
              oma = c(2.2, 0, 0.1, 0), family = "serif",
              cex.axis = 1.0)
for (h in horizons) {
  x <- draws[[h]]
  row <- rows[[h]]
  limits <- switch(h,
                   "3m" = c(-0.40, 0.05),
                   "6m" = c(-1.05, 0.15),
                   "12m" = c(-2.75, 0.40))
  hist(x, breaks = 30, freq = FALSE, xlim = limits,
       col = "#E4E4E4", border = "white", axes = FALSE,
       xlab = "", ylab = "", main = "")
  axis(1, cex.axis = 1.15, col.axis = "#333333")
  abline(h = 0, col = "#777777", lwd = 0.8)
  abline(v = 0, col = "#777777", lty = 3, lwd = 1.4)
  abline(v = c(row$boot_ci_low, row$boot_ci_high),
         col = "#CC0100", lty = 2, lwd = 1.5)
  abline(v = row$sample_mean, col = "#CC0100", lwd = 2.5)
  usr <- par("usr")
  text(usr[1] + 0.025 * diff(usr[1:2]), usr[4] * 0.88,
       sprintf("%s months", sub("m", "", h)), adj = c(0, 0.5),
       font = 2, cex = 1.35, col = "#171717")
}
mtext("Mean signed error (percentage points)", side = 1,
      outer = TRUE, line = 0.75, cex = 1.2)
par(oldpar)
dev.off()
