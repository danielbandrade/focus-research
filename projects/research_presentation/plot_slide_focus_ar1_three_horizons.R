# Matched Focus, AR(1), and realized cumulative IPCA for slide 8.
comparison <- read.csv("../../projects/data/ipca_focus_vs_ar1_200611_202501.csv")
stopifnot(nrow(comparison) == 219L)
dates <- as.Date(paste0(comparison$forecast_month, "-01"))
horizons <- c(3L, 6L, 12L)
ticks <- as.Date(paste0(seq(2010L, 2025L, 5L), "-01-01"))

png("figures/ipca_focus_ar1_three_horizons.png",
    width = 1440, height = 960, res = 160, pointsize = 16, bg = "white")
oldpar <- par(mfrow = c(3, 1), mar = c(1.3, 5.0, 2.0, 0.45),
              oma = c(2.3, 0.1, 0.1, 0.1), family = "serif", las = 1,
              cex.axis = 0.9)
for (h in horizons) {
  realized <- comparison[[paste0("realized_", h, "m_pct")]]
  focus <- comparison[[paste0("forecast_", h, "m_pct")]]
  ar1 <- comparison[[paste0("ar1_forecast_", h, "m_pct")]]
  stopifnot(all(is.finite(c(realized, focus, ar1))))
  plot(dates, realized, type = "n", xaxt = "n", xlab = "", ylab = "%",
       xlim = range(dates), ylim = range(c(realized, focus, ar1)))
  abline(v = ticks, col = "#E8E8E8", lwd = 0.8)
  lines(dates, realized, col = "#171717", lwd = 1.6)
  lines(dates, focus, col = "#245A9C", lwd = 1.5, lty = 2)
  lines(dates, ar1, col = "#D97721", lwd = 1.5, lty = 3)
  mtext(sprintf("%d months", h), side = 3, line = 0.15, adj = 0,
        font = 2, cex = 1.0)
  if (h == 3L) {
    legend("topright", c("Realized", "Focus", "AR(1)"),
           col = c("#171717", "#245A9C", "#D97721"),
           lty = c(1, 2, 3), lwd = 1.6, horiz = TRUE, bty = "n",
           cex = 0.9, inset = c(0, -0.23), xpd = NA)
  }
  if (h == 12L) axis.Date(1, at = ticks, format = "%Y", las = 1)
}
mtext("Forecast origin", side = 1, outer = TRUE, line = 0.65, cex = 0.95)
par(oldpar)
dev.off()
