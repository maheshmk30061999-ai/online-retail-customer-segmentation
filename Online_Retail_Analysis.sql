-- ============================================================================
-- ONLINE RETAIL | SQL SERVER ANALYTICS PORTFOLIO
-- 20 analyses: Data quality, performance, customer behaviour and segmentation
-- ============================================================================
-- Database: Microsoft SQL Server (T-SQL)
-- Setup: In SSMS, use Tasks > Import Flat File to import OnlineRetail (3).csv
-- into dbo.OnlineRetail in your chosen database, with the original eight columns.
-- Recommended types: InvoiceNo varchar(30), StockCode varchar(50),
-- Description nvarchar(255), Quantity int, InvoiceDate datetime2,
-- UnitPrice decimal(19,6), CustomerID int NULL, Country nvarchar(100).
-- Check date parsing and missing values during import. Execute the entire script
-- in one session. Only temporary tables are created; the raw table is unchanged.

-- ============================================================================
-- CORE ANALYTICS AND RFM FEATURES
-- ============================================================================

-- 1. Raw data quality (categories can overlap)
SELECT COUNT_BIG(*) AS RawLines,
       SUM(CASE WHEN CustomerID IS NULL THEN 1 ELSE 0 END) AS MissingCustomerIDs,
       SUM(CASE WHEN Description IS NULL THEN 1 ELSE 0 END) AS MissingDescriptions,
       SUM(CASE WHEN InvoiceNo LIKE 'C%' THEN 1 ELSE 0 END) AS CancellationLines,
       SUM(CASE WHEN Quantity <= 0 THEN 1 ELSE 0 END) AS NonPositiveQuantity,
       SUM(CASE WHEN UnitPrice <= 0 THEN 1 ELSE 0 END) AS NonPositivePrice
FROM dbo.OnlineRetail;

-- 2. Clean and deduplicate valid purchase lines
DROP TABLE IF EXISTS #Purchases;
SELECT DISTINCT InvoiceNo, StockCode, Description, Quantity, InvoiceDate,
       UnitPrice, CustomerID, Country,
       CAST(Quantity * CAST(UnitPrice AS decimal(19,6)) AS decimal(28,6)) AS Revenue
INTO #Purchases
FROM dbo.OnlineRetail
WHERE CustomerID IS NOT NULL AND Description IS NOT NULL
      AND InvoiceDate IS NOT NULL AND InvoiceNo IS NOT NULL
      AND InvoiceNo NOT LIKE 'C%' AND Quantity > 0 AND UnitPrice > 0;

-- 3. Overall KPIs
SELECT COUNT(*) AS ValidPurchaseLines,
       COUNT(DISTINCT InvoiceNo) AS DistinctInvoices,
       COUNT(DISTINCT CustomerID) AS Customers,
       ROUND(SUM(Revenue), 2) AS PurchaseRevenue
FROM #Purchases;

-- 4. Monthly revenue (December 2011 is a partial month)
SELECT YEAR(InvoiceDate) AS SalesYear, MONTH(InvoiceDate) AS SalesMonth,
       ROUND(SUM(Revenue), 2) AS Revenue
FROM #Purchases
GROUP BY YEAR(InvoiceDate), MONTH(InvoiceDate)
ORDER BY SalesYear, SalesMonth;

-- 5. Country-wise performance
SELECT Country, COUNT(DISTINCT CustomerID) AS Customers,
       ROUND(SUM(Revenue), 2) AS Revenue
FROM #Purchases
GROUP BY Country
ORDER BY Revenue DESC;

-- 6. Top 10 products by revenue
SELECT TOP (10) Description, SUM(CAST(Quantity AS bigint)) AS UnitsSold,
       ROUND(SUM(Revenue), 2) AS Revenue
FROM #Purchases
GROUP BY Description
ORDER BY Revenue DESC, Description;

-- 7. Top 10 customers by revenue
WITH CustomerRevenue AS (
    SELECT CustomerID, SUM(Revenue) AS Revenue
    FROM #Purchases
    GROUP BY CustomerID
)
SELECT TOP (10) CustomerID, ROUND(Revenue, 2) AS Revenue
FROM CustomerRevenue
ORDER BY Revenue DESC, CustomerID;

-- 8. Average order value; each customer/invoice pair is one order
DROP TABLE IF EXISTS #Orders;
SELECT CustomerID, InvoiceNo, SUM(Revenue) AS OrderValue,
       MAX(InvoiceDate) AS LastPurchaseDate
