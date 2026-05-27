CREATE TABLE amazon_brazil.customer(
customer_id varchar PRIMARY KEY,
customer_unique_id varchar,
customer_zip_code_prefix integer);

SELECT * FROM amazon_brazil.customer


CREATE TABLE amazon_brazil.orders(
order_id varchar PRIMARY KEY,
customer_id varchar,
order_status varchar,
order_purchase_timestamp timestamp,
order_approved_at timestamp,
order_delivered_carrier_date timestamp,
order_delivered_customer_date timestamp,
order_estimated_delivery_date timestamp);

SELECT * FROM amazon_brazil.orders

CREATE TABLE amazon_brazil.seller(
seller_id varchar PRIMARY KEY,
seller_zip_code_prefix integer);

SELECT * FROM amazon_brazil.seller


CREATE TABLE amazon_brazil.product(
product_id varchar PRIMARY KEY,
product_category_name varchar,
product_name_lenght integer,
product_description_lenght integer,
product_photos_qty integer,
product_weight_g integer,
product_length_cm integer,
product_height_Cm integer,
product_width_cm integer);

SELECT * FROM amazon_brazil.product


CREATE TABLE amazon_brazil.order_items (
order_id VARCHAR,
order_item_id INTEGER,
product_id VARCHAR,
seller_id VARCHAR, -- This is the FK to the Seller table
shipping_limit_date TIMESTAMP,
price NUMERIC(10, 2), 
freight_value NUMERIC(10, 2), 
PRIMARY KEY (order_id, order_item_id) 
);

SELECT * FROM amazon_brazil.order_items


CREATE TABLE amazon_brazil.payments (
order_id VARCHAR,
payment_sequential INTEGER,
payment_type VARCHAR,
payment_installments INTEGER,
payment_value NUMERIC(10, 2), -- Use NUMERIC for currency values
PRIMARY KEY (order_id, payment_sequential)
);

SELECT * FROM amazon_brazil.payments


--ANALYSIS 1
SELECT
payment_type,
ROUND(AVG(payment_value)) AS rounded_avg_payment
FROM
amazon_brazil.payments
GROUP BY
payment_type
ORDER BY
rounded_avg_payment ASC;

SELECT--
payment_type,
-- Calculate percentage: (Count for Type / Total Unique Orders) * 100
ROUND(
(COUNT(DISTINCT order_id) * 100.0) / (SELECT COUNT(DISTINCT order_id) FROM amazon_brazil.orders),1) AS percentage_orders
FROM
amazon_brazil.payments
GROUP BY
payment_type
ORDER BY
percentage_orders DESC;


SELECT--2)Targeted Promotions
p.product_id,
oi.price
FROM
amazon_brazil.product AS p
INNER JOIN
amazon_brazil.order_items AS oi ON p.product_id = oi.product_id
WHERE
    
oi.price BETWEEN 100 AND 500
    
AND p.product_category_name ILIKE '%smart%'
GROUP BY
p.product_id, oi.price 
ORDER BY
oi.price DESC; 


SELECT--TOP 3 MONTHS BY VALUE
-- Extract the month number from the order purchase timestamp
EXTRACT(MONTH FROM o.order_purchase_timestamp) AS month,
-- Sum the price and freight value (total sales) and round to the nearest integer
ROUND(SUM(oi.price + oi.freight_value)) AS total_sales
FROM
amazon_brazil.orders AS o
INNER JOIN
amazon_brazil.order_items AS oi ON o.order_id = oi.order_id
-- Optional: Filter to only include successfully delivered/shipped orders for true sales value
WHERE
o.order_status NOT IN ('canceled', 'unavailable')
GROUP BY
month
ORDER BY
total_sales DESC
LIMIT 3;	


--3)Price Variation
SELECT
p.product_category_name,
-- Calculate the difference between the highest and lowest price
MAX(oi.price) - MIN(oi.price) AS price_difference
FROM
amazon_brazil.product AS p
INNER JOIN
amazon_brazil.order_items AS oi ON p.product_id = oi.product_id
GROUP BY
p.product_category_name
-- Filter the results *after* aggregation using the HAVING clause
HAVING
(MAX(oi.price) - MIN(oi.price)) > 500
ORDER BY
price_difference DESC;


--Payment consistency
SELECT
payment_type,
-- Calculate standard deviation (STDDEV) and round it for a clean report
ROUND(STDDEV(payment_value)::NUMERIC, 2) AS std_deviation
FROM
amazon_brazil.payments
GROUP BY
payment_type
ORDER BY
std_deviation ASC; -- Sort ascending: smallest standard deviation (least variance) first



--Data Quality check
SELECT
product_id,
product_category_name
FROM
amazon_brazil.product
WHERE
-- Condition 1: Check if the category name is missing (NULL)
product_category_name IS NULL
-- Condition 2: Check if the length of the category name is 1 or less
OR LENGTH(product_category_name) <= 1;



