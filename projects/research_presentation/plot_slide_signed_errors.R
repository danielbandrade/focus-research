# Signed Focus forecast errors at the three cumulative horizons on slide 3.
panel <- read.csv("../../projects/data/ipca_rolling_horizon_comparison_200111_202501.csv")
stopifnot(nrow(panel) == 279L)
dates <- as.Date(paste0(panel$forecast_month, "-01"))
horizons <- c(3L, 6L, 12L)
ticks <- as.Date(paste0(seq(2005L, 2025L, 5L), "-01-01"))

png("figures/ipca_signed_errors_three_horizons.png",
    width = 1440, height = 960, res = 160, pointsize = 16, bg = "white")
oldpar <- par(mfrow = c(3, 1), mar = c(1.3, 5.0, 1.35, 0.45),
              oma = c(2.3, 0.1, 0.1, 0.1), family = "serif", las = 1,
              cex.axis = 0.9)
for (h in horizons) {
  error <- panel[[paste0("error_", h, "m_pp")]]
  stopifnot(length(error) == length(dates), all(is.finite(error)))
  plot(dates, error, type = "n", xaxt = "n", xlab = "", ylab = "p.p.",
       xlim = range(dates), ylim = range(c(0, error)))
  abline(v = ticks, col = "#E8E8E8", lwd = 0.8)
  abline(h = 0, col = "#CC0100", lty = 2, lwd = 1.2)
  lines(dates, error, col = "#171717", lwd = 1.5)
  mtext(sprintf("%d months", h), side = 3, line = 0.15, adj = 0,
        font = 2, cex = 1.0)
  if (h == 12L) axis.Date(1, at = ticks, format = "%Y", las = 1)
}
mtext("Forecast origin", side = 1, outer = TRUE, line = 0.65, cex = 0.95)
par(oldpar)
dev.off()
