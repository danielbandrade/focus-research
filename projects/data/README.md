# Local IPCA data

The CSV files in this directory are local research inputs and generated data. Git ignores them. The Focus SQLite snapshot is also local under `dados/`.

From the repository root, restore the R dependencies and rebuild the data:

```sh
Rscript -e 'renv::restore(prompt = FALSE)'
Rscript R/carga_historica.R iniciar
Rscript projects/download_ibge_ipca.R
```

The Focus command creates `dados/atual.json` and a local SQLite snapshot. The IBGE command downloads the national IPCA index from [SIDRA table 1737, variable 2266](https://apisidra.ibge.gov.br/values/t/1737/n1/all/v/2266/p/200012-202512) and writes:

- `ibge_ipca_monthly_index_200110_202512.csv`, used by the rolling forecast notebooks.
- `ibge_ipca_annual_2001_2025.csv`, used by the annual forecast notebook.

Run `notebooks/forecast_errors/ipca_rolling_horizon_comparison.ipynb` with the R kernel to recreate `ipca_rolling_horizon_comparison_200111_202501.csv`. The notebook checks the expected month coverage before calculating results. It also includes static figure previews in `projects/figures/`.

Run `notebooks/model_comparisons/ipca_focus_vs_ar1_comparison.ipynb` after that comparison notebook to recreate `ipca_focus_vs_ar1_200611_202501.csv`, the matched Focus and AR(1) forecast panel.

Run `notebooks/model_comparisons/ipca_quarterly_agent_comparison.ipynb` after the rolling Focus panel notebook to recreate `ipca_quarterly_agent_comparison_200701_202501.csv`. It refits an AR(1) rule once per quarter and compares 73 matched quarterly origins with Focus at 3, 6, and 12 months.

Run `notebooks/forecast_errors/ipca_forecast_error_block_bootstrap.ipynb` after the rolling Focus panel notebook to recreate `ipca_forecast_error_block_bootstrap_summary.csv`. It reports circular block bootstrap inference for the mean 3-, 6-, and 12-month signed errors, with full-sample block-length sensitivity and a post-2003 check.

The data are public, but a fresh download may reflect revisions to the official series. The results currently shown in the notebooks use the Focus snapshot `20261029T204913Z` and IBGE data downloaded in November 2026.

## Separate 2026 validation

The [2026 validation notebook](../../notebooks/model_comparisons/ipca_focus_arma_ar1_2026_validation.ipynb) uses the same archived Focus snapshot and the national IPCA index from [SIDRA table 1737, variable 2266](https://apisidra.ibge.gov.br/values/t/1737/n1/all/v/2266/p/200110-202610), downloaded on 9 December 2026. Its local `ibge_ipca_monthly_index_200110_202610.csv` extends the locked index through October 2026 and is checked against all 291 locked months. If absent, the notebook downloads that fixed range. It writes `ipca_focus_arma_ar1_2026_validation.csv` and a figure under `projects/figures/`.

The validation compares completed outcomes ending January–October 2026. The 12-month forecasts in this comparison were issued in 2025; none issued in 2026 is fully realized yet. These inputs and outputs are separate from the locked report build below.

The [rolling comparison and single-origin path notebook](../../notebooks/model_comparisons/ipca_focus_arma_ar1_origin_to_horizon_202511.ipynb) uses the archived Focus survey of 28 November 2025 for an illustrative 3-, 6-, and 12-month path through October 2026. It then compares ten completed 2026 outcomes per horizon, refitting AR(1) and the preselected ARMA error model at each origin. It writes `ipca_focus_best_arma_ar1_rolling_2026.csv` and two figures under `projects/figures/`. The orange shading in both figures is an AR(1) 90% prediction interval. The selected ARMA orders are 3,2; 2,5; and 2,11 for the 3-, 6-, and 12-month errors, respectively; they are selected using only errors observable before the first evaluated origin at each horizon.

## Locked report build

The report uses the pinned extracts in this directory and the [report lock](report_lock.json). The lock records SHA-256 checksums, the Focus snapshot ID and validation time, the IBGE download date (`2026-11-02`, documented in the 12-month notebook), source URLs, filters, package versions, and the path from each forecast series to the report tables and figures. The annual IBGE CSV also agrees with December-to-December ratios from the monthly index. The 1 GB Focus SQLite file remains outside Git; its expected checksum is in the lock. `dados/atual.json` is included in the Git ignore exceptions so the snapshot pointer can be preserved.

The generated [assumed release calendar](../research_report/generated/assumed_release_calendar.csv) has one row per monthly forecast origin. It records the latest IPCA month assumed available at that origin and the AR(1) training end for quarterly origins. The notebooks assume IPCA through the prior month was available at month-end; they do not contain historical IBGE publication dates. The blank `observed_ibge_release_date` column keeps this distinction explicit.

From the repository root, reproduce the current report from the pinned extracts:

```sh
python3 projects/data/build_report.py
cd projects/research_report
pdflatex -interaction=nonstopmode -halt-on-error main.tex
pdflatex -interaction=nonstopmode -halt-on-error main.tex
```

`build_report.py` checks the locked checksums, coverage, monthly calendar, matching Focus rows, and annual arithmetic. It creates `projects/research_report/generated/` with chart inputs, coverage, statistical summaries, and LaTeX numbers/tables. It then runs base R graphics from `plot_report.R` to regenerate every figure used by `main.tex`. If the archived Focus SQLite file is present, the build checks its checksum and verifies the annual extract against it. Add `--verify-source` to require that full source check. The generated CSV and TeX files are included for version control so the PDF's numbers and chart inputs remain inspectable.

To rebuild the extracts from source, restore the exact Focus SQLite file named in `report_lock.json` to `dados/`, restore the R packages from `renv.lock`, then run the R-kernel notebooks in this order:

1. `notebooks/forecast_errors/ipca_rolling_horizon_comparison.ipynb` creates the 279-origin rolling panel from the Focus snapshot and the locked monthly IBGE index.
2. `notebooks/model_comparisons/ipca_quarterly_agent_comparison.ipynb` creates the 73-origin matched quarterly panel from the rolling panel and the same IBGE index.
3. `notebooks/forecast_errors/ipca_12_month_forecast_error 2.ipynb` checks the 25 annual Focus checkpoints against the locked annual IBGE values. Its checkpoint extract is stored as `ipca_annual_checkpoint_2001_2025.csv`.
4. Run `python3 projects/data/build_report.py --verify-source`, then compile the report as above.

The notebook outputs must reproduce the checksums in `report_lock.json`; a fresh Focus collection or SIDRA download can reflect revisions and will fail this lock check. Run `Rscript -e 'renv::restore(prompt = FALSE)'` before the notebooks. The locked report was built with R 4.6.1 (DBI 1.3.0, RSQLite 3.53.3, jsonlite 2.0.0), Python 3.14.6, and pdfTeX 1.40.29; see the lock for all recorded versions.

| Series | First | Last | Observations |
| --- | --- | --- | ---: |
| Focus monthly forecast origins | 2001-11 | 2025-01 | 279 |
| IBGE monthly index | 2001-10 | 2025-12 | 291 |
| Matched quarterly origins | 2007-01 | 2025-01 | 73 |
| Calendar-year targets | 2001 | 2025 | 25 |