--ANALYSIS 2
SELECT
CASE
WHEN p.payment_value <200 THEN 'low value'
WHEN p.payment_value BETWEEN 200 AND 1000 THEN 'medium value'
WHEN p.payment_value >1000 THEN 'high value'
ELSE 'undefined'
END as order_value_segment,
p.payment_type,
COUNT (p.order_id) as count
FROM
amazon_brazil.payments as p
GROUP BY
order_value_segment,
payment_type
ORDER BY 
count DESC;



--Price range and average price for each category
SELECT 
product_category_name,
min(oi.price) as min_price,
max(oi.price) as max_price,
ROUND(AVG(oi.price), 2) AS avg_price
FROM
amazon_brazil.product as p
INNER JOIN
amazon_brazil.order_items as oi ON p.product_id=oi.product_id
GROUP BY
p.product_category_name
ORDER BY
avg_price DESC;



--Identify customers placing multiple orders
SELECT
c.customer_unique_id,
COUNT(o.order_id) AS total_orders
FROM
amazon_brazil.customer AS c
INNER JOIN
amazon_brazil.orders AS o ON c.customer_id = o.customer_id -- Joins customers to orders
GROUP BY
c.customer_unique_id
HAVING
COUNT(o.order_id) > 1 -- Filters to only include customers with more than 1 order
ORDER BY
total_orders DESC;



--Customer categorization 
-- CTE: Calculate total orders for each unique customer
WITH CustomerOrderCounts AS (
SELECT
c.customer_unique_id,
COUNT(o.order_id) AS order_qty
FROM
amazon_brazil.customer AS c
INNER JOIN
amazon_brazil.orders AS o ON c.customer_id = o.customer_id
GROUP BY
c.customer_unique_id)
-- Final SELECT: Apply the loyalty logic and display the results
SELECT
customer_unique_id,
CASE
WHEN order_qty > 4 THEN 'Loyal'                               -- order qty. > 4
WHEN order_qty BETWEEN 2 AND 4 THEN 'Returning'                -- order qty. 2 to 4
WHEN order_qty = 1 THEN 'New – order qty. = 1'               -- order qty. = 1
ELSE 'Other' -- Catches any remaining edge cases (like 0 orders if data was incomplete)
END AS customer_type
FROM
CustomerOrderCounts -- Selects from the temporary table (CTE)
ORDER BY
customer_type, order_qty DESC;



--Top Revenue generating product categories
SELECT
p.product_category_name,
-- Sum of price and freight_value for total revenue, rounded to 2 decimal places
ROUND(SUM(oi.price + oi.freight_value), 2) AS total_revenue
FROM
amazon_brazil.product AS p
INNER JOIN
amazon_brazil.order_items AS oi ON p.product_id = oi.product_id
INNER JOIN
amazon_brazil.orders AS o ON oi.order_id = o.order_id
-- Important: Filter out canceled/unavailable orders for accurate revenue calculation
WHERE
o.order_status NOT IN ('canceled', 'unavailable')
GROUP BY
p.product_category_name
ORDER BY
total_revenue DESC
LIMIT 5; -- Display the top 5 categories as requested



--ANALYSIS 3
--Total sales by season
SELECT
CASE
WHEN EXTRACT(MONTH FROM o.order_purchase_timestamp) IN (3, 4, 5) THEN 'Spring'
WHEN EXTRACT(MONTH FROM o.order_purchase_timestamp) IN (6, 7, 8) THEN 'Summer'
WHEN EXTRACT(MONTH FROM o.order_purchase_timestamp) IN (9, 10, 11) THEN 'Autumn'
ELSE 'Winter'
END AS season,
ROUND(SUM(oi.price + oi.freight_value)) AS total_sales
FROM
amazon_brazil.orders AS o
INNER JOIN
amazon_brazil.order_items AS oi ON o.order_id = oi.order_id
WHERE
o.order_status NOT IN ('canceled', 'unavailable')
GROUP BY
season
ORDER BY
total_sales DESC;



--Products with sales value above average
SELECT
product_id,
SUM(order_item_id) AS total_quantity_sold -- Assuming order_item_id represents quantity sold per order line
FROM
amazon_brazil.order_items
GROUP BY
product_id
HAVING
-- Subquery calculates the overall average quantity sold across ALL products
SUM(order_item_id) > (
SELECT
AVG(total_qty)
FROM (
SELECT
SUM(order_item_id) AS total_qty
FROM
amazon_brazil.order_items
GROUP BY
product_id) AS avg_sales)
ORDER BY
total_quantity_sold DESC;