INTO #Orders
FROM #Purchases
GROUP BY CustomerID, InvoiceNo;

SELECT COUNT(*) AS Orders, ROUND(AVG(OrderValue), 2) AS AverageOrderValue
FROM #Orders;

-- 9. Repeat purchase rate
WITH CustomerOrders AS (
    SELECT CustomerID, COUNT(*) AS OrderCount
    FROM #Orders GROUP BY CustomerID
)
SELECT COUNT(*) AS Customers,
       SUM(CASE WHEN OrderCount > 1 THEN 1 ELSE 0 END) AS RepeatCustomers,
       ROUND(100.0 * SUM(CASE WHEN OrderCount > 1 THEN 1 ELSE 0 END)
           / NULLIF(COUNT(*), 0), 2) AS RepeatCustomerPct
FROM CustomerOrders;

-- 10. Revenue contribution from the top 10% of customers
WITH CustomerRevenue AS (
    SELECT CustomerID, SUM(Revenue) AS Revenue
    FROM #Purchases GROUP BY CustomerID
), Ranked AS (
    SELECT CustomerID, Revenue,
           ROW_NUMBER() OVER (ORDER BY Revenue DESC, CustomerID) AS RevenueRank,
           COUNT(*) OVER () AS TotalCustomers
    FROM CustomerRevenue
)
SELECT ROUND(100.0 * SUM(CASE WHEN RevenueRank <= CEILING(TotalCustomers * 0.1)
                             THEN Revenue ELSE 0 END)
              / NULLIF(SUM(Revenue), 0), 2) AS Top10PercentRevenueShare
FROM Ranked;

