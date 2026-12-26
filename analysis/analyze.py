#!/usr/bin/env python3
"""Statistics and plots for the linux-lab benchmark CSVs.

Writes a Markdown report (also printed) and PNG plots. Experiments whose CSV is
missing are listed as not measured; nothing is filled in for them.
"""
import argparse
import re
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
import pandas as pd
from scipy import stats

ROOT = Path(__file__).resolve().parent.parent
report = []


def out(line=""):
    report.append(line)


def table(header, rows):
    out("| " + " | ".join(header) + " |")
    out("|" + "---|" * len(header))
    for r in rows:
        out("| " + " | ".join(str(x) for x in r) + " |")
    out()


def fmt(x):
    return f"{x:.4g}"


def pfmt(p):
    return "<0.001" if p < 0.001 else f"{p:.3f}"


def mean_ci(v, level=0.95):
    """Mean and half-width of the t confidence interval."""
    v = np.asarray(v, float)
    if len(v) < 2 or np.ptp(v) == 0:
        return v.mean(), 0.0
    lo, hi = stats.t.interval(level, len(v) - 1, loc=v.mean(), scale=stats.sem(v))
    return v.mean(), (hi - lo) / 2


def summary(df, unit):
    rows = []
    for (config, n), g in df.groupby(["config", "n"], sort=True):
        v = g["value"].to_numpy()
        m, h = mean_ci(v)
        sd = v.std(ddof=1) if len(v) > 1 else 0.0
        p = stats.shapiro(v).pvalue if len(v) >= 3 and np.ptp(v) > 0 else float("nan")
        note = "normality doubtful" if p < 0.05 else ""
        rows.append([config, n, len(v), f"{fmt(m)} ± {fmt(h)}", fmt(np.median(v)),
                     fmt(sd), "-" if np.isnan(p) else pfmt(p), note])
    table(["config", "n", "runs", f"mean ± 95% CI ({unit})", "median", "sd",
           "Shapiro p", "note"], rows)


def welch(a, b, name_a, name_b, unit):
    res = stats.ttest_ind(a, b, equal_var=False)
    ci = res.confidence_interval(0.95)
    diff = a.mean() - b.mean()
    pooled = np.sqrt((a.var(ddof=1) + b.var(ddof=1)) / 2)
    out(f"Welch t-test, {name_a} minus {name_b}: difference **{fmt(diff)} {unit}** "
        f"(95% CI {fmt(ci.low)} to {fmt(ci.high)}), ratio {a.mean() / b.mean():.2f}x, "
        f"t = {res.statistic:.2f}, p = {pfmt(res.pvalue)}, "
        f"Cohen's d = {diff / pooled if pooled else float('nan'):.2f}.")
    out()


def load(results, name):
    path = results / f"{name}.csv"
    if not path.exists():
        out(f"*Not measured: `{path.name}` is missing.*")
        out()
        return None
    df = pd.read_csv(path)
    if df.empty:
        out(f"*`{path.name}` has no rows.*")
        out()
        return None
    return df


def cache_sizes(path):
    """P-core L1d and L2 sizes in bytes from `sysctl -a | grep -i cache`."""
    sizes = {}
    if path.exists():
        text = path.read_text()
        for label, key in (("L1d", "l1dcachesize"), ("L2", "l2cachesize")):
            m = (re.search(rf"hw\.perflevel0\.{key}:\s*(\d+)", text)
                 or re.search(rf"hw\.{key}:\s*(\d+)", text))
            if m:
                sizes[label] = int(m.group(1))
    return sizes


def save(fig, plots, name):
    fig.tight_layout()
    fig.savefig(plots / name, dpi=150)
    plt.close(fig)


def human_bytes(x, _pos=None):
    return f"{x / 2**20:g} MB" if x >= 2**20 else f"{x / 2**10:g} KB"


