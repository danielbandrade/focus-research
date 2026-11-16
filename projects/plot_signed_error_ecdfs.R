panel_file <- 'projects/data/ipca_rolling_horizon_comparison_200111_202501.csv'
project_root <- if (file.exists(panel_file)) {
  '.'
} else if (file.exists(sub('^projects/', '', panel_file))) {
  '..'
} else {
  stop('Run from the repository root or projects/.')
}

panel <- read.csv(file.path(project_root, panel_file))
stopifnot(nrow(panel) == 279L)

for (horizon in c(3L, 6L)) {
  error <- panel[[sprintf('error_%dm_pp', horizon)]]
  stopifnot(length(error) == 279L, all(is.finite(error)))
  cdf <- ecdf(error)
  share_at_zero <- cdf(0)

  output <- file.path(project_root, 'projects/figures',
                      sprintf('ipca_rolling_%dm_signed_error_ecdf.png', horizon))
  png(output, width = 1150, height = 720, res = 120)
  par(bg = 'white', mar = c(5, 5, 4, 1))
  plot(cdf, do.points = FALSE, verticals = TRUE,
       col = 'steelblue4', lwd = 2,
       xlab = 'Forecast minus realized IPCA (p.p.)',
       ylab = 'Share of forecast months with error <= x',
       main = sprintf('Empirical CDF of signed %d-month forecast errors', horizon))
  abline(v = 0, col = 'red', lty = 2, lwd = 2)
  abline(h = share_at_zero, col = 'grey45', lty = 3)
  points(0, share_at_zero, pch = 19, col = 'red')
  legend('topleft', sprintf('At zero: %d/%d months (%.1f%%)',
                            sum(error <= 0), length(error), 100 * share_at_zero),
         bty = 'n')
  dev.off()
}
