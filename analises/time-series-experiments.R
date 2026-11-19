# Arrange plots in 3 rows and 2 columns
par(mfrow = c(3, 2))

# 1. Original time series
plot(y_ts, type = "l", col = "steelblue",
     main = "Time Series with Trend",
     xlab = "Time", ylab = "Y")
abline(a = alpha, b = beta, col = "red", lwd = 2)

# 2. Residuals
plot(epsilon_ts, type = "l",
     main = "Residuals")
abline(h = 0, col = "red")

# 3. Histogram
hist(epsilon_hat, probability = TRUE,
     main = "Residual Distribution")
curve(dnorm(x, mean(epsilon_hat), sd(epsilon_hat)),
      add = TRUE, col = "red", lwd = 2)

# 4. Q-Q Plot
qqnorm(epsilon_hat, main = "Normal Q-Q Plot")
qqline(epsilon_hat, col = "red")

# 5. Autocorrelation
acf(epsilon_hat, main = "Residual ACF")

# Restore default layout
par(mfrow = c(1, 1))

# Normality test (printed in console)
shapiro.test(epsilon_hat)