def sweep_plot(df, plots, name, xlabel, ylabel, marks, in_bytes=False):
    xs, ms, hs = [], [], []
    for n, g in df.groupby("n", sort=True):
        m, h = mean_ci(g["value"])
        xs.append(n), ms.append(m), hs.append(h)
    fig, ax = plt.subplots(figsize=(8, 4.5))
    ax.errorbar(xs, ms, yerr=hs, marker="o", capsize=3)
    ax.set_xscale("log", base=2)
    if in_bytes:  # log y as well, so the small first step stays visible
        ax.set_yscale("log")
        ax.xaxis.set_major_formatter(human_bytes)
    for label, x in marks.items():
        ax.axvline(x, linestyle="--", color="gray")
        ax.text(x, ax.get_ylim()[1] * 0.9, f" {label}", color="gray")
    ax.set_xlabel(xlabel)
    ax.set_ylabel(ylabel)
    ax.grid(alpha=0.3)
    save(fig, plots, name)


def bar_plot(groups, plots, name, ylabel, log=False):
    labels = list(groups)
    ci = [mean_ci(groups[k]) for k in labels]
    fig, ax = plt.subplots(figsize=(6, 4))
    ax.bar(labels, [m for m, _ in ci], yerr=[h for _, h in ci], capsize=6)
    if log:
        ax.set_yscale("log")
    ax.set_ylabel(ylabel)
    save(fig, plots, name)


