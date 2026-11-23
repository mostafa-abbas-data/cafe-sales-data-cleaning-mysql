-- =====================================================================
-- Cafe Sales - Data Cleaning (MySQL 8 / MySQL Workbench)
-- ---------------------------------------------------------------------
-- Raw table    : dirty_cafe_sales  (never modified)
-- Staging table: sales             (exact copy of the raw table)
-- Clean table  : sales2            (all cleaning happens here)
-- Safe to re-run from top to bottom: staging tables are dropped and rebuilt.
--
-- Steps
--   1. Remove duplicates
--   2. Standardize bad values and fix data types
--   3. Handle missing values
--   4. Final checks
-- =====================================================================

USE `cafe sales`;

-- Needed for UPDATE / DELETE without a key in the WHERE clause
-- (MySQL Workbench safe mode, error 1175). Turned back on at the end.
SET SQL_SAFE_UPDATES = 0;


-- =====================================================================
-- 1. STAGING + DUPLICATES
-- =====================================================================
DROP TABLE IF EXISTS sales;
CREATE TABLE sales LIKE dirty_cafe_sales;

INSERT INTO sales
SELECT *
FROM dirty_cafe_sales;

SELECT COUNT(*) AS raw_rows     FROM dirty_cafe_sales;
SELECT COUNT(*) AS staging_rows FROM sales;           -- must match raw_rows

