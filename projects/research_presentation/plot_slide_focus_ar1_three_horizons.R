# Matched Focus and AR(1) signed errors for slide 8.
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
  focus_error <- comparison[[paste0("error_", h, "m_pp")]]
  ar1_error <- comparison[[paste0("ar1_error_", h, "m_pp")]]
  stopifnot(all(is.finite(c(focus_error, ar1_error))))
  plot(dates, focus_error, type = "n", xaxt = "n", xlab = "", ylab = "p.p.",
       xlim = range(dates), ylim = range(c(0, focus_error, ar1_error)))
  abline(v = ticks, col = "#E8E8E8", lwd = 0.8)
  abline(h = 0, col = "#CC0100", lty = 2, lwd = 1.2)
  lines(dates, focus_error, col = "#9BBFE0", lwd = 1.7)
  lines(dates, ar1_error, col = "#E5B78D", lwd = 1.7)
  mtext(sprintf("%d months", h), side = 3, line = 0.15, adj = 0,
        font = 2, cex = 1.0)
  if (h == 3L) {
    legend("topright", c("Focus error", "AR(1) error"),
           col = c("#9BBFE0", "#E5B78D"), lty = 1, lwd = 1.7,
           horiz = TRUE, bty = "n", cex = 0.9,
           inset = c(0, -0.23), xpd = NA)
  }
  if (h == 12L) axis.Date(1, at = ticks, format = "%Y", las = 1)
}
mtext("Forecast origin", side = 1, outer = TRUE, line = 0.65, cex = 0.95)
par(oldpar)
dev.off()
