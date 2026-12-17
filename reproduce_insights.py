"""Recompute portfolio KPI checks and charts from the original Online Retail CSV.

Example: python reproduce_insights.py "OnlineRetail (3).csv"
Run from the repository root. Outputs aggregate results only.
"""
import argparse
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.ticker import PercentFormatter
import numpy as np
import pandas as pd


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("csv", type=Path)
    args = parser.parse_args()
    df = pd.read_csv(args.csv, encoding="latin1",
                     dtype={"InvoiceNo": str, "StockCode": str}, low_memory=False)
    df["InvoiceDate"] = pd.to_datetime(df["InvoiceDate"], errors="coerce")
    cleaned = df.drop_duplicates()
    clean = cleaned.loc[
        cleaned.CustomerID.notna() & cleaned.Description.notna()
        & cleaned.InvoiceNo.notna() & cleaned.InvoiceDate.notna()
        & (cleaned.Quantity > 0) & (cleaned.UnitPrice > 0)
        & ~cleaned.InvoiceNo.str.startswith("C", na=False)
    ].copy()
    clean["Revenue"] = clean.Quantity * clean.UnitPrice
    orders = clean.groupby(["CustomerID", "InvoiceNo"])["Revenue"].sum()
    customer_revenue = clean.groupby("CustomerID").Revenue.sum().sort_values(ascending=False)
    order_counts = orders.groupby(level=0).size()
    monthly = clean.groupby(clean.InvoiceDate.dt.to_period("M")).Revenue.sum()
    countries = clean.groupby("Country").Revenue.sum().sort_values(ascending=False)
    total = clean.Revenue.sum()
    share = 100 * customer_revenue.iloc[:int(np.ceil(len(customer_revenue) * .10))].sum() / total
    repeat = 100 * order_counts.gt(1).mean()
    last = clean.InvoiceDate.max()
    partial_last = last.day < last.days_in_month
    complete = monthly.iloc[:-1] if partial_last else monthly
    metrics = [
        ("Raw transaction lines", len(df), 541909),
        ("Valid transaction lines", len(clean), 392692),
        ("Orders (customer/invoice pairs)", len(orders), 18532),
        ("Identified customers", len(customer_revenue), 4338),
        ("Purchase revenue", round(total, 2), 8887208.89),
        ("Top 10% customer revenue share (%)", round(share, 2), 61.45),
        ("Average order value", round(orders.mean(), 2), 479.56),
        ("Repeat customer rate (%)", round(repeat, 2), 65.58),
    ]
    lines = ["# Reproduced KPI checks", "",
             "Computed directly from the original CSV using pandas. These checks validate the",
             "business definitions used in the SQL companion; they are not SQL Server execution results.", "",
             "| KPI | Recomputed | Original capstone | Match |",
             "| --- | ---: | ---: | :---: |"]
    for label, value, expected in metrics:
        match = abs(value - expected) < .005
        fmt = ",d" if isinstance(value, int) else ",.2f"
        lines.append(f"| {label} | {value:{fmt}} | {expected:{fmt}} | {'Yes' if match else 'Review'} |")
    lines += ["", "## Observed business insights", "",
              f"- Highest complete observed month: **{complete.idxmax()}** ({complete.max():,.2f}).",
              f"- Largest market: **{countries.index[0]}**, contributing **{100 * countries.iloc[0] / total:.2f}%** of included revenue.",
              f"- Customers with at least two orders: **{repeat:.2f}%**.",
              "- Final December 2011 is incomplete; positive purchases exclude returns and cancellations.",
              "- Revenue uses source monetary units; no currency is inferred.", "",
              "## Method",
              "Drop exact duplicate lines; retain successful identified purchases with valid dates,",
              "descriptions, positive quantities and prices. Calculate revenue as quantity × unit price.",
              "Count orders by customer/invoice pair. Rank customers by revenue; the highest ceiling(10%)",
              "of customers defines the top-decile share. Differences in SQL import types and collation",
              "may affect SQL Server results.", ""]
    Path("KPI_Validation.md").write_text("\n".join(lines), encoding="utf-8")

    # Two original-data plots: monthly trend and customer concentration.
    plt.rcParams.update({"font.family": "DejaVu Sans", "font.size": 11})
    fig, axes = plt.subplots(1, 2, figsize=(13.5, 5.1), facecolor="#f4f7fa")
    fig.suptitle("ONLINE RETAIL  |  PURCHASE PERFORMANCE", x=.06, y=.97,
                 ha="left", weight="bold", fontsize=18, color="#142b42")
    for ax in axes:
        ax.set_facecolor("white")
        ax.spines[["top", "right", "left"]].set_visible(False)
        ax.spines["bottom"].set_color("#cad6df")
        ax.grid(axis="y", alpha=.19)
        ax.set_axisbelow(True)
    x = np.arange(len(monthly))
    colors = ["#147d86"] * len(x)
    if partial_last:
        colors[-1] = "#b9c8d3"
    axes[0].bar(x, monthly / 1e6, color=colors, width=.72)
    axes[0].set_title("Monthly purchase revenue", loc="left", weight="bold", pad=13)
    axes[0].set_ylabel("Revenue (million units)")
    axes[0].set_xticks(x, [str(m)[2:] + ("*" if i == len(x)-1 and partial_last else "")
                           for i, m in enumerate(monthly.index)], rotation=50, ha="right")
    peak = monthly.index.get_loc(complete.idxmax())
    axes[0].annotate(f"{complete.max()/1e6:.2f}M", (peak, complete.max()/1e6),
                     xytext=(0, 7), textcoords="offset points", ha="center", weight="bold")
    axes[0].set_ylim(0, complete.max()/1e6 * 1.17)
    cumulative = np.r_[0, customer_revenue.cumsum().to_numpy() / total * 100]
    percentile = np.arange(len(cumulative)) / len(customer_revenue) * 100
    axes[1].plot(percentile, cumulative, linewidth=3, color="#147d86")
    axes[1].fill_between(percentile, cumulative, color="#147d86", alpha=.11)
    top_percentile = 100 * np.ceil(len(customer_revenue) * .10) / len(customer_revenue)
    axes[1].scatter([top_percentile], [share], s=64, color="#e28b43", zorder=5)
    axes[1].annotate(f"Top 10% → {share:.2f}% of revenue",
                     (top_percentile, share), (20, 43),
                     arrowprops={"arrowstyle": "->", "color": "#536a7d"},
                     fontsize=11, weight="bold")
    axes[1].set_title("Customer revenue concentration", loc="left", weight="bold", pad=13)
    axes[1].set_xlabel("Customers ranked by purchase revenue")
    axes[1].set_ylabel("Cumulative revenue")
    axes[1].set_xlim(0, 100)
    axes[1].set_ylim(0, 105)
    axes[1].xaxis.set_major_formatter(PercentFormatter())
    axes[1].yaxis.set_major_formatter(PercentFormatter())
    fig.text(.06, .025, "* December 2011 is partial  |  Successful identified purchases only  |  Source: original CSV",
             fontsize=10, color="#536a7d")
    fig.subplots_adjust(left=.075, right=.97, top=.80, bottom=.21, wspace=.28)
    Path("assets").mkdir(exist_ok=True)
    fig.savefig("assets/retail_insights.png", dpi=140, bbox_inches="tight",
                facecolor=fig.get_facecolor())
    plt.close(fig)
    print("\n".join(lines))


if __name__ == "__main__":
    main()
