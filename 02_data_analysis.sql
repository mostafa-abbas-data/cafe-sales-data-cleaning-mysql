-- =====================================================================
-- Cafe Sales - Descriptive Analysis (MySQL 8 / MySQL Workbench)
-- ---------------------------------------------------------------------
-- Run 01_data_cleaning.sql first. All queries use the clean table: sales2
--
-- Note on missing values:
--   * Item / Payment Method / Location that could not be recovered are NULL.
--     They are shown as 'Unknown' with COALESCE.
--   * Rows with a NULL Transaction Date are left out of time-based questions.
--   * SUM and AVG ignore NULL values automatically.
-- =====================================================================

USE `cafe sales`;

SELECT *
FROM sales2
LIMIT 10;


-- =====================================================================
-- Sales Overview
-- =====================================================================

-- Question 1: What are the total revenue, total number of transactions,
--             and average transaction value?
SELECT SUM(`Total Spent`)           AS total_revenue,
       COUNT(*)                     AS total_transactions,
       ROUND(AVG(`Total Spent`), 2) AS avg_transaction_value
FROM sales2;


-- Question 2: What are the total revenue and units sold for each product?
--             What percentage of total revenue does each product contribute?
SELECT COALESCE(Item, 'Unknown')      AS item_name,
       SUM(Quantity)                  AS total_units,
       SUM(`Total Spent`)             AS product_revenue,
       ROUND(SUM(`Total Spent`) / (SELECT SUM(`Total Spent`) FROM sales2) * 100, 2)
                                      AS revenue_percentage
FROM sales2
GROUP BY item_name
ORDER BY product_revenue DESC;


-- Question 3: What are the top 3 products by units sold?
--             What are the top 3 products by revenue?
--             Are the top-selling products the same as the highest-revenue products?
-- (Rows with an unknown item are excluded, so 'Unknown' is not ranked as a product.)

-- 3a) Top 3 by units sold
SELECT Item,
       SUM(Quantity) AS total_units
FROM sales2
WHERE Item IS NOT NULL
GROUP BY Item
ORDER BY total_units DESC
LIMIT 3;

-- 3b) Top 3 by revenue
SELECT Item,
       SUM(`Total Spent`) AS total_revenue
FROM sales2
WHERE Item IS NOT NULL
GROUP BY Item
ORDER BY total_revenue DESC
LIMIT 3;
-- Compare the two lists: the same names mean the best sellers are also the top earners.


-- Question 4: What is the total revenue for each payment method and each location?

-- 4a) By payment method
SELECT COALESCE(`Payment Method`, 'Unknown') AS payment_method_name,
       SUM(`Total Spent`)                    AS total_revenue
FROM sales2
GROUP BY payment_method_name
ORDER BY total_revenue DESC;

-- 4b) By location
SELECT COALESCE(Location, 'Unknown') AS location_name,
       SUM(`Total Spent`)            AS total_revenue
FROM sales2
GROUP BY location_name
ORDER BY total_revenue DESC;


-- =====================================================================
-- Sales Over Time
-- =====================================================================

-- Question 5: What are the monthly revenue and transaction counts?
--             What is the cumulative revenue over time (window function)?

-- 5a) Monthly revenue and transactions
SELECT YEAR(`Transaction Date`)  AS sales_year,
       MONTH(`Transaction Date`) AS sales_month,
       SUM(`Total Spent`)        AS monthly_revenue,
       COUNT(*)                  AS total_transactions
FROM sales2
WHERE `Transaction Date` IS NOT NULL
GROUP BY YEAR(`Transaction Date`), MONTH(`Transaction Date`)
ORDER BY sales_year, sales_month;

-- 5b) Cumulative revenue (running total month by month)
WITH monthly_sales AS (
    SELECT YEAR(`Transaction Date`)  AS sales_year,
           MONTH(`Transaction Date`) AS sales_month,
           SUM(`Total Spent`)        AS monthly_revenue,
           COUNT(*)                  AS total_transactions
    FROM sales2
    WHERE `Transaction Date` IS NOT NULL
    GROUP BY YEAR(`Transaction Date`), MONTH(`Transaction Date`)
)
SELECT sales_year,
       sales_month,
       monthly_revenue,
       total_transactions,
       SUM(monthly_revenue) OVER (ORDER BY sales_year, sales_month) AS cumulative_revenue
FROM monthly_sales;


-- Question 6: Which day of the week generates the highest sales?
SELECT DAYNAME(`Transaction Date`) AS day_name,
       SUM(`Total Spent`)          AS total_revenue,
       COUNT(*)                    AS total_transactions
FROM sales2
WHERE `Transaction Date` IS NOT NULL
GROUP BY DAYNAME(`Transaction Date`)
ORDER BY total_revenue DESC;
