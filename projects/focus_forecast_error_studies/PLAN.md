# Plan: predict Focus IPCA errors and study forecast revisions

## Questions and conventions

1. **Error prediction:** Can information available when Focus publishes a forecast predict its eventual error and improve the forecast out of sample?
2. **Expectation formation:** Do revisions to Focus forecasts for the **same target month** predict the eventual error, as in a Coibion–Gorodnichenko regression?

Use the error definition already used in this repository, in percentage points:

$$
e_{t,h}=F_{t,h}-Y_{t,h}.
$$

Here `F` is the Focus forecast and `Y` is realized IPCA for the identical outcome window. A positive error means **overprediction**; a negative error means **underprediction**. An error prediction changes the Focus forecast to `F_adjusted = F - predicted_error`. Keep this convention in code, tables, figures, and interpretations. Do not combine errors for different outcome definitions or horizons in one series without labeling them.

## Existing inputs and reproducibility

- Reuse the [rolling 3-, 6-, and 12-month panel](../../notebooks/forecast_errors/ipca_rolling_horizon_comparison.ipynb) and its local CSV under `projects/data/`. It has 279 monthly forecast origins from November 2001 through January 2025. Its 3-, 6-, and 12-month forecasts are constructed by compounding monthly Focus medians; it also contains the separately **published** 12-month median and disagreement measure.
- Reuse the [ARIMA error guide](../../notebooks/forecast_errors/ipca_forecast_error_arima_guide.ipynb) as the initial model and backtest reference. It already evaluates 208 common origins from October 2007 through January 2025 with the correct delayed-error cutoff.
- For the revision study, read the same frozen Focus SQLite snapshot (`20261029T204913Z`) and IBGE monthly index documented in [the data guide](../data/README.md) and [report lock](../data/report_lock.json). Build a new extract from `ExpectativaMercadoMensais`; the rolling panel alone does not retain the individual target-month forecasts needed for same-target revisions.
- Record the snapshot ID, exact filters, data coverage, software versions, and checksums for new extracts. Keep new results separate from the existing locked report until they have been verified. A fresh Focus or IBGE download can change the sample.

## Study 1 — Can we predict and correct the error?

**Primary outcome:** constructed cumulative IPCA errors at 3, 6, and 12 months, modeled separately. Treat the published 12-month forecast and its disagreement measure as a separate, clearly labeled extension; do not attach published disagreement to a constructed forecast and describe it as its own dispersion.

### Implementation steps

1. **Reproduce the starting point.** Load the locked rolling panel, verify unique monthly origins, complete horizons, finite forecasts and realizations, and `error_hm_pp = forecast_hm_pct - realized_hm_pct`. Reproduce the existing raw Focus, expanding-mean correction, and fixed ARIMA(1,0,1) backtest on the same 208 origins.
2. **Specify the information set at each origin.** Under the current project's *assumed* month-end calendar, IPCA through the preceding month is available. For an `h`-month outcome beginning at origin `t`, the newest fully observable error comes from origin `t-h`. Store that cutoff in every backtest row and assert that no fitted model uses later errors. Historical IBGE publication dates have not yet been verified; label results accordingly, and verify them before claiming a strictly real-time backtest.
3. **Separate overlap from additional dependence.** For each horizon, report mean signed error, ACF/PACF, and residual diagnostics. Adjacent cumulative outcomes share up to `h-1` realized months. For the 12-month series, overlay the ACF implied by the *illustrative* overlap-only model `e_t = sum(j=0:11) u_(t+j)` with independent, equal-variance monthly shocks: `rho(k) = 1 - |k|/12` for `|k| < 12`, and zero afterward. Compare the observed ACF at short lags and beyond lag 11 with that curve. This curve is not a formal rational-expectations null for the constructed Focus errors, whose forecasts and shocks need not meet those assumptions. Use the exact series for reported ACF/PACF values, not coefficients reconstructed from a chart. Use dependence-aware uncertainty for bias estimates.
4. **Check stationarity and fit a small, prespecified model ladder.** Use the [stationarity notebook](../../notebooks/forecast_errors/ipca_forecast_error_stationarity.ipynb) to inspect rolling mean/variance and apply ADF and KPSS as complementary diagnostics; overlap and regime changes can affect both tests, so do not difference errors automatically because of one result. Compare (a) raw Focus, equivalent to predicted error zero; (b) the expanding mean of *observable* past errors; (c) AR(1); (d) the existing fixed ARIMA(1,0,1); and (e) one compact dynamic regression with ARMA errors using variables known at the forecast origin. Add a separately estimated **AR(2) candidate for the 12-month series** because its PACF suggests a second lag; do not fix its coefficients from the approximate chart. An MA(11) can be fitted as an overlap diagnostic, but under a pure MA(11) its 12-step-ahead error forecast reverts to the mean, so in-sample fit alone does not justify it as a correction. Candidate external predictors already supported by local inputs are the latest assumed-released monthly IPCA and recent inflation change; for the **published** 12-month extension, add published disagreement. Check availability and missingness before fixing the final predictor set. Do not choose a model using the evaluation period's results.
5. **Backtest chronologically.** At every origin, refit using only labels and predictors available then. Forecast the current error across the `h`-month disclosure gap, subtract it from Focus, and score all methods on identical origin rows. On a reported training fit for each specification, check residual ACF and a Ljung–Box statistic, stating the lag and degrees-of-freedom adjustment; residual dependence is a model diagnostic, not evidence that the currently unavailable errors can improve a live forecast. Report MAE, RMSE, mean signed error, and the origin-level difference in absolute error versus raw Focus and the mean correction.
6. **Quantify uncertainty and decide.** Use a paired moving-block bootstrap over forecast-origin rows for differences in MAE, with 12-month blocks and a 24-month sensitivity check. Preserve the pairing between methods. A model earns a practical recommendation only if its out-of-sample gain is material and reasonably stable across horizons and historical periods; otherwise retain the simpler benchmark.

