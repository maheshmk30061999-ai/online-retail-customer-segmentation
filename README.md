# Online Retail Purchase Analysis & Customer Segmentation

End-to-end retail analytics capstone using Microsoft SQL Server (T-SQL), Python, pandas, visualization, RFM and K-Means clustering.

## Key findings
- 541,909 raw transaction lines; 392,692 valid purchase lines.
- 18,532 distinct orders from 4,338 customers.
- Total cleaned purchase revenue: 8,887,208.89 dataset monetary units.
- Top 10% of customers contributed 61.45% of cleaned revenue.
- Four customer segments: Champions (699), Regular / Loyal (1,178), Emerging (826), At Risk (1,635).
- Champions contributed 64.45% of cleaned revenue.
- Silhouette score: 0.3368 for k=4; k=2 scored 0.4341. Four clusters were selected for business interpretability.

## Workflow
Data audit → cleaning → exploratory analysis → RFM → log1p transformation → StandardScaler → K-Means → cluster profiling and model export.

## Run the project
1. Install dependencies: `pip install -r requirements.txt`.
2. Open `Online_Retail_Customer_Segmentation.ipynb` in Jupyter or Google Colab.
3. Place `OnlineRetail (3).csv` alongside the notebook or upload it when prompted in Colab.
4. Run all cells to reproduce analysis and exports.

## SQL Server analysis

[Online_Retail_Analysis.sql](Online_Retail_Analysis.sql) contains 12 business queries covering data audit, cleaning, KPIs, monthly revenue, country and product performance, customer rankings, repeat purchases, average order value and RFM features using CTEs, joins, aggregations and window functions.

Import the CSV into `dbo.OnlineRetail` in SQL Server Management Studio (SSMS) using the original column names and types described in the script. Run the script in one session. The SQL queries are a companion to the original Python capstone; the published metrics were computed in Python.

## Files
- SQL script: T-SQL business analysis and RFM feature engineering.
- Notebook: original analysis, code, charts and outputs.
- Cluster profiles and customer segments: exported results.
- Joblib model: fitted preprocessing and clustering pipeline; accepts RFM features, not raw invoices. Only load trusted joblib files.
- PDFs: original analysis and submission report.

## Limitations
Historical data (December 2010–December 2011); final month is partial. Missing customer IDs, cancellations and nonpositive purchases are excluded. Currency is not explicitly specified in the source. Clustering does not establish causal marketing impact.

Dataset access: use the original course CSV or the [UCI Online Retail dataset](https://archive.ics.uci.edu/dataset/352/online+retail). The raw 45.6 MB CSV is not included; download the dataset and save it as `OnlineRetail (3).csv` beside the notebook. Results above are from the original capstone.
