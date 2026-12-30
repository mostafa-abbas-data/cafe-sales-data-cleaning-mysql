# Cafe Sales: Data Cleaning & Descriptive Analysis with MySQL

A SQL project that takes a deliberately dirty cafe sales table, cleans it step by step, and answers six business questions about revenue, products, payment methods, and sales over time.

**Tools:** MySQL 8, MySQL Workbench

---

## Project Goals

1. Clean a raw table that contains duplicates, placeholder values (`ERROR`, `UNKNOWN`), missing values, and wrong data types.
2. Recover as many missing values as possible using logic, and never invent values that cannot be derived.
3. Analyze the clean data to understand revenue, product performance, and sales trends.

## Repository Structure

```
.
├── 01_data_cleaning.sql    # Builds the clean table `sales2` from the raw table
├── 02_data_analysis.sql    # Six analysis questions
└── README.md
```

## Dataset

Cafe sales transactions, one row per transaction. The raw data is loaded into `dirty_cafe_sales` and is never modified.

**Source:** [Cafe Sales - Dirty Data for Cleaning Training](https://www.kaggle.com/datasets/ahmedmohamed2003/cafe-sales-dirty-data-for-cleaning-training) on Kaggle, used here for educational and portfolio purposes.

| Column | Description |
|---|---|
| Transaction ID | Unique transaction code |
| Item | Product sold |
| Quantity | Units sold |
| Price Per Unit | Price of one unit |
| Total Spent | Quantity x Price Per Unit |
| Payment Method | How the customer paid |
| Location | Where the sale happened |
| Transaction Date | Date of the sale |

## Data Cleaning

The cleaning script works on copies of the raw table (`sales`, then `sales2`) and can be re-run from top to bottom.

| Problem | Fix |
|---|---|
| Possible duplicate rows | Checked with `ROW_NUMBER()` and by Transaction ID uniqueness; none were found, so the table has 9,006 rows before and after this step |
| `ERROR`, `UNKNOWN`, and blank values in text columns | Converted to real `NULL` |
| Extra spaces in text values | Removed with `TRIM` |
| Price, Total, and Date stored with the wrong type | Converted to `DECIMAL(10,2)` and `DATE` |
| Missing Price | Filled from the item's price, or calculated as Total / Quantity |
| Missing Total | Calculated as Quantity x Price |
| Missing Quantity | Calculated as Total / Price |
| Missing Item | Filled from the price, only when that price belongs to exactly one item |
| Missing Payment Method, Location, or Date | Cannot be derived, so they stay `NULL` (shown as `Unknown` in the analysis) |

The script finishes with validation queries: remaining NULLs per column, `Total = Quantity x Price` for every row, and sane value ranges.

The cleaned table keeps all 9,006 rows. Rows are never deleted for missing values; values are only filled when they can be derived.

<!-- Add the remaining NULLs per column here (from the "what is still missing" query at the end of 01_data_cleaning.sql) -->

## Analysis Questions

1. What are the total revenue, number of transactions, and average transaction value?
2. What are the revenue and units sold for each product, and what percentage of revenue does each contribute?
3. What are the top 3 products by units sold and by revenue? Are they the same?
4. What is the revenue for each payment method and each location?
5. What are the monthly revenue and transaction counts, and the cumulative revenue (window function)?
6. Which day of the week generates the highest sales?

## Key Findings

**Revenue overview (Question 1)**
- The 9,006 transactions add up to 80,478.50 in revenue, an average of 8.94 per transaction.

**Products (Questions 2 and 3)**
- Salad earns the most revenue: 17,270, or 21.5% of the total. Sandwich (12,296, 15.3%) and Smoothie (12,132, 15.1%) come next.
- Coffee sells the most units (3,523) but brings in only 8.8% of revenue, since it costs just 2.00 a unit. The top three by units (Coffee, Salad, Tea) are not the top three by revenue (Salad, Sandwich, Smoothie), so units alone do not show which product matters.

**Payment method and location (Question 4)**
- The three known payment methods are almost equal: Digital Wallet 18,530, Cash 18,486, and Credit Card 18,441. In-store (24,598) leads Takeaway (23,868) by about 3%.
- Rows with an unknown payment method (25,021.50) or an unknown location (32,012.50) are the largest single group, so these splits only cover the rows that have a value.

**Sales over time (Questions 5 and 6)**
- Revenue is flat month to month in 2023, between 6,055 and 6,678, and the cumulative revenue reaches 80,478.50 by December.
- Monday is the strongest weekday (11,179 from 1,266 transactions) and Wednesday the weakest (10,527.50), a gap of only about 6%, so no single day stands out.

## How to Run

1. Import the raw CSV into MySQL as the table `dirty_cafe_sales` (MySQL Workbench: *Table Data Import Wizard*) inside a database named `cafe sales`.
2. Run `01_data_cleaning.sql` to create the clean table `sales2`.
3. Run `02_data_analysis.sql` query by query and review the results.

> MySQL Workbench blocks `UPDATE` and `DELETE` statements without a key (error 1175). The cleaning script turns safe mode off at the top and back on at the end.

## Notes

- Missing values were only filled when they could be calculated from other columns of the same row, or from a one-to-one relationship (for example, an item's fixed price).
- Rows with an unknown item are left out of the top-product rankings, and rows with a missing date are left out of the time-based questions.
- Window functions are used only for the cumulative revenue question.