**Deliverables:** one reproducible notebook or R script under `projects/`, a row-level backtest CSV with origin, horizon, last observable error origin, raw forecast, predicted error, adjusted forecast, and realized outcome, plus a compact accuracy table and error-versus-prediction plot. State separately whether each model improves *prediction of the error* and *accuracy of the corrected Focus forecast*.

## Study 2 — Do same-target revisions predict the error?

**Outcome:** monthly IPCA for a fixed target month `q`, using the Focus median forecast for that **same month**. This differs from Study 1's cumulative rolling outcomes and must have its own dataset and results. The 12-month overlapping-window ACF benchmark from Study 1 does not apply to this monthly target error.

For forecast origin month `t` and target month `q`, define:

$$
e_{t,q}=F_{t,q}-Y_q,
\qquad
R_{t,q}=F_{t,q}-F_{t-1,q}.
$$

Both forecasts in `R` must refer to the identical `DataReferencia = q`. Estimate, separately by lead time,

$$
e_{t,q}=\alpha_h+\beta_h R_{t,q}+u_{t,q}.
$$

With this repository's `forecast − realized` sign, **negative** `beta` is consistent with underreaction to news (an upward revision still leaves the forecast too low); **positive** `beta` is consistent with overreaction. This is the reverse of the usual interpretation when error is defined as `realized − forecast`.

### Implementation steps

1. **Construct a fixed-target panel.** From `ExpectativaMercadoMensais`, select IPCA, `baseCalculo = 0`, and the latest Focus observation within seven days of each month-end, following the rolling-panel convention. Parse `DataReferencia` (`MM/YYYY`) as target month `q`. Retain the forecast origin date, target month, monthly median, and months ahead. Match each row to the preceding origin month's forecast for the *same* `q`; report missing matches rather than silently filling them.
2. **Match realizations and lock the sample.** Calculate realized monthly IPCA from the frozen IBGE index as `100 * (index_q / index_(q-1) - 1)`. Start with lead times of 1, 3, and 6 months at the **current** forecast origin; the earlier paired forecast is then at leads 2, 4, and 7. Keep only target months whose outcomes are observed in the frozen index. Check sample counts and target coverage by lead before estimation.
3. **Validate alignment.** Assert that each revision pair has one target month, adjacent origin months, the intended lead times, and no duplicate origin-target keys. Assert `error = forecast - realized` and verify the sign interpretation with a small hand-checked example. Keep the original forecast dates to audit what was knowable at each origin.
4. **Estimate and report.** Plot revisions against signed errors and estimate the regression above for each lead, including an intercept. Report coefficient estimates, confidence intervals, sample counts, and the effect in percentage points for a 0.1 p.p. revision. Use HAC standard errors for monthly dependence and check sensitivity to the lag choice; also inspect period-specific estimates rather than assuming one stable coefficient across the full sample.
5. **Limit the interpretation.** This tests whether *median* Focus revisions contain information about later errors. The median can change because the set of respondents changes, and it need not equal a conditional mean. A nonzero slope is evidence of predictability under this design, not proof of a particular mechanism or a directly identified fraction of forecasters who fail to update. Do not convert `beta` into a sticky-information share without the additional model and aggregation assumptions.

**Deliverables:** a reproducible fixed-target extract with both forecast dates, target month, lead, two medians, revision, realized IPCA, and signed error; one notebook or R script; and a table and figure for each lead. Keep this study's estimates separate from the cumulative-error correction results.

## Completion checks

- Every result traces to the frozen Focus snapshot and IBGE index, and every derived row can be rebuilt from its documented filters.
- Study 1's backtest enforces the delayed-label cutoff and compares models on the same origins. Its reported gain is based on adjusted-forecast errors, not in-sample fit, ACF, or Ljung–Box results alone. The write-up compares observed dependence with the overlap-only benchmark without attributing every ACF feature to a single cause.
- Study 2's paired forecasts have the same target month, its regression uses the repository's error sign, and the reported uncertainty accounts for serial dependence.
- The write-up distinguishes constructed and published forecasts, monthly-target and cumulative outcomes, the assumed release calendar, and descriptive predictability from a structural claim about information rigidity.

**Implementation order:** finish the Study 1 baseline and cutoff checks; build and validate the Study 2 fixed-target panel; then estimate the small model set and revision regressions. Add GARCH, regime switching, or an agent-based model only if the two core studies reveal a specific unanswered question.