def values(df, config, n=None):
    sel = df[df["config"] == config]
    if n is not None:
        sel = sel[sel["n"] == n]
    return sel["value"].to_numpy(float)


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--results", type=Path, default=ROOT / "bench/results")
    ap.add_argument("--plots", type=Path, default=ROOT / "docs/plots")
    ap.add_argument("--report", type=Path, default=ROOT / "analysis/results.md")
    ap.add_argument("--sysctl", type=Path, default=ROOT / "docs/sysctl-cache.txt")
    ap.add_argument("--syscall", type=Path, default=ROOT / "syscall/results/latency.csv")
    args = ap.parse_args()
    args.plots.mkdir(parents=True, exist_ok=True)

    out("# Results (generated by analysis/analyze.py)")
    out()
    env = args.results / "env.txt"
    if env.exists():
        out("```\n" + env.read_text().strip() + "\n```")
        out()
    measured = 0

    out("## Working-set size")
    df = load(args.results, "cache_sweep")
    if df is not None:
        measured += 1
        sizes = cache_sizes(args.sysctl)
        if not sizes:
            out(f"*No cache sizes found in `{args.sysctl.name}`; plot has no markers.*\n")
        summary(df, "ns/access")
        sweep_plot(df, args.plots, "cache_sweep.png", "working-set size",
                   "ns per access (log scale)", sizes, in_bytes=True)

    out("## Stride")
    df = load(args.results, "stride")
    if df is not None:
        measured += 1
        summary(df, "ns/element")
        sweep_plot(df, args.plots, "stride.png", "stride (4-byte ints)",
                   "ns per touched element", {"128 B line": 32})

    out("## Branch prediction")
    df = load(args.results, "branch")
    if df is not None:
        measured += 1
        summary(df, "ms")
        r, s = values(df, "random"), values(df, "sorted")
        welch(r, s, "random", "sorted", "ms")
        bar_plot({"random": r, "sorted": s}, args.plots, "branch.png", "time (ms)")

    out("## False sharing")
    df = load(args.results, "false_sharing")
    if df is not None:
        measured += 1
        summary(df, "ms")
        a, p = values(df, "adjacent"), values(df, "padded")
        welch(a, p, "adjacent", "padded", "ms")
        lev = stats.levene(a, p, center="median")
        out(f"Levene test for equal variances: W = {lev.statistic:.2f}, p = {pfmt(lev.pvalue)}; "
            f"sd adjacent {fmt(a.std(ddof=1))} ms, padded {fmt(p.std(ddof=1))} ms.")
        out()
        bar_plot({"adjacent": a, "padded": p}, args.plots, "false_sharing.png", "time (ms)")

    out("## Loop order")
    df = load(args.results, "matmul")
    if df is not None:
        measured += 1
        summary(df, "ms")
        names = ["ijk", "ikj", "jki"]
        groups = [values(df, k, 512) for k in names]
        if all(len(g) > 1 for g in groups):
            f = stats.f_oneway(*groups)
            h = stats.kruskal(*groups)
            out(f"N = 512, one-way ANOVA: F = {f.statistic:.1f}, p = {pfmt(f.pvalue)}. "
                f"Kruskal-Wallis (no normality or equal-variance assumption): "
                f"H = {h.statistic:.1f}, p = {pfmt(h.pvalue)}.")
            out()
            tk = stats.tukey_hsd(*groups)
            ci = tk.confidence_interval(0.95)
            rows = [[f"{names[i]} - {names[j]}", fmt(groups[i].mean() - groups[j].mean()),
                     f"{fmt(ci.low[i, j])} to {fmt(ci.high[i, j])}", pfmt(tk.pvalue[i, j])]
                    for i, j in ((0, 1), (0, 2), (1, 2))]
            table(["Tukey HSD pair", "difference (ms)", "95% CI", "p"], rows)
            bar_plot(dict(zip(names, groups)), args.plots, "matmul_orders.png",
                     "time (ms, log scale)", log=True)
        ijk = df[df["config"] == "ijk"]
        if ijk["n"].nunique() >= 3:
            x = ijk["n"].to_numpy(float) ** 3
            y = ijk["value"].to_numpy(float)
            reg = stats.linregress(x, y)
            out(f"Regression of ijk time on N³: slope {reg.slope * 1e6:.3f} ns per "
                f"multiply-add (standard error {reg.stderr * 1e6:.3f}), intercept "
                f"{fmt(reg.intercept)} ms, R² = {reg.rvalue ** 2:.4f}.")
            out()
            per = ijk.groupby("n")["value"].mean()
            table(["N", "ns per multiply-add"],
                  [[n, f"{v * 1e6 / n ** 3:.3f}"] for n, v in per.items()])
            fig, ax = plt.subplots(figsize=(7, 4.5))
            ax.scatter(x, y, s=10, label="runs")
            xs = np.linspace(0, x.max(), 100)
            ax.plot(xs, reg.intercept + reg.slope * xs, color="gray", label="fit")
            ax.set_xlabel("N³")
            ax.set_ylabel("time (ms)")
            ax.legend()
            save(fig, args.plots, "matmul_regression.png")

    out("## System call latency (optional)")
    if args.syscall.exists():
        sc = pd.read_csv(args.syscall)
        env = args.syscall.parent / "env.txt"
        if env.exists():
            out(env.read_text().strip())
            out()
        rows = []
        for col, label in (("lab_hello_ns", "lab_hello"), ("getppid_ns", "getppid")):
            v = sc[col].to_numpy(float)
            rows.append([label, fmt(np.median(v)), fmt(np.percentile(v, 99)),
                         fmt(v.mean()), fmt(v.std(ddof=1))])
        table(["call", "median ns", "p99 ns", "mean ns", "sd ns"], rows)
        v = sc["lab_hello_ns"].to_numpy(float)
        out(f"Median ratio lab_hello / getppid: "
            f"{np.median(v) / np.median(sc['getppid_ns']):.2f}. "
            "Each sample is the average of a batch of 100 calls, so single-call tails "
            "are smoothed.")
        out()
        sd = v.std(ddof=1)
        table(["k", "observed P(abs(X - mean) >= k sd)", "Chebyshev bound 1/k²"],
              [[k, f"{np.mean(np.abs(v - v.mean()) >= k * sd):.4f}", f"{1 / k ** 2:.4f}"]
               for k in (2, 3, 5, 10)])
        fig, ax = plt.subplots(figsize=(7, 4))
        ax.hist(v[v <= np.percentile(v, 99.5)], bins=80)
        ax.set_xlabel("lab_hello ns per call (top 0.5% not shown)")
        ax.set_ylabel("batches")
        save(fig, args.plots, "syscall_hist.png")
    else:
        out("*Not measured.*")
        out()

    args.report.write_text("\n".join(report) + "\n")
    print("\n".join(report))
    if not measured:
        raise SystemExit("no benchmark CSVs found; run 'make bench' first")


if __name__ == "__main__":
    main()
