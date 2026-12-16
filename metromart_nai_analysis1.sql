USE metromart_nairobi;

-- Q1: Which branch makes the most profit?

WITH price_windows AS (
    SELECT
        product_id,
        effective_date,
        LEAD(effective_date) OVER (PARTITION BY product_id ORDER BY effective_date) AS next_effective_date,
        unit_cost_kes
    FROM product_price_history_staging1
)
SELECT
    b1.branch_name,
    SUM(ti2.quantity * ti2.unit_price_kes) AS total_revenue,
    SUM(ti2.quantity * (ti2.unit_price_kes - pw.unit_cost_kes)) AS total_profit
FROM transaction_items_staging2 AS ti2
JOIN transactions_staging2 AS t2
    ON ti2.transaction_id = t2.transaction_id
JOIN branches_staging1 AS b1
    ON t2.branch_id = b1.branch_id
JOIN price_windows AS pw
    ON ti2.product_id = pw.product_id
    AND t2.sale_date >= pw.effective_date
    AND (t2.sale_date < pw.next_effective_date OR pw.next_effective_date IS NULL)
GROUP BY b1.branch_name
ORDER BY total_profit DESC;

-- Q2: Which product categories sell the most units, and which ones bring in the most profit?

WITH price_windows AS (
    SELECT
        product_id,
        effective_date,
        LEAD(effective_date) OVER (PARTITION BY product_id ORDER BY effective_date) AS next_effective_date,
        unit_cost_kes
    FROM product_price_history_staging1
)
SELECT
    p1.category,
    SUM(ti2.quantity) AS total_units_sold,
    SUM(ti2.quantity * ti2.unit_price_kes) AS total_revenue,
    SUM(ti2.quantity * (ti2.unit_price_kes - pw.unit_cost_kes)) AS total_profit
FROM transaction_items_staging2 AS ti2
JOIN transactions_staging2 AS t2
    ON ti2.transaction_id = t2.transaction_id
JOIN products_staging1 AS p1
    ON ti2.product_id = p1.product_id
JOIN price_windows AS pw
    ON ti2.product_id = pw.product_id
    AND t2.sale_date >= pw.effective_date
    AND (t2.sale_date < pw.next_effective_date OR pw.next_effective_date IS NULL)
GROUP BY p1.category
ORDER BY total_profit DESC;

-- Q3: How much more revenue do we make per day during the payday window (28th to 5th) compared to the rest of the month?

WITH daily_revenue AS (
    SELECT
        t2.sale_date,
        CASE
            WHEN DAY(t2.sale_date) >= 28 OR DAY(t2.sale_date) <= 5 THEN 'Payday Window'
            ELSE 'Rest of Month'
        END AS period_type,
        SUM(ti2.quantity * ti2.unit_price_kes) AS total_day_revenue
    FROM transaction_items_staging2 AS ti2
    JOIN transactions_staging2 AS t2
        ON ti2.transaction_id = t2.transaction_id
    GROUP BY t2.sale_date, period_type
)
SELECT
    period_type,
    COUNT(*) AS total_days,
    ROUND(AVG(total_day_revenue), 2) AS avg_daily_revenue
FROM daily_revenue
GROUP BY period_type;

-- Q4: Which payment method is used the most, and what is the average spend per transaction for each method?

WITH txn_totals AS (
    SELECT
        t2.transaction_id,
        t2.payment_method,
        SUM(ti2.quantity * ti2.unit_price_kes) AS txn_spend
    FROM transactions_staging2 AS t2
    JOIN transaction_items_staging2 AS ti2
        ON t2.transaction_id = ti2.transaction_id
    GROUP BY t2.transaction_id, t2.payment_method
)
SELECT
    payment_method,
    COUNT(*) AS total_transactions,
    ROUND(AVG(txn_spend), 2) AS avg_spend_per_txn
FROM txn_totals
GROUP BY payment_method
ORDER BY total_transactions DESC;

-- Q5: How much revenue comes from loyalty members vs walk-ins, and who are our top 10 spenders?

SELECT
    CASE
        WHEN t2.customer_id IS NOT NULL THEN 'loyalty_member'
        ELSE 'walk-in_shopper'
    END AS customer_type,
    SUM(ti2.quantity * ti2.unit_price_kes) AS total_revenue,
    ROUND(
        SUM(ti2.quantity * ti2.unit_price_kes) * 100.0
        / SUM(SUM(ti2.quantity * ti2.unit_price_kes)) OVER (),
        2
    ) AS revenue_pct
FROM transactions_staging2 AS t2
JOIN transaction_items_staging2 AS ti2
    ON t2.transaction_id = ti2.transaction_id
GROUP BY customer_type
ORDER BY total_revenue DESC;

SELECT
    t2.customer_id,
    b1.branch_name AS home_branch,
    COUNT(DISTINCT t2.transaction_id) AS total_trips,
    SUM(ti2.quantity * ti2.unit_price_kes) AS total_spend
FROM transactions_staging2 AS t2
JOIN transaction_items_staging2 AS ti2
    ON t2.transaction_id = ti2.transaction_id
JOIN customers_staging1 AS c1
    ON t2.customer_id = c1.customer_id
JOIN branches_staging1 AS b1
    ON c1.home_branch_id = b1.branch_id
WHERE t2.customer_id IS NOT NULL
GROUP BY t2.customer_id, b1.branch_name
ORDER BY total_spend DESC
LIMIT 10;