--Monthly revenue trends for the year 2018
SELECT
-- Format the month as YYYY-MM for clear ordering and display
TO_CHAR(o.order_purchase_timestamp, 'YYYY-MM') AS month,
ROUND(SUM(oi.price + oi.freight_value), 2) AS total_revenue
FROM
amazon_brazil.orders AS o
INNER JOIN
amazon_brazil.order_items AS oi ON o.order_id = oi.order_id
WHERE
-- Filter to only include the target year (2018)
EXTRACT(YEAR FROM o.order_purchase_timestamp) = 2018
AND o.order_status NOT IN ('canceled', 'unavailable')
GROUP BY
month
ORDER BY
month ASC;



--Loyalty segmentation by purchase frequency
WITH CustomerFrequency AS (
SELECT
c.customer_unique_id,
COUNT(o.order_id) AS order_count
FROM
amazon_brazil.customer AS c
INNER JOIN
amazon_brazil.orders AS o ON c.customer_id = o.customer_id
GROUP BY
c.customer_unique_id
)
SELECT
-- Classify customers based on the frequency defined in the prompt
CASE
WHEN cf.order_count BETWEEN 1 AND 2 THEN 'Occasional' -- 1-2 orders
WHEN cf.order_count BETWEEN 3 AND 5 THEN 'Regular'    -- 3-5 orders
WHEN cf.order_count > 5 THEN 'Loyal'                 -- more than 5 orders
ELSE 'Inactive' -- Should be very few, if any
END AS customer_type,
COUNT(cf.customer_unique_id) AS count -- Count of customers in each segment
FROM
CustomerFrequency AS cf
GROUP BY
customer_type
ORDER BY
count DESC;



--High value customer ranking 
WITH CustomerAOV AS (
SELECT
o.customer_id,
AVG(oi.price + oi.freight_value) AS avg_order_value
FROM
amazon_brazil.orders AS o
INNER JOIN
amazon_brazil.order_items AS oi ON o.order_id = oi.order_id
GROUP BY
o.customer_id
)
SELECT
ca.customer_id,
ROUND(ca.avg_order_value, 2) AS avg_order_value,
-- RANK() assigns a rank to each customer based on their AOV (highest is rank 1)
RANK() OVER (ORDER BY ca.avg_order_value DESC) AS customer_rank
FROM
CustomerAOV AS ca
ORDER BY
customer_rank ASC
LIMIT 20; -- Find the top 20 customers as requested



WITH MonthlySales AS (
-- 1. Calculate monthly sales for each product (T2 and T1 will both use this data)
SELECT
oi.product_id,
TO_CHAR(o.order_purchase_timestamp, 'YYYY-MM') AS sale_month,
SUM(oi.price + oi.freight_value) AS monthly_sales_total
FROM
amazon_brazil.orders AS o
INNER JOIN
amazon_brazil.order_items AS oi ON o.order_id = oi.order_id
GROUP BY
1, 2)
SELECT
T1.product_id,
T1.sale_month,
-- Sum the monthly sales total from all joined (prior and current) rows
SUM(T2.monthly_sales_total) AS total_sales
FROM
MonthlySales AS T1  -- The "Current" month's row (what we are summing up to)
INNER JOIN
MonthlySales AS T2  -- The set of "Prior" month's rows to be summed
ON T1.product_id = T2.product_id  -- 1. Ensure we only compare the same product
AND T2.sale_month <= T1.sale_month -- 2. Key: Join months that are less than or equal to the current month
GROUP BY
T1.product_id,
T1.sale_month
ORDER BY
T1.product_id,
T1.sale_month;




--month over month growth rate 
WITH MonthlyPaymentSales AS (
-- 1. Calculate total sales value for each payment method per month (2018)
SELECT
p.payment_type,
TO_CHAR(o.order_purchase_timestamp, 'YYYY-MM') AS sale_month,
SUM(p.payment_value) AS monthly_total
FROM
amazon_brazil.payments AS p
INNER JOIN
amazon_brazil.orders AS o ON p.order_id = o.order_id
WHERE
EXTRACT(YEAR FROM o.order_purchase_timestamp) = 2018
GROUP BY
1, 2)
SELECT
current_month.payment_type,
current_month.sale_month,
current_month.monthly_total,
-- Calculate the month-over-month growth rate
ROUND(
(current_month.monthly_total - prev_month.monthly_total) * 100.0 /
NULLIF(prev_month.monthly_total, 0), -- Safely handle division by zero
2) AS monthly_change
FROM
MonthlyPaymentSales AS current_month

LEFT JOIN MonthlyPaymentSales AS prev_month
-- 2. Join the current month's data to the previous month's data
ON current_month.payment_type = prev_month.payment_type

AND prev_month.sale_month = TO_CHAR(
(current_month.sale_month || '-01')::DATE - INTERVAL '1 month',
'YYYY-MM')
ORDER BY
current_month.payment_type, current_month.sale_month;




















