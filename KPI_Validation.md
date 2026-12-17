# Reproduced KPI checks

Computed directly from the original CSV using pandas. These checks validate the
business definitions used in the SQL companion; they are not SQL Server execution results.

| KPI | Recomputed | Original capstone | Match |
| --- | ---: | ---: | :---: |
| Raw transaction lines | 541,909 | 541,909 | Yes |
| Valid transaction lines | 392,692 | 392,692 | Yes |
| Orders (customer/invoice pairs) | 18,532 | 18,532 | Yes |
| Identified customers | 4,338 | 4,338 | Yes |
| Purchase revenue | 8,887,208.89 | 8,887,208.89 | Yes |
| Top 10% customer revenue share (%) | 61.45 | 61.45 | Yes |
| Average order value | 479.56 | 479.56 | Yes |
| Repeat customer rate (%) | 65.58 | 65.58 | Yes |

## Observed business insights

- Highest complete observed month: **2011-11** (1,156,205.61).
- Largest market: **United Kingdom**, contributing **81.97%** of included revenue.
- Customers with at least two orders: **65.58%**.
- Final December 2011 is incomplete; positive purchases exclude returns and cancellations.
- Revenue uses source monetary units; no currency is inferred.

## Method
Drop exact duplicate lines; retain successful identified purchases with valid dates,
descriptions, positive quantities and prices. Calculate revenue as quantity × unit price.
Count orders by customer/invoice pair. Rank customers by revenue; the highest ceiling(10%)
of customers defines the top-decile share. Differences in SQL import types and collation
may affect SQL Server results.