-- 11. RFM features for customer segmentation
-- Match the capstone's elapsed full days from the midnight snapshot.
DECLARE @Snapshot datetime2 = (SELECT DATEADD(day, 1, CAST(MAX(InvoiceDate) AS date))
                               FROM #Purchases);
DROP TABLE IF EXISTS #RFM;
SELECT CustomerID,
       DATEDIFF_BIG(second, MAX(LastPurchaseDate), @Snapshot) / 86400 AS Recency,
       COUNT(*) AS Frequency, ROUND(SUM(OrderValue), 2) AS Monetary
INTO #RFM
FROM #Orders
GROUP BY CustomerID;

SELECT * FROM #RFM ORDER BY Monetary DESC, CustomerID;

-- 12. JOIN: customer RFM profile with order-level details
SELECT o.CustomerID, o.InvoiceNo, ROUND(o.OrderValue, 2) AS OrderValue,
       r.Recency, r.Frequency, r.Monetary
FROM #Orders AS o
INNER JOIN #RFM AS r ON o.CustomerID = r.CustomerID
ORDER BY o.CustomerID, o.InvoiceNo;


-- ============================================================================
-- ADVANCED BUSINESS ANALYTICS
-- ============================================================================

-- 13. Month-over-month revenue growth and running total
-- The final month is incomplete; its growth rate is deliberately NULL.
WITH Monthly AS (
    SELECT DATEFROMPARTS(YEAR(InvoiceDate), MONTH(InvoiceDate), 1) AS SalesMonth,
           SUM(Revenue) AS Revenue
    FROM #Purchases
    GROUP BY DATEFROMPARTS(YEAR(InvoiceDate), MONTH(InvoiceDate), 1)
),
Trends AS (
    SELECT SalesMonth, Revenue,
           LAG(Revenue) OVER (ORDER BY SalesMonth) AS PreviousRevenue,
           SUM(Revenue) OVER (ORDER BY SalesMonth ROWS UNBOUNDED PRECEDING)
               AS RunningRevenue
    FROM Monthly
),
Coverage AS (
    SELECT MIN(CAST(InvoiceDate AS date)) AS FirstDate,
           MAX(CAST(InvoiceDate AS date)) AS LastDate
    FROM #Purchases
)
SELECT t.SalesMonth, ROUND(t.Revenue, 2) AS Revenue,
       ROUND(t.RunningRevenue, 2) AS CumulativeRevenue,
       CASE WHEN t.SalesMonth <= c.FirstDate AND DAY(c.FirstDate) > 1
                 OR EOMONTH(t.SalesMonth) > c.LastDate THEN 'Partial'
            ELSE 'Complete' END AS MonthCoverage,
       CASE WHEN EOMONTH(t.SalesMonth) <= c.LastDate
                 AND DATEADD(month, -1, t.SalesMonth) >= c.FirstDate
            THEN ROUND(100.0 * (t.Revenue - t.PreviousRevenue)
                         / NULLIF(t.PreviousRevenue, 0), 2) END AS MoMGrowthPct
FROM Trends AS t CROSS JOIN Coverage AS c
ORDER BY t.SalesMonth;

-- 14. Top three products in each country (rank by revenue)
WITH ProductSales AS (
    SELECT Country, StockCode, SUM(Revenue) AS Revenue,
           SUM(CAST(Quantity AS bigint)) AS UnitsSold
    FROM #Purchases
    GROUP BY Country, StockCode
),
RankedProducts AS (
    SELECT *, ROW_NUMBER() OVER
           (PARTITION BY Country ORDER BY Revenue DESC, StockCode) AS ProductRank
    FROM ProductSales
)
SELECT Country, StockCode, ProductRank, UnitsSold, ROUND(Revenue, 2) AS Revenue
FROM RankedProducts
WHERE ProductRank <= 3
ORDER BY Country, ProductRank;

-- 15. Pareto analysis: cumulative customer revenue contribution
WITH RankedCustomers AS (
    SELECT CustomerID, Monetary,
           ROW_NUMBER() OVER (ORDER BY Monetary DESC, CustomerID) AS CustomerRank,
           COUNT(*) OVER () AS CustomerCount,
           SUM(Monetary) OVER () AS TotalRevenue,
           SUM(Monetary) OVER (ORDER BY Monetary DESC, CustomerID
                              ROWS UNBOUNDED PRECEDING) AS CumulativeRevenue
    FROM #RFM
)
SELECT CustomerID, CustomerRank, Monetary,
       ROUND(100.0 * CustomerRank / NULLIF(CustomerCount, 0), 2) AS CustomerPct,
       ROUND(100.0 * CumulativeRevenue / NULLIF(TotalRevenue, 0), 2) AS CumulativeRevenuePct
FROM RankedCustomers
ORDER BY CustomerRank;

-- 16. New vs returning monthly customers
-- "New" means first observed purchase in this dataset, not necessarily lifetime first.
WITH FirstPurchase AS (
    SELECT CustomerID, MIN(LastPurchaseDate) AS FirstOrder
    FROM #Orders
    GROUP BY CustomerID
),
CustomerMonths AS (
    SELECT DISTINCT CustomerID,
           DATEFROMPARTS(YEAR(LastPurchaseDate), MONTH(LastPurchaseDate), 1) AS SalesMonth
    FROM #Orders
)
SELECT m.SalesMonth,
       SUM(CASE WHEN m.SalesMonth = DATEFROMPARTS(YEAR(f.FirstOrder), MONTH(f.FirstOrder), 1)
                THEN 1 ELSE 0 END) AS NewCustomers,
       SUM(CASE WHEN m.SalesMonth > DATEFROMPARTS(YEAR(f.FirstOrder), MONTH(f.FirstOrder), 1)
                THEN 1 ELSE 0 END) AS ReturningCustomers,
       COUNT(*) AS ActiveCustomers
FROM CustomerMonths AS m
JOIN FirstPurchase AS f ON f.CustomerID = m.CustomerID
GROUP BY m.SalesMonth
ORDER BY m.SalesMonth;

-- 17. Monthly acquisition cohorts and customer retention
-- Retention = active customers in month N / original cohort size.
-- Only observed activity is returned; absent cohort-month rows mean no activity
-- or a month outside the observation window. Do not treat future months as zero.
WITH FirstPurchase AS (
    SELECT CustomerID, MIN(LastPurchaseDate) AS FirstOrder
    FROM #Orders
    GROUP BY CustomerID
),
Cohorts AS (
    SELECT CustomerID,
           DATEFROMPARTS(YEAR(FirstOrder), MONTH(FirstOrder), 1) AS CohortMonth
    FROM FirstPurchase
),
CohortSize AS (
    SELECT CohortMonth, COUNT(*) AS CohortCustomers
    FROM Cohorts GROUP BY CohortMonth
),
Activity AS (
    SELECT DISTINCT CustomerID,
           DATEFROMPARTS(YEAR(LastPurchaseDate), MONTH(LastPurchaseDate), 1) AS ActivityMonth
    FROM #Orders
)
SELECT c.CohortMonth, DATEDIFF(month, c.CohortMonth, a.ActivityMonth) AS MonthIndex,
       a.ActivityMonth, s.CohortCustomers, COUNT(*) AS ActiveCustomers,
       ROUND(100.0 * COUNT(*) / NULLIF(s.CohortCustomers, 0), 2) AS RetentionPct,
       CASE WHEN EOMONTH(a.ActivityMonth) >
                 (SELECT MAX(CAST(InvoiceDate AS date)) FROM #Purchases)
            THEN 'Partial' ELSE 'Complete' END AS MonthCoverage
FROM Cohorts AS c
JOIN Activity AS a ON a.CustomerID = c.CustomerID
JOIN CohortSize AS s ON s.CohortMonth = c.CohortMonth
GROUP BY c.CohortMonth, a.ActivityMonth, s.CohortCustomers
ORDER BY c.CohortMonth, MonthIndex;

-- 18. Time to second order (observed repeat buyers only)
WITH SequencedOrders AS (
    SELECT CustomerID, LastPurchaseDate,
           ROW_NUMBER() OVER (PARTITION BY CustomerID
                              ORDER BY LastPurchaseDate, InvoiceNo) AS OrderNumber
    FROM #Orders
),
PurchaseGap AS (
    SELECT CustomerID,
           MIN(CASE WHEN OrderNumber = 1 THEN LastPurchaseDate END) AS FirstOrder,
           MIN(CASE WHEN OrderNumber = 2 THEN LastPurchaseDate END) AS SecondOrder
    FROM SequencedOrders
    WHERE OrderNumber <= 2
    GROUP BY CustomerID
)
SELECT COUNT(*) AS ObservedRepeatBuyers,
       ROUND(AVG(CAST(DATEDIFF_BIG(second, FirstOrder, SecondOrder)
                      AS decimal(28,6)) / 86400.0), 2) AS AvgDaysToSecondOrder
FROM PurchaseGap
WHERE SecondOrder IS NOT NULL;

-- 19. Cancellation-coded line rate by country (raw data)
-- This is a line-level rate, not a share of cancelled orders or a refund rate.
SELECT Country, COUNT_BIG(*) AS RawLines,
       SUM(CASE WHEN InvoiceNo LIKE 'C%' THEN 1 ELSE 0 END) AS CancellationLines,
       ROUND(100.0 * SUM(CASE WHEN InvoiceNo LIKE 'C%' THEN 1 ELSE 0 END)
                   / NULLIF(COUNT_BIG(*), 0), 2) AS CancellationLinePct
FROM dbo.OnlineRetail
GROUP BY Country
ORDER BY CancellationLinePct DESC, RawLines DESC;

-- 20. SQL-based RFM scoring and rule-based segments
-- NTILE divides ranked customers into approximate quintiles; tie-breaking
-- uses CustomerID for repeatability. These segments are NOT K-Means labels.
WITH Scores AS (
    SELECT CustomerID, Recency, Frequency, Monetary,
           NTILE(5) OVER (ORDER BY Recency DESC, CustomerID) AS RScore,
           NTILE(5) OVER (ORDER BY Frequency ASC, CustomerID) AS FScore,
           NTILE(5) OVER (ORDER BY Monetary ASC, CustomerID) AS MScore
    FROM #RFM
),
Segments AS (
    SELECT *,
           CASE WHEN RScore >= 4 AND FScore >= 4 AND MScore >= 4 THEN 'Champions'
                WHEN RScore <= 2 AND FScore >= 3 THEN 'At Risk'
                WHEN RScore >= 4 AND FScore <= 2 THEN 'Emerging'
                WHEN FScore >= 4 THEN 'Loyal'
                ELSE 'Other' END AS RuleBasedSegment
    FROM Scores
)
SELECT RuleBasedSegment, COUNT(*) AS Customers,
       ROUND(AVG(CAST(Recency AS decimal(19,2))), 2) AS AvgRecency,
       ROUND(AVG(CAST(Frequency AS decimal(19,2))), 2) AS AvgFrequency,
       ROUND(SUM(Monetary), 2) AS Revenue
FROM Segments
GROUP BY RuleBasedSegment
ORDER BY Revenue DESC;

-- K-Means clustering is performed in the Python notebook, not in SQL.
-- The original report contains the measured Python metrics. SQL results may
-- differ slightly due to import types, collation, date parsing and rounding.
