# MetroMart Nairobi — Retail Sales & Profitability Analysis (SQL)

## Project Overview
This project analyzes retail transaction data for MetroMart Nairobi, a simulated 5-branch Kenyan supermarket chain (Westlands, Kilimani, CBD, Thika Road, and Ruaka) covering January 2025 to November 2026.

Acting as a Data Analyst reporting to the Head of Retail Operations, I cleaned a messy 6-table relational database in MySQL and answered five core business questions around branch profitability, product margins, Nairobi payday shopping cycles, payment habits, and customer loyalty.

> **Note on Data:** All data in this repository is simulated using `generate_metromart.py` to mirror realistic Nairobi retail patterns (payday spikes, M-PESA dominance, shifting supplier costs, and multi-item baskets) along with data quality issues for SQL cleaning.

## Repository Structure
- `generate_metromart.py` — Python script used to generate the 6 raw CSV files (`branches`, `products`, `product_price_history`, `customers`, `transactions`, and `transaction_items`).
- `metromart_nai1.sql` — Database setup, raw table creation, staging table prep, and full SQL data cleaning pipeline.
- `metromart_nai_analysis1.sql` — Analytical SQL queries answering the 5 stakeholder business questions.

## Data Cleaning Summary
Before running any analysis, all raw tables were copied into staging tables to preserve the original data. Key cleaning steps in `metromart_nai1.sql` included:
- **Deduplication:** Removed exact duplicate records from `transactions` (partitioned by `transaction_id`) and `transaction_items` (partitioned by `line_id`) using `ROW_NUMBER()`.
- **Invalid Quantities:** Filtered out system-glitch line items where `quantity <= 0`.
- **Standardization:** Unified inconsistent M-PESA spellings (`mpesa`, `M-Pesa`, `MPESA`) into `M-PESA`, and trimmed whitespace and standardized casing for customer area names.
- **Blank Handling:** Converted empty `customer_id` strings into `NULL` to clearly distinguish anonymous walk-in shoppers from registered loyalty members.

## Key Business Questions & Findings

### 1. Which branch makes the most profit?
Using a point-in-time join (`LEAD()` window function on `product_price_history`) to match every sale to the exact `unit_cost_kes` active on that date:
- **Top Performing Branch:** Westlands with KES 2,471,853 in total revenue and KES 363,612 in total profit.
- **Lowest Performing Branch:** Ruaka with KES 229,243 in total profit.

### 2. Which product categories sell the most units, and which ones bring in the most profit?
- **Highest Volume:** Staples led in units sold (17,342 units), acting as the primary foot-traffic driver.
- **Highest Profit:** Household generated the most profit (KES 473,894), showing a clear gap between high-volume staples and higher-margin categories.

### 3. How much more revenue do we make per day during the payday window (28th to 5th) compared to the rest of the month?
- **Payday Window (28th–5th):** Average of KES 25,875.56 per day across 193 days.
- **Rest of Month:** Average of KES 10,138.66 per day across 506 days.
- **Takeaway:** Daily revenue jumps by roughly 155% during the payday window.

### 4. Which payment method is used the most, and what is the average spend per transaction for each method?
- **M-PESA:** 6,924 transactions | Avg spend: KES 953.01
- **Card:** 2,162 transactions | Avg spend: KES 962.31
- **Cash:** 1,561 transactions | Avg spend: KES 925.67

### 5. How much revenue comes from loyalty members vs. walk-in shoppers, and who are our top 10 spenders?
- **Loyalty Members:** KES 7,607,365 (75.14% of total revenue)
- **Walk-in Shoppers:** KES 2,516,782 (24.86% of total revenue)
- **Top Spender:** `CUST-0446` from Kilimani with 19 trips and KES 20,813 in total spend.

## Recommendations for Retail Operations
- **Align Inventory and Staffing with Payday:** Increase stock levels for high-volume staples and schedule extra till staff between the 28th and the 5th of every month to capture peak demand without stockouts.
- **Cross-Sell High-Margin Categories:** Use popular low-margin staples (maize meal, milk, sugar) to drive store traffic, and place higher-margin household and personal care items near checkout or in payday bundles.
- **Prioritize M-PESA Uptime and Loyalty Conversion:** With M-PESA driving the majority of transactions, ensure fast, reliable till integration. Consider offering a quick M-PESA-linked sign-up prompt at checkout to convert walk-in shoppers into loyalty members.

## Tools & SQL Concepts Used
- **Database:** MySQL
- **SQL Skills:** CTEs, Window Functions (`ROW_NUMBER`, `LEAD`, `SUM() OVER()`), Point-in-Time Joins, Aggregations, `CASE` Statements, Date Functions (`DAY`), and Data Cleaning/Standardization.
