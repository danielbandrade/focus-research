panel <- read.csv("../research_report/generated/chart_series.csv")
errors <- subset(panel, series == "constructed" & horizon_months == 12)
errors <- errors[order(errors$forecast_month), ]
stopifnot(nrow(errors) == 279L, !anyNA(errors$signed_error_pp))

acf_values <- as.numeric(acf(errors$signed_error_pp, lag.max = 24L, plot = FALSE)$acf)
lags <- 0:24
overlap <- pmax(1 - lags / 12, 0)

dir.create("figures", showWarnings = FALSE)
png("figures/constructed_12m_acf.png", width = 1600, height = 850, res = 160)
par(mar = c(5, 5, 2, 2), cex.axis = 1.25, cex.lab = 1.4)
plot(lags, acf_values, type = "n", xlim = c(0, 24), ylim = c(-0.3, 1.05),
     xlab = "Lag (months)", ylab = "Autocorrelation", axes = FALSE)
axis(1, at = seq(0, 24, 4))
axis(2, las = 1)
box()
abline(h = 0, col = "gray65")
segments(lags, 0, lags, acf_values, lwd = 3)
lines(lags, overlap, col = "#CC0100", lwd = 4)
legend("topright", c("Constructed error ACF", "Overlap-only benchmark"),
       col = c("black", "#CC0100"), lwd = c(3, 4), bty = "n", cex = 1.05)
dev.off()
