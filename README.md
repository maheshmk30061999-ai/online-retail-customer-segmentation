# Online Retail Analysis and Customer Segmentation

**SQL Server (T-SQL) · Python · pandas · scikit-learn · RFM · K-Means**

The top 10% of customers generated **61.45% of purchase revenue** across 18,532 orders. I used SQL Server to analyse purchases and Python to group 4,338 customers into four segments based on how recently they bought, how often they ordered and how much they spent.

[SQL analysis](Online_Retail_Analysis.sql) · [Python notebook](Online_Retail_Customer_Segmentation.ipynb) · [Validated KPI results](KPI_Validation.md) · [Capstone report](Online_Retail_Submission_Report.pdf)

![Monthly purchase revenue and customer revenue concentration, calculated from the original CSV](assets/retail_insights.png)

## Project results

| Metric | Original capstone result |
| :--- | ---: |
| Raw transaction lines | 541,909 |
| Valid purchase lines | 392,692 |
| Distinct orders | 18,532 |
| Unique customers | 4,338 |
| Cleaned purchase revenue | 8,887,208.89 |
| Revenue from top 10% of customers | 61.45% |
| K-Means customer segments | 4 |
| Average order value | 479.56 |
| Repeat customer rate | 65.58% |

Revenue is in dataset monetary units; refunds and cancellations are excluded. **Eight core KPIs were independently recomputed from the original CSV and matched the historical capstone results.** See the [validation report](KPI_Validation.md).

## Business findings and recommendations

| Observed finding | Suggested business action |
| :--- | :--- |
| November 2011 peaked at 1.16M in revenue | Plan inventory and staffing before observed peak demand; validate against newer history. |
| UK represented 81.97% of cleaned revenue | Monitor market concentration and evaluate opportunities in other markets. |
| Top 10% of customers contributed 61.45% of revenue | Prioritize high-value customer retention and track concentration risk. |
| 65.58% of customers placed multiple orders | Evaluate first-to-second purchase nudges and repeat-buyer engagement. |

### Customer segmentation

| Segment | Customers | Revenue share |
| :--- | ---: | ---: |
| Champions | 699 | 64.45% |
| Regular / Loyal | 1,178 | 24.05% |
| Emerging | 826 | 5.17% |
| At Risk | 1,635 | 6.33% |

The Champions cluster contains about 16% of customers and accounts for 64.45% of purchase revenue. This group comes from the clustering model. The top 10% figure above ranks customers by spending alone.

## Analysis workflow

```mermaid
flowchart LR
    A[Raw invoices] --> B[Data audit and cleaning]
    B --> C[SQL business analysis]
    B --> D[Python EDA and RFM]
    D --> E[Log transform and scaling]
    E --> F[K-Means clustering]
    F --> G[Segment profiles and model]
```

## SQL Server: business analytics

**[View the complete SQL script →](Online_Retail_Analysis.sql)**

20 analyses grouped into core reporting and advanced customer analytics.

| Business questions | SQL techniques |
| :--- | :--- |
| What data quality problems affect revenue? | NULL checks, CASE, DISTINCT, temporary tables |
| How do sales and average order value change? | GROUP BY, aggregations, LAG, running SUM |
| Which products and countries perform best? | PARTITION BY, ROW_NUMBER |
| Which customers generate the most revenue? | CTEs, ranking, cumulative revenue contribution |
| How many customers return, and how quickly? | JOIN, first-purchase dates, cohort retention, order sequencing |
| Which customers should be prioritized? | RFM features, NTILE quintiles, rule-based segmentation |
| Where are cancellations concentrated? | Conditional aggregation, line-level cancellation rates |

The SQL script is a companion to the original Python capstone. Its rule-based RFM segments are separate from the fitted K-Means clusters. The advanced SQL queries have not yet been executed against SQL Server; the reported numerical results above are from the original Python analysis.

## Python: customer segmentation

[Open the original Jupyter notebook, including outputs and charts](Online_Retail_Customer_Segmentation.ipynb).

- Audited missing IDs, duplicates, cancellations and invalid prices or quantities.
- Built Recency, Frequency and Monetary customer features.
- Applied log1p transformation and StandardScaler before K-Means.
- Compared cluster counts from 2 to 6 using silhouette and Davies–Bouldin scores.
- Selected four interpretable marketing groups; exported the fitted model and segment data.

The selected model's silhouette score is **0.3368**; two clusters scored **0.4341**. Four groups were chosen for business interpretability, not maximum silhouette.

## Repository files

| File | Purpose |
| :--- | :--- |
| [Online_Retail_Analysis.sql](Online_Retail_Analysis.sql) | SQL Server business analytics |
| [Online_Retail_Customer_Segmentation.ipynb](Online_Retail_Customer_Segmentation.ipynb) | Original Python code, charts and outputs |
| [Online_Retail_Cluster_Profiles.csv](Online_Retail_Cluster_Profiles.csv) | Aggregated segment metrics |
| [Online_Retail_Customer_Segments.csv](Online_Retail_Customer_Segments.csv) | Customer-level segmentation output |
| [Online_Retail_KMeans_RFM_Model.joblib](Online_Retail_KMeans_RFM_Model.joblib) | Fitted preprocessing and clustering pipeline |
| [Online_Retail_Submission_Report.pdf](Online_Retail_Submission_Report.pdf) | Project methodology and findings |
| [Online_Retail_Customer_Segmentation.pdf](Online_Retail_Customer_Segmentation.pdf) | Notebook report |
| [requirements.txt](requirements.txt) | Python dependencies |
| [KPI_Validation.md](KPI_Validation.md) | Eight independently reproduced original-data KPI checks |
| [reproduce_insights.py](reproduce_insights.py) | Recreate the aggregate KPI report and chart from the original CSV |

## Reproduce the analysis

1. Obtain the original course CSV or the [UCI Online Retail dataset](https://archive.ics.uci.edu/dataset/352/online+retail). The raw 45.6 MB CSV is not included. Save the original-format CSV as `OnlineRetail (3).csv`.
2. **SQL:** import the CSV into `dbo.OnlineRetail` using SQL Server Management Studio (SSMS), following the data types in the SQL script. Execute the full script in one session.
3. **Python:** install dependencies with `pip install -r requirements.txt`. Open the notebook in Jupyter or Colab, provide the dataset and run all cells.
4. **Evidence check:** run `python reproduce_insights.py "OnlineRetail (3).csv"` from the repository root to recreate the KPI report and chart. This is a pandas validation, not a SQL Server execution test.
5. The saved model accepts numeric RFM features, not raw invoice lines. Only load trusted joblib files.

## Analysis limitations

- Historical transactions cover December 2010 to 9 December 2011; the final month is partial.
- Cleaning excludes missing customer IDs, cancellations and nonpositive purchases. Revenue is not net revenue.
- Data import, floating-point arithmetic, SQL collation and software versions may affect exact reproduction.
- Clusters and retrospective cohort patterns are descriptive; marketing recommendations require testing.

---

[Mahesh S · Project portfolio](https://github.com/maheshmk30061999-ai) · [LinkedIn](https://www.linkedin.com/in/mahesh-s-a77529334-mr/)
