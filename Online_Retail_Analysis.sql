-- ONLINE RETAIL | Business analytics and customer RFM
-- Database: Microsoft SQL Server (T-SQL)
-- Setup: In SSMS, use Tasks > Import Flat File to import OnlineRetail (3).csv
-- into dbo.OnlineRetail in your chosen database, with the original eight columns.
-- Recommended types: InvoiceNo varchar(30), StockCode varchar(50),
-- Description nvarchar(255), Quantity int, InvoiceDate datetime2,
-- UnitPrice decimal(19,6), CustomerID int NULL, Country nvarchar(100).
-- Check date parsing and missing values during import. Execute the entire script
-- in one session. Only temporary tables are created; the raw table is unchanged.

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

-- K-Means clustering is performed in the Python notebook, not in SQL.
-- The original report contains the measured Python metrics. SQL results may
-- differ slightly due to import types, collation, date parsing and rounding.
