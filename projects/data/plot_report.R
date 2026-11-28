# Plot only from the chart tables made by build_report.py.
root <- if (file.exists('projects/research_report/generated/chart_series.csv')) '.' else '..'
generated <- file.path(root, 'projects/research_report/generated')
figures <- file.path(root, 'projects/figures')
series <- read.csv(file.path(generated, 'chart_series.csv'))
disagreement <- read.csv(file.path(generated, 'chart_disagreement.csv'))
naive <- read.csv(file.path(generated, 'naive_inference.csv'))
stopifnot(nrow(series) == 279L * 4L, nrow(disagreement) == 279L)

month_date <- function(x) as.Date(paste0(x, '-01'))
for (h in c(3L, 6L, 12L)) {
  kind <- if (h == 12L) 'published' else 'constructed'
  x <- series[series$horizon_months == h & series$series == kind, ]
  stopifnot(nrow(x) == 279L)
  dates <- month_date(x$forecast_month)
  filename <- function(suffix) file.path(figures, sprintf('ipca_rolling_%dm_%s.png', h, suffix))

  png(filename('forecast_realized_error'), width = 1200, height = 850, res = 130, bg = 'white')
  par(mfrow = c(2, 1), mar = c(3, 5, 3, 1))
  plot(dates, x$forecast_pct, type = 'l', col = '#2264ae', lwd = 1.8,
       ylim = range(c(x$forecast_pct, x$realized_pct)), xlab = '', ylab = 'Cumulative IPCA (%)',
       main = sprintf('%d-month Focus forecast and realized IPCA', h))
  lines(dates, x$realized_pct, col = '#b3262d', lwd = 1.6)
  legend('topright', c('Focus forecast', 'Realized IPCA'), col = c('#2264ae', '#b3262d'),
         lwd = 2, bty = 'n')
  plot(dates, x$signed_error_pp, type = 'l', col = '#303030', lwd = 1.5,
       xlab = 'Forecast month', ylab = 'Forecast error (p.p.)')
  abline(h = 0, col = '#b3262d', lty = 2)
  dev.off()

  png(filename('error_histogram'), width = 1100, height = 700, res = 130, bg = 'white')
  par(mar = c(5, 5, 4, 1))
  hist(x$signed_error_pp, breaks = 'FD', col = '#dce8f2', border = 'white',
       main = sprintf('Signed %d-month forecast errors', h),
       xlab = 'Forecast minus realized IPCA (p.p.)', ylab = 'Forecast months')
  abline(v = mean(x$signed_error_pp), col = '#2264ae', lwd = 2)
  abline(v = mean(x$signed_error_pp) + c(-1, 1) * sd(x$signed_error_pp),
         col = '#b3262d', lty = 2, lwd = 2)
  legend('topright', c('Mean', 'Mean +/- one SD'), col = c('#2264ae', '#b3262d'),
         lty = c(1, 2), lwd = 2, bty = 'n')
  dev.off()

  cdf <- ecdf(x$signed_error_pp)
  share <- cdf(0)
  png(filename('signed_error_ecdf'), width = 1150, height = 720, res = 120, bg = 'white')
  par(mar = c(5, 5, 4, 1))
  plot(cdf, do.points = FALSE, verticals = TRUE, col = '#2264ae', lwd = 2,
       xlab = 'Forecast minus realized IPCA (p.p.)',
       ylab = 'Share of forecast months with error <= x',
       main = sprintf('Empirical CDF of signed %d-month forecast errors', h))
  abline(v = 0, col = '#b3262d', lty = 2, lwd = 2)
  abline(h = share, col = 'grey45', lty = 3)
  points(0, share, pch = 19, col = '#b3262d')
  legend('topleft', sprintf('At zero: %d/%d months (%.1f%%)',
                           sum(x$signed_error_pp <= 0), nrow(x), 100 * share), bty = 'n')
  dev.off()
}

png(file.path(figures, 'ipca_disagreement_vs_error_12m.png'),
    width = 1100, height = 750, res = 130, bg = 'white')
par(mar = c(5, 5, 4, 1))
plot(disagreement$disagreement_pp, disagreement$absolute_error_pp,
     pch = 16, col = adjustcolor('#2264ae', alpha.f = 0.5),
     xlab = 'Published 12-month forecast dispersion (p.p.)',
     ylab = 'Absolute published 12-month error (p.p.)',
     main = 'Focus disagreement and subsequent forecast error')
dev.off()

for (h in c(3L, 6L, 12L)) {
  x <- series$signed_error_pp[series$horizon_months == h & series$series == 'constructed']
  fit <- naive[naive$horizon_months == h, ]
  mu <- mean(x)
  sigma <- sd(x)
  bins <- pretty(range(x), n = 24)
  bar_heights <- hist(x, breaks = bins, plot = FALSE)$density
  png(file.path(figures, sprintf('ipca_naive_error_histogram_%dm.png', h)),
      width = 1200, height = 720, res = 150, bg = 'white')
  par(mar = c(5, 5, 4, 1))
  hist(x, breaks = bins, freq = FALSE, col = '#dce8f2', border = 'white',
       xlim = range(c(bins, fit$individual_low_pp, fit$individual_high_pp)),
       ylim = c(0, 1.18 * max(bar_heights, dnorm(mu, mu, sigma))),
       main = sprintf('%d-month signed forecast errors', h),
       xlab = 'Forecast minus realized IPCA (p.p.)', ylab = 'Density')
  curve(dnorm(x, mean = mu, sd = sigma),
        add = TRUE, col = '#202020', lwd = 2)
  abline(v = c(fit$mean_ci_low_pp, fit$mean_ci_high_pp),
         col = '#2264ae', lty = 2, lwd = 2)
  abline(v = c(fit$individual_low_pp, fit$individual_high_pp),
         col = '#b3262d', lwd = 2)
  rug(x[x < fit$individual_low_pp | x > fit$individual_high_pp],
      col = '#b3262d', lwd = 1.3)
  legend('topleft', c('Normal fit', '95% mean CI', '95% error interval', 'Errors outside interval'),
         col = c('#202020', '#2264ae', '#b3262d', '#b3262d'),
         lty = c(1, 2, 1, 1), lwd = c(2, 2, 2, 1), inset = c(0.07, 0.02), cex = 0.78, bty = 'n')
  dev.off()
}
