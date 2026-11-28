"""Validate locked inputs and build every report number and chart input.

Run from any directory: python3 projects/data/build_report.py
"""
from __future__ import annotations

import csv
import datetime as dt
import hashlib
import json
import math
import sqlite3
import statistics as st
import subprocess
import calendar as month_calendar
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DATA = ROOT / "projects/data"
OUT = ROOT / "projects/research_report/generated"
LOCK = json.loads((DATA / "report_lock.json").read_text())


def sha256(path):
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(4 * 1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


verify_source = "--verify-source" in sys.argv[1:]
source_present = (ROOT / LOCK["focus_sqlite"]).is_file()
if verify_source and not source_present:
    raise SystemExit("--verify-source requires the archived Focus SQLite snapshot")
for name, expected in LOCK["sha256"].items():
    path = ROOT / name
    if name == LOCK["focus_sqlite"] and not source_present:
        continue
    if not path.is_file() or sha256(path) != expected:
        raise SystemExit(f"Missing or changed locked input: {name}")
snapshot = json.loads((ROOT / "dados/atual.json").read_text())
if snapshot["coleta"] != LOCK["focus_snapshot"] or snapshot["banco"] != LOCK["focus_sqlite"]:
    raise SystemExit("Focus snapshot pointer differs from report lock")


def read_csv(path):
    with (DATA / path).open(newline="") as stream:
        return list(csv.DictReader(stream))


def write_csv(name, rows, columns=None):
    if columns is None:
        columns = list(rows[0])
    with (OUT / name).open("w", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=columns)
        writer.writeheader()
        writer.writerows(rows)


def horizon_tag(h):
    return {3: "Three", 6: "Six", 12: "Twelve"}[h]


panel = read_csv("ipca_rolling_horizon_comparison_200111_202501.csv")
quarterly = read_csv("ipca_quarterly_agent_comparison_200701_202501.csv")
ibge = read_csv("ibge_ipca_monthly_index_200110_202512.csv")
annual_ibge = read_csv("ibge_ipca_annual_2001_2025.csv")
annual = read_csv("ipca_annual_checkpoint_2001_2025.csv")
if (len(panel), panel[0]["forecast_month"], panel[-1]["forecast_month"]) != (279, "2001-11", "2025-01"):
    raise SystemExit("Rolling panel coverage changed")
if (len(ibge), ibge[0]["month"], ibge[-1]["month"]) != (291, "200110", "202512"):
    raise SystemExit("IBGE monthly coverage changed")
if (len(quarterly), quarterly[0]["forecast_month"], quarterly[-1]["forecast_month"]) != (73, "2007-01", "2025-01"):
    raise SystemExit("Quarterly panel coverage changed")
if len(annual_ibge) != 25 or len(annual) != 25 or any(row["focus_snapshot"] != LOCK["focus_snapshot"] for row in panel + quarterly):
    raise SystemExit("Annual coverage or Focus lineage changed")
if len({row["forecast_month"] for row in panel}) != len(panel):
    raise SystemExit("Duplicate forecast origins")
expected_months = [f"{y:04d}-{m:02d}" for y in range(2001, 2026) for m in range(1, 13)
                   if (y, m) >= (2001, 11) and (y, m) <= (2025, 1)]
expected_index = [f"{y:04d}{m:02d}" for y in range(2001, 2026) for m in range(1, 13)
                  if (y, m) >= (2001, 10) and (y, m) <= (2025, 12)]
if [row["forecast_month"] for row in panel] != expected_months or [row["month"] for row in ibge] != expected_index:
    raise SystemExit("Monthly calendar contains gaps or reordered rows")
if [row["forecast_month"] for row in quarterly] != [m for m in expected_months if m >= "2007-01" and m[5:7] in ("01", "04", "07", "10")]:
    raise SystemExit("Quarterly origin calendar changed")
indexed = {row["forecast_month"]: row for row in panel}
for row in quarterly:
    source = indexed.get(row["forecast_month"])
    if source is None or any(row[key] != source[key] for key in ("forecast_date", "focus_snapshot", "error_3m_pp", "error_6m_pp", "error_12m_pp")):
        raise SystemExit("Quarterly Focus rows do not match rolling panel")

OUT.mkdir(parents=True, exist_ok=True)
coverage = [
    ("Focus monthly origins", panel[0]["forecast_month"], panel[-1]["forecast_month"], len(panel)),
    ("IBGE monthly index", ibge[0]["month"][:4] + "-" + ibge[0]["month"][4:],
     ibge[-1]["month"][:4] + "-" + ibge[-1]["month"][4:], len(ibge)),
    ("Quarterly matched origins", quarterly[0]["forecast_month"], quarterly[-1]["forecast_month"], len(quarterly)),
    ("Calendar-year targets", annual_ibge[0]["year"], annual_ibge[-1]["year"], len(annual_ibge)),
]
write_csv("coverage.csv", [dict(series=a, first=b, last=c, observations=d) for a, b, c, d in coverage])

calendar = []
quarter_training = {row["forecast_month"]: row["training_end_month"] for row in quarterly}
for row in panel:
    month_start = dt.date.fromisoformat(row["forecast_month"] + "-01")
    prior = month_start - dt.timedelta(days=1)
    month_end = dt.date(month_start.year, month_start.month,
                        month_calendar.monthrange(month_start.year, month_start.month)[1])
    if not 0 <= (month_end - dt.date.fromisoformat(row["forecast_date"])).days <= 7:
        raise SystemExit("Stale or future month-end Focus origin")
    if row["forecast_month"] in quarter_training and quarter_training[row["forecast_month"]] != prior.strftime("%Y%m"):
        raise SystemExit("Quarterly training end differs from assumed release calendar")
    calendar.append(dict(
        forecast_month=row["forecast_month"], forecast_date=row["forecast_date"],
        latest_assumed_available_ipca_month=prior.strftime("%Y%m"),
        quarterly_training_end_month=quarter_training.get(row["forecast_month"], ""),
        observed_ibge_release_date="", release_status="assumed_by_original_notebooks",
    ))
write_csv("assumed_release_calendar.csv", calendar)

chart_series = []
metrics = []
naive = []
macros = {}
for h in (3, 6, 12):
    tag = horizon_tag(h)
    errors = [float(row[f"error_{h}m_pp"]) for row in panel]
    absolute = [abs(value) for value in errors]
    mean, sd = st.mean(errors), st.stdev(errors)
    mae, absolute_sd = st.mean(absolute), st.stdev(absolute)
    mean_ci = (mean - 1.96 * sd / math.sqrt(len(errors)), mean + 1.96 * sd / math.sqrt(len(errors)))
    individual = (mean - 1.96 * sd, mean + 1.96 * sd)
    outside_mean = sum(value < mean_ci[0] or value > mean_ci[1] for value in errors)
    outside_individual = sum(value < individual[0] or value > individual[1] for value in errors)
    metrics.append(dict(horizon_months=h, n=len(errors), mae_pp=mae, absolute_sd_pp=absolute_sd,
                        mean_error_pp=mean, signed_sd_pp=sd, underprediction_count=sum(value < 0 for value in errors)))
    naive.append(dict(horizon_months=h, mean_se_pp=sd / math.sqrt(len(errors)),
                      mean_ci_low_pp=mean_ci[0], mean_ci_high_pp=mean_ci[1],
                      mae_se_pp=absolute_sd / math.sqrt(len(errors)), outside_mean_ci=outside_mean,
                      individual_low_pp=individual[0], individual_high_pp=individual[1],
                      outside_individual_interval=outside_individual))
    for key, value in {"Mae": mae, "AbsSd": absolute_sd, "Mean": mean, "Sd": sd,
                       "Se": sd / math.sqrt(len(errors)), "MaeSe": absolute_sd / math.sqrt(len(errors)),
                       "CiLow": mean_ci[0], "CiHigh": mean_ci[1], "IndividualLow": individual[0],
                       "IndividualHigh": individual[1]}.items():
        macros[f"Report{key}{tag}"] = f"{value:.3f}"
    macros[f"ReportOutsideMean{tag}"] = str(outside_mean)
    macros[f"ReportOutsideIndividual{tag}"] = str(outside_individual)
    macros[f"ReportUnder{tag}"] = str(sum(value < 0 for value in errors))
    macros[f"ReportUnderPct{tag}"] = f"{100 * sum(value < 0 for value in errors) / len(errors):.1f}"
    for row in panel:
        chart_series.append(dict(forecast_month=row["forecast_month"], horizon_months=h,
                                 series="constructed", forecast_pct=row[f"forecast_{h}m_pct"],
                                 realized_pct=row[f"realized_{h}m_pct"], signed_error_pp=row[f"error_{h}m_pp"]))
        if h == 12:
            chart_series.append(dict(forecast_month=row["forecast_month"], horizon_months=h,
                                     series="published", forecast_pct=row["published_12m_pct"],
                                     realized_pct=row["realized_12m_pct"], signed_error_pp=row["published_error_12m_pp"]))
write_csv("chart_series.csv", chart_series)
write_csv("descriptive.csv", metrics)
write_csv("naive_inference.csv", naive)
write_csv("chart_disagreement.csv", [dict(forecast_month=r["forecast_month"],
    disagreement_pp=r["disagreement_12m_pp"], absolute_error_pp=r["published_absolute_error_12m_pp"])
    for r in panel])

errors12 = [float(row["error_12m_pp"]) for row in panel]
mean12, sd12 = st.mean(errors12), st.stdev(errors12)
worst = []
for row in sorted(panel, key=lambda r: abs(float(r["error_12m_pp"])), reverse=True)[:20]:
    error = float(row["error_12m_pp"])
    z = abs(error - mean12) / sd12
    probability = math.erfc(z / math.sqrt(2))
    worst.append(dict(forecast_month=row["forecast_month"], signed_error_pp=error,
                      abs_z=z, two_sided_p=probability, one_in_n=1 / probability))
write_csv("worst_20.csv", worst)
if not all(r["signed_error_pp"] < 0 for r in worst) or not all(
    r["signed_error_pp"] < naive[-1]["individual_low_pp"] for r in worst
):
    raise SystemExit("Twenty-worst interpretation changed")
if sum(r["forecast_month"].startswith("2002-") for r in worst) != 10 or sum(
    r["forecast_month"].startswith("2020-") or r["forecast_month"].startswith("2021-")
    for r in worst
) != 10:
    raise SystemExit("Twenty-worst period interpretation changed")
macros["ReportWorstOdds"] = f"{worst[0]['one_in_n']:,.0f}"
macros["ReportWorstYears"] = f"{worst[0]['one_in_n'] / 12:,.0f}"
macros["ReportCount"] = str(len(panel))
macros["ReportQuarterCount"] = str(len(quarterly))
macros["ReportOutsidePctTwelve"] = f"{100 * naive[-1]['outside_individual_interval'] / len(panel):.1f}"
macros["ReportNormalOutsideMeanPct"] = f"{100 * math.erfc((1.96 / math.sqrt(len(panel))) / math.sqrt(2)):.1f}"
macros["ReportIndividualLowTwelveTwo"] = f"{naive[-1]['individual_low_pp']:.2f}"
macros["ReportIndividualHighTwelveTwo"] = f"{naive[-1]['individual_high_pp']:.2f}"

qmetrics = []
for h in (3, 6, 12):
    tag = horizon_tag(h)
    focus = [float(r[f"error_{h}m_pp"]) for r in quarterly]
    ar1 = [float(r[f"ar1_error_{h}m_pp"]) for r in quarterly]
    values = dict(horizon_months=h, focus_mae_pp=st.mean(map(abs, focus)),
                  ar1_mae_pp=st.mean(map(abs, ar1)),
                  focus_rmse_pp=math.sqrt(st.mean(v * v for v in focus)),
                  ar1_rmse_pp=math.sqrt(st.mean(v * v for v in ar1)))
    qmetrics.append(values)
    for key, value in values.items():
        if key != "horizon_months":
            stem = ''.join('ArOne' if word == 'ar1' else word.title() for word in key.split('_')[:-1])
            macros[f"Report{stem}{tag}"] = f"{value:.3f}"
write_csv("quarterly_summary.csv", qmetrics)

# The committed annual extract is checked against the source when it is present.
if [int(r["year"]) for r in annual] != list(range(2001, 2026)):
    raise SystemExit("Annual checkpoint calendar changed")
for observed, reference in zip(annual, annual_ibge):
    if int(observed["year"]) != int(reference["year"]) or float(observed["realized_pct"]) != float(reference["realized_ipca_pct"]):
        raise SystemExit("Annual checkpoint does not match IBGE table")
    if abs(float(observed["focus_forecast_pct"]) - float(observed["realized_pct"]) - float(observed["signed_error_pp"])) > 1e-10:
        raise SystemExit("Annual signed error is inconsistent")
    anchor = dt.date(int(observed["year"]) - 1, 12, 31)
    if observed["anchor_date"] != anchor.isoformat() or not 0 <= (anchor - dt.date.fromisoformat(observed["forecast_date"])).days <= 7:
        raise SystemExit("Annual checkpoint is stale or future dated")
if source_present:
    with sqlite3.connect(ROOT / LOCK["focus_sqlite"]) as connection:
        for row in annual:
            year = int(row["year"])
            anchor = dt.date(year - 1, 12, 31)
            result = connection.execute("""
                SELECT Data, Mediana FROM ExpectativasMercadoAnuais
                WHERE Indicador = 'IPCA' AND IndicadorDetalhe IS NULL
                  AND DataReferencia = ? AND baseCalculo = 0 AND Data <= ?
                ORDER BY Data DESC LIMIT 1
            """, (str(year), anchor.isoformat())).fetchone()
            if result is None or (anchor - dt.date.fromisoformat(result[0])).days > 7 or result[0] != row["forecast_date"] or float(result[1]) != float(row["focus_forecast_pct"]):
                raise SystemExit(f"Annual Focus extract differs from source at {year}")
write_csv("annual_series.csv", annual)
annual_errors = [float(r["signed_error_pp"]) for r in annual]
macros.update(ReportAnnualCount=str(len(annual)), ReportAnnualUnder=str(sum(v < 0 for v in annual_errors)),
              ReportAnnualOver=str(sum(v > 0 for v in annual_errors)),
              ReportAnnualMean=f"{st.mean(annual_errors):.3f}",
              ReportAnnualMae=f"{st.mean(map(abs, annual_errors)):.3f}",
              ReportAnnualWithinTen=str(sum(abs(float(r["signed_error_pp"])) / abs(float(r["realized_pct"])) <= .10 for r in annual)),
              ReportAnnualWithinFive=str(sum(abs(float(r["signed_error_pp"])) / abs(float(r["realized_pct"])) <= .05 for r in annual)))
macros["ReportAnnualWithinTenPct"] = f"{100 * int(macros['ReportAnnualWithinTen']) / len(annual):.0f}"
macros["ReportAnnualWithinFivePct"] = f"{100 * int(macros['ReportAnnualWithinFive']) / len(annual):.0f}"
if (macros["ReportAnnualOver"], macros["ReportAnnualWithinTen"],
    macros["ReportAnnualWithinFive"]) != ("9", "7", "1"):
    raise SystemExit("Annual prose counts changed")
macros["ReportConstructedPublishedGap"] = f"{st.mean(abs(float(r['constructed_minus_published_12m_pp'])) for r in panel):.3f}"
macros["ReportPublishedMae"] = f"{st.mean(abs(float(r['published_error_12m_pp'])) for r in panel):.3f}"

# Spearman ranks use the same average-rank tie convention as R's cor(method='spearman').
def ranks(values):
    ordered = sorted(range(len(values)), key=lambda i: values[i])
    result = [0.0] * len(values)
    start = 0
    while start < len(values):
        stop = start + 1
        while stop < len(values) and values[ordered[stop]] == values[ordered[start]]:
            stop += 1
        rank = (start + 1 + stop) / 2
        for index in ordered[start:stop]:
            result[index] = rank
        start = stop
    return result

x = ranks([float(r["disagreement_12m_pp"]) for r in panel])
y = ranks([float(r["published_absolute_error_12m_pp"]) for r in panel])
center = (len(x) + 1) / 2
rho = sum((a - center) * (b - center) for a, b in zip(x, y)) / math.sqrt(
    sum((a - center) ** 2 for a in x) * sum((b - center) ** 2 for b in y))
macros["ReportDisagreementRho"] = f"{rho:.3f}"
for h in (3, 6, 12):
    tag = horizon_tag(h)
    period = [float(r[f"error_{h}m_pp"]) for r in panel if "2010-01" <= r["forecast_month"] <= "2017-12"]
    if len(period) != 96:
        raise SystemExit("Period coverage changed")
    macros[f"ReportPeriodMean{tag}"] = f"{st.mean(period):.3f}"
    macros[f"ReportPeriodSd{tag}"] = f"{st.stdev(period):.3f}"
    groups = [[float(r[f"error_{h}m_pp"]) for r in panel if start <= r["forecast_month"] <= end]
              for start, end in (("2002-01", "2009-12"), ("2010-01", "2017-12"),
                                 ("2018-01", "2024-12"))]
    if [len(g) for g in groups] != [96, 96, 84] or any(st.mean(g) >= 0 or sum(v < 0 for v in g) <= len(g) / 2 for g in groups):
        raise SystemExit("Period sign or coverage interpretation changed")
    if st.stdev(groups[1]) >= min(st.stdev(groups[0]), st.stdev(groups[2])):
        raise SystemExit("Middle-period SD interpretation changed")
    if abs(st.mean(groups[1])) >= min(abs(st.mean(groups[0])), abs(st.mean(groups[2]))):
        raise SystemExit("Middle-period bias interpretation changed")

with (OUT / "numbers.tex").open("w") as stream:
    stream.write("% Generated by projects/data/build_report.py; do not edit.\n")
    for name, value in sorted(macros.items()):
        stream.write(f"\\newcommand{{\\{name}}}{{{value}}}\n")

def table(name, rows):
    (OUT / name).write_text("% Generated by projects/data/build_report.py; do not edit.\n" + rows + "\\hline\n")

row_end = " " + r"\\" + "\n"
table("descriptive.tex", "".join(
    f"{h} months & \\ReportMae{horizon_tag(h)} & \\ReportAbsSd{horizon_tag(h)} & \\ReportMean{horizon_tag(h)} & \\ReportSd{horizon_tag(h)}" + row_end
    for h in (3, 6, 12)))
table("quarterly.tex", "".join(
    f"{h} months & {r['focus_mae_pp']:.3f} & {r['ar1_mae_pp']:.3f} & {r['focus_rmse_pp']:.3f} & {r['ar1_rmse_pp']:.3f}" + row_end
    for h, r in zip((3, 6, 12), qmetrics)))
worst_rows = []
for r in worst:
    exponent = math.floor(math.log10(r["two_sided_p"]))
    mantissa = r["two_sided_p"] / 10 ** exponent
    worst_rows.append(f"  {r['forecast_month']} & ${r['signed_error_pp']:.3f}$ & {r['abs_z']:.3f} & "
                      f"${mantissa:.2f}\\times10^{{{exponent}}}$ & {r['one_in_n']:,.0f}" + row_end)
table("worst_20.tex", "".join(worst_rows))
table("coverage.tex", "".join(f"{a} & {b} & {c} & {d}" + row_end for a, b, c, d in coverage))

subprocess.run(["Rscript", "--vanilla", str(DATA / "plot_report.R")], cwd=ROOT, check=True)
print("Validated locked inputs; rebuilt report tables, numbers, chart inputs, and figures.")
if not source_present:
    print("Focus SQLite archive absent; validated the committed extracts and pointer only.")
