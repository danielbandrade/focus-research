# Signed Focus forecast errors at the three cumulative horizons on slide 3.
panel <- read.csv("../../projects/data/ipca_rolling_horizon_comparison_200111_202501.csv")
stopifnot(nrow(panel) == 279L)
dates <- as.Date(paste0(panel$forecast_month, "-01"))
horizons <- c(3L, 6L, 12L)
ticks <- as.Date(paste0(seq(2005L, 2025L, 5L), "-01-01"))

png("figures/ipca_signed_errors_three_horizons.png",
    width = 1440, height = 960, res = 160, pointsize = 16, bg = "white")
oldpar <- par(mfrow = c(3, 1), mar = c(1.3, 5.0, 2.0, 3.4),
              oma = c(2.3, 0.1, 0.1, 0.1), family = "serif", las = 1,
              cex.axis = 0.9)
for (h in horizons) {
  error <- panel[[paste0("error_", h, "m_pp")]]
  realized <- panel[[paste0("realized_", h, "m_pct")]]
  focus <- panel[[paste0("forecast_", h, "m_pct")]]
  stopifnot(length(error) == length(dates),
            all(is.finite(c(error, realized, focus))),
            max(abs(error - (focus - realized))) < 1e-8)
  plot(dates, error, type = "n", xaxt = "n", xlab = "", ylab = "p.p.",
       xlim = range(dates), ylim = range(c(0, error)))
  error_axis <- par("usr")
  abline(v = ticks, col = "#E8E8E8", lwd = 0.8)
  par(new = TRUE)
  plot(dates, realized, type = "n", axes = FALSE, xlab = "", ylab = "",
       xlim = range(dates), ylim = range(c(realized, focus)))
  lines(dates, realized, col = "#E8BFC0", lwd = 1.3)
  lines(dates, focus, col = "#BFD5EA", lwd = 1.3)
  axis(4, cex.axis = 0.9, col.axis = "#888888", col = "#C8C8C8")
  mtext("%", side = 4, line = 2.0, cex = 0.8, col = "#888888")
  par(usr = error_axis)
  abline(h = 0, col = "#CC0100", lty = 2, lwd = 1.2)
  lines(dates, error, col = "#171717", lwd = 1.5)
  mtext(sprintf("%d months", h), side = 3, line = 0.15, adj = 0,
        font = 2, cex = 1.0)
  if (h == 3L) {
    legend("topright", c("Error", "Realized", "Focus"),
           col = c("#171717", "#E8BFC0", "#BFD5EA"), lty = 1,
           lwd = c(1.5, 1.3, 1.3), horiz = TRUE, bty = "n",
           cex = 0.9, inset = c(0, -0.23), xpd = NA)
  }
  if (h == 12L) axis.Date(1, at = ticks, format = "%Y", las = 1)
}
mtext("Forecast origin", side = 1, outer = TRUE, line = 0.65, cex = 0.95)
par(oldpar)
dev.off()