-- sales2 = same columns as `sales` + a helper column row_num
DROP TABLE IF EXISTS sales2;
CREATE TABLE `sales2` (
  `Transaction ID`   text,
  `Item`             text,
  `Quantity`         int DEFAULT NULL,
  `Price Per Unit`   double DEFAULT NULL,
  `Total Spent`      text,
  `Payment Method`   text,
  `Location`         text,
  `Transaction Date` text,
  `row_num`          INT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- row_num = 1 for the first copy of a row, 2 for the second copy, and so on
INSERT INTO sales2
SELECT *,
       ROW_NUMBER() OVER (
           PARTITION BY `Transaction ID`, `Item`, `Quantity`, `Price Per Unit`,
                        `Total Spent`, `Payment Method`, `Location`, `Transaction Date`
       ) AS row_num
FROM sales;

-- Look first: these rows will be deleted
SELECT *
FROM sales2
WHERE row_num > 1;

DELETE
FROM sales2
WHERE row_num > 1;

SELECT COUNT(*) AS rows_after_duplicates FROM sales2;

-- Transaction ID must be unique
SELECT `Transaction ID`, COUNT(*) AS c
FROM sales2
GROUP BY `Transaction ID`
HAVING c > 1;                                         -- expected: 0 rows


-- =====================================================================
-- 2. STANDARDIZE BAD VALUES AND FIX DATA TYPES
-- =====================================================================

-- How many bad values are there in each text column? (just a look)
SELECT SUM(TRIM(`Item`)             IN ('', 'ERROR', 'UNKNOWN')) AS item_bad,
       SUM(TRIM(`Total Spent`)      IN ('', 'ERROR', 'UNKNOWN')) AS total_bad,
       SUM(TRIM(`Payment Method`)   IN ('', 'ERROR', 'UNKNOWN')) AS pay_bad,
       SUM(TRIM(`Location`)         IN ('', 'ERROR', 'UNKNOWN')) AS loc_bad,
       SUM(TRIM(`Transaction Date`) IN ('', 'ERROR', 'UNKNOWN')) AS date_bad
FROM sales2;

-- ERROR / UNKNOWN / blank -> real NULL
UPDATE sales2 SET `Item`             = NULL WHERE TRIM(`Item`)             IN ('', 'ERROR', 'UNKNOWN');
UPDATE sales2 SET `Total Spent`      = NULL WHERE TRIM(`Total Spent`)      IN ('', 'ERROR', 'UNKNOWN');
UPDATE sales2 SET `Payment Method`   = NULL WHERE TRIM(`Payment Method`)   IN ('', 'ERROR', 'UNKNOWN');
UPDATE sales2 SET `Location`         = NULL WHERE TRIM(`Location`)         IN ('', 'ERROR', 'UNKNOWN');
UPDATE sales2 SET `Transaction Date` = NULL WHERE TRIM(`Transaction Date`) IN ('', 'ERROR', 'UNKNOWN');

-- Remove stray spaces from the remaining text values
UPDATE sales2 SET `Item`           = TRIM(`Item`)           WHERE `Item` IS NOT NULL;
UPDATE sales2 SET `Payment Method` = TRIM(`Payment Method`) WHERE `Payment Method` IS NOT NULL;
UPDATE sales2 SET `Location`       = TRIM(`Location`)       WHERE `Location` IS NOT NULL;

-- The numeric / date columns can only be converted AFTER the bad words are gone
ALTER TABLE sales2
  MODIFY `Price Per Unit`   DECIMAL(10,2),
  MODIFY `Total Spent`      DECIMAL(10,2),
  MODIFY `Transaction Date` DATE;

SHOW COLUMNS FROM sales2;


-- =====================================================================
-- 3. MISSING VALUES
-- =====================================================================

-- 3a. Each item should have exactly one price (every row must show 1)
SELECT `Item`, COUNT(DISTINCT `Price Per Unit`) AS prices
FROM sales2
WHERE `Item` IS NOT NULL AND `Price Per Unit` IS NOT NULL
GROUP BY `Item`;

-- 3b. Missing price <- the item's price
UPDATE sales2 t
JOIN (SELECT `Item`, MAX(`Price Per Unit`) AS p
      FROM sales2
      WHERE `Item` IS NOT NULL AND `Price Per Unit` IS NOT NULL
      GROUP BY `Item`) m ON t.`Item` = m.`Item`
SET t.`Price Per Unit` = m.p
WHERE t.`Price Per Unit` IS NULL;

-- 3c. Missing price <- total / quantity
-- (recovers prices for rows where the item is also missing)
UPDATE sales2
SET `Price Per Unit` = `Total Spent` / `Quantity`
WHERE `Price Per Unit` IS NULL
  AND `Total Spent` IS NOT NULL
  AND `Quantity` IS NOT NULL
  AND `Quantity` > 0;

-- 3d. Missing total <- quantity * price
UPDATE sales2
SET `Total Spent` = `Quantity` * `Price Per Unit`
WHERE `Total Spent` IS NULL
  AND `Quantity` IS NOT NULL
  AND `Price Per Unit` IS NOT NULL;

-- 3e. Missing quantity <- total / price
UPDATE sales2
SET `Quantity` = ROUND(`Total Spent` / `Price Per Unit`)
WHERE `Quantity` IS NULL
  AND `Total Spent` IS NOT NULL
  AND `Price Per Unit` IS NOT NULL
  AND `Price Per Unit` > 0;

-- 3f. Missing item <- price, but ONLY for prices that belong to exactly one item
-- (some prices are shared by two items, so those rows must stay NULL)
SELECT `Price Per Unit`, MIN(`Item`) AS item, COUNT(DISTINCT `Item`) AS items_with_this_price
FROM sales2
WHERE `Item` IS NOT NULL AND `Price Per Unit` IS NOT NULL
GROUP BY `Price Per Unit`;

UPDATE sales2 t
JOIN (SELECT `Price Per Unit` AS p, MIN(`Item`) AS item
      FROM sales2
      WHERE `Item` IS NOT NULL AND `Price Per Unit` IS NOT NULL
      GROUP BY `Price Per Unit`
      HAVING COUNT(DISTINCT `Item`) = 1) m ON t.`Price Per Unit` = m.p
SET t.`Item` = m.item
WHERE t.`Item` IS NULL;

-- Payment Method, Location and Transaction Date cannot be calculated from other
-- columns, so they stay NULL. The analysis labels them 'Unknown' with
-- COALESCE(column, 'Unknown'), and ignores NULL dates in time-based questions.


-- =====================================================================
-- 4. FINAL CHECKS
-- =====================================================================
ALTER TABLE sales2
DROP COLUMN row_num;

SELECT COUNT(*) AS clean_rows FROM sales2;

-- What is still missing after cleaning (also documented in the README)
SELECT SUM(`Item` IS NULL)             AS item_null,
       SUM(`Quantity` IS NULL)         AS qty_null,
       SUM(`Price Per Unit` IS NULL)   AS price_null,
       SUM(`Total Spent` IS NULL)      AS total_null,
       SUM(`Payment Method` IS NULL)   AS payment_null,
       SUM(`Location` IS NULL)         AS location_null,
       SUM(`Transaction Date` IS NULL) AS date_null
FROM sales2;

-- Total = Quantity * Price for every row (expected: 0 rows)
SELECT *
FROM sales2
WHERE ABS(`Total Spent` - `Quantity` * `Price Per Unit`) > 0.005;

-- Sane ranges
SELECT MIN(`Quantity`), MAX(`Quantity`),
       MIN(`Total Spent`), MAX(`Total Spent`),
       MIN(`Transaction Date`), MAX(`Transaction Date`)
FROM sales2;

SELECT *
FROM sales2;

-- Turn safe mode back on
SET SQL_SAFE_UPDATES = 1;
