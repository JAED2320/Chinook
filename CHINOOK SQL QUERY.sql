USE chinook;
--     OBJECTIVE QUESTIONS -----
-- 1.Does any table have missing values or duplicates? If yes how would you handle it ?

SELECT * FROM album WHERE album_id IS NULL OR title IS NULL OR artist_id IS NULL;
SELECT * FROM artist WHERE artist_id IS NULL OR name IS NULL;
SELECT * FROM customer WHERE customer_id IS NULL OR first_name IS NULL OR last_name IS NULL OR company IS NULL OR address IS NULL OR city IS NULL OR state IS NULL OR country IS NULL OR postal_code IS NULL OR phone IS NULL OR fax IS NULL OR email IS NULL;
SELECT * FROM employee WHERE employee_id IS NULL OR last_name IS NULL OR first_name IS NULL OR title IS NULL OR reports_to IS NULL OR birthdate IS NULL OR  hire_date IS NULL OR address IS NULL OR city IS NULL OR state IS NULL OR country IS NULL OR  postal_code IS NULL OR  phone IS NULL OR fax IS NULL OR email IS NULL;
SELECT * FROM genre WHERE genre_id IS NULL OR name IS NULL;
SELECT * FROM invoice WHERE invoice_id IS NULL OR customer_id IS NULL OR invoice_date IS NULL OR billing_address IS NULL OR billing_city IS NULL OR billing_state IS NULL OR billing_country IS NULL OR billing_postal_code IS NULL OR total IS NULL;
SELECT * FROM invoice_line WHERE invoice_line_id IS NULL OR invoice_id IS NULL OR track_id IS NULL OR unit_price IS NULL OR quantity IS NULL;
SELECT * FROM media_type WHERE media_type_id IS NULL OR name IS NULL;
SELECT * FROM playlist WHERE playlist_id IS NULL OR name IS NULL;
SELECT * FROM playlist_track WHERE playlist_id IS NULL OR track_id IS NULL;
SELECT * FROM track WHERE track_id IS NULL OR name IS NULL OR album_id IS NULL OR media_type_id IS NULL OR genre_id IS NULL OR composer IS NULL OR milliseconds IS NULL OR bytes IS NULL OR unit_price IS NULL;

UPDATE customer SET company = 'Unknown' WHERE company IS NULL;
UPDATE customer SET state = 'Unknown' WHERE state IS NULL;
UPDATE customer SET phone = '+00 0000 0000000' WHERE phone IS NULL;
UPDATE customer SET fax = '+00 0000 0000000' WHERE fax IS NULL;
UPDATE customer SET postal_code = '00000' WHERE postal_code IS NULL;
UPDATE employee SET reports_to = 0 WHERE reports_to IS NULL;
UPDATE track SET composer = 'Unknown' WHERE composer IS NULL;
COMMIT;

-- 2.Find the top-selling tracks and top artist in the USA and identify their most famous genres.

SELECT 
	ar.name  AS artitst_name,
    g.name AS genre_name,
    SUM(i.total) AS total_sales
FROM invoice i
JOIN invoice_line il ON i.invoice_id = il.invoice_id
JOIN track t ON il.track_id = t.track_id
JOIN album al ON t.album_id  = al.album_id
JOIN Artist ar ON al.artist_id = ar.artist_id
JOIN Genre g ON t.genre_id = g.genre_id
WHERE i.billing_country = 'USA'
GROUP BY artitst_name, genre_name
ORDER BY total_sales DESC;

-- 3.What is the customer demographic breakdown (age, gender, location) of Chinook's customer base?

SELECT 
	country,
    city,
    COUNT(*) AS total_customer
FROM customer 
GROUP BY country,city
ORDER BY total_customer DESC;

-- 4.Calculate the total revenue and number of invoices for each country, state, and 

SELECT 
	billing_country,
    billing_state,
    billing_city,
    COUNT(*) AS no_of_sales,
    SUM(total) AS total_sales
FROM invoice 
GROUP BY billing_country, billing_state, billing_city
ORDER BY billing_country ASC, total_sales DESC;

-- 5.Find the top 5 customers by total revenue in each country

WITH top_customer AS (
	SELECT
		c.country,
        c.first_name,
        c.last_name,
        SUM(i.total) AS total_revenue,
        RANK() OVER(PARTITION BY c.country ORDER BY SUM(i.total) DESC) AS rnk
	FROM customer c
    JOIN invoice i ON c.customer_id = i.customer_id
    GROUP BY c.country,c.first_name,c.last_name
)

SELECT 
	country,  
    first_name,
    last_name
FROM top_customer where rnk <= 5
ORDER BY country, total_revenue DESC;

-- 6.Identify the top-selling track for each customer

WITH cust_trk AS (
SELECT 
	c.customer_id, c.first_name, c.last_name,
    SUM(il.quantity) AS total_quantity,
    SUM(i.total) AS total_sales,
    ROW_NUMBER() OVER(PARTITION BY c.customer_id ORDER BY SUM(i.total) DESC) AS sales_rank
FROM customer c 
LEFT JOIN invoice i ON c.customer_id = i.customer_id
LEFT JOIN invoice_line il ON i.invoice_id = il.invoice_id
LEFT JOIN track t ON il.track_id = t.track_id
GROUP BY c.customer_id,c.first_name,c.last_name
)

SELECT 
	customer_id, CONCAT(first_name, ' ', last_name) AS customer_name, total_quantity,total_sales
FROM cust_trk 
WHERE sales_rank = 1
ORDER BY total_sales DESC;

-- 7.Are there any patterns or trends in customer purchasing behavior (e.g., frequency of purchases, preferred payment methods, average order value)?
-- Per customer Purchase frequency

SELECT 
	c.customer_id,
    CONCAT(c.first_name,' ',c.last_name) AS customer_name,
    COUNT(i.invoice_id) AS total_purchases,
    MIN(i.invoice_date) AS first_purchase,
    MAX(i.invoice_date) AS last_purchase,
    DATEDIFF(MAX(i.invoice_date),MIN(i.invoice_date)) AS active_days
FROM customer c 
JOIN invoice i ON c.customer_id = i.customer_id
GROUP BY c.customer_id, customer_name
ORDER BY total_purchases DESC;

-- average order 

SELECT 
	c.customer_id,
    CONCAT(c.first_name,' ',c.last_name) AS customer_name,
    COUNT(i.invoice_id) AS total_orders,
    SUM(i.total) AS total_spent,
    AVG(i.total) AS avg_order_value
FROM customer c 
JOIN invoice i ON c.customer_id = i.customer_id
GROUP BY c.customer_id, customer_name
ORDER BY avg_order_value DESC;

-- 8.What is the customer churn rate?

WITH customer_purchase_history AS (
    SELECT 
        c.customer_id,
        CONCAT(c.first_name, ' ', c.last_name) AS customer_name,
        i.invoice_date,
        LEAD(i.invoice_date) OVER (
            PARTITION BY c.customer_id
            ORDER BY i.invoice_date DESC
        ) AS previous_invoice_date
    FROM customer c
    LEFT JOIN invoice i 
	ON c.customer_id = i.customer_id
),

churned_customers AS (
    SELECT DISTINCT customer_id
    FROM customer_purchase_history
    WHERE previous_invoice_date IS NULL
	OR DATEDIFF(invoice_date, previous_invoice_date) > 180
)

SELECT 
    COUNT(DISTINCT c.customer_id) AS total_customers,
    COUNT(DISTINCT ch.customer_id) AS churned_customers,
    ROUND(
        COUNT(DISTINCT ch.customer_id) * 100.0 /
        COUNT(DISTINCT c.customer_id),
    2) AS churn_rate_percentage
FROM customer c
LEFT JOIN churned_customers ch
ON c.customer_id = ch.customer_id;


-- 9.Calculate the percentage of total sales contributed by each genre in the USA and identify the best-selling genres and artists.

WITH usa_sales AS (
    SELECT 
        g.name AS genre,
        ar.name AS artist,
        SUM(il.unit_price * il.quantity) AS revenue
    FROM invoice i
    JOIN invoice_line il ON i.invoice_id = il.invoice_id
    JOIN track t ON il.track_id = t.track_id
    JOIN genre g ON t.genre_id = g.genre_id
    JOIN album al ON t.album_id = al.album_id
    JOIN artist ar ON al.artist_id = ar.artist_id
    WHERE i.billing_country = 'USA'
    GROUP BY g.name, ar.name
),

genre_totals AS (
    SELECT 
        genre,
        SUM(revenue) AS total_genre_revenue
    FROM usa_sales
    GROUP BY genre
),

overall_total AS (
    SELECT SUM(total_genre_revenue) AS total_revenue
    FROM genre_totals
)

SELECT 
    gt.genre,
    gt.total_genre_revenue,
    ROUND(
        (gt.total_genre_revenue * 100.0) / ot.total_revenue, 
    2) AS percentage_contribution
FROM genre_totals gt
CROSS JOIN overall_total ot
ORDER BY percentage_contribution DESC;

-- 10.Find customers who have purchased tracks from at least 3 different genres

SELECT 
    c.customer_id,
    CONCAT(c.first_name, ' ', c.last_name) AS customer_name,
    COUNT(DISTINCT g.genre_id) AS genre_count
FROM customer c
JOIN invoice i ON c.customer_id = i.customer_id
JOIN invoice_line il ON i.invoice_id = il.invoice_id
JOIN track t ON il.track_id = t.track_id
JOIN genre g ON t.genre_id = g.genre_id
GROUP BY c.customer_id, customer_name
HAVING COUNT(DISTINCT g.genre_id) >= 3
ORDER BY genre_count DESC;

-- 11.Rank genres based on their sales performance in the USA

WITH genre_rank AS (
	SELECT 
		g.name AS genre,
        SUM(i.total) AS total_sales,
        DENSE_RANK() OVER(
			ORDER BY SUM(i.total) DESC
        ) AS rnk
	FROM genre g
    LEFT JOIN track t ON g.genre_id = t.genre_id
    LEFT JOIN invoice_line il ON il.track_id = t.track_id
    LEFT JOIN invoice i ON i.invoice_id = il.invoice_id
    WHERE i.billing_country = 'USA'
    GROUP BY genre
)

SELECT * FROM genre_rank;

-- 12.Identify customers who have not made a purchase in the last 3 months

WITH last_purchase AS (
    SELECT 
        c.customer_id,
        CONCAT(c.first_name, ' ', c.last_name) AS customer_name,
        MAX(i.invoice_date) AS last_purchase_date
    FROM customer c
    LEFT JOIN invoice i 
        ON c.customer_id = i.customer_id
    GROUP BY c.customer_id, customer_name
)

SELECT 
    customer_id,
    customer_name,
    last_purchase_date
FROM last_purchase
WHERE last_purchase_date IS NULL
   OR last_purchase_date < (
        SELECT DATE_SUB(MAX(invoice_date), INTERVAL 3 MONTH)
        FROM invoice
   )
ORDER BY last_purchase_date;


--       SUBJECTIVE QUESTIONS -----------

-- 1.Recommend the three albums from the new record label that should be prioritised for advertising and promotion in the USA based on genre sales analysis.

WITH genre_sales AS (
    SELECT 
        g.genre_id,
        SUM(i.total) AS genre_revenue
    FROM invoice i
    JOIN invoice_line il ON i.invoice_id = il.invoice_id
    JOIN track t ON il.track_id = t.track_id
    JOIN genre g ON t.genre_id = g.genre_id
    WHERE i.billing_country = 'USA'
    GROUP BY g.genre_id
),

top_genres AS (
    SELECT genre_id
    FROM genre_sales
    ORDER BY genre_revenue DESC
    LIMIT 3
),

album_sales AS (
    SELECT 
        al.title AS album,
        ar.name AS artist,
        g.name AS genre,
        SUM(i.total) AS total_sales
    FROM invoice i
    JOIN invoice_line il ON i.invoice_id = il.invoice_id
    JOIN track t ON il.track_id = t.track_id
    JOIN album al ON t.album_id = al.album_id
    JOIN artist ar ON al.artist_id = ar.artist_id
    JOIN genre g ON t.genre_id = g.genre_id
    WHERE i.billing_country = 'USA' AND g.genre_id IN (SELECT genre_id FROM top_genres)
    GROUP BY al.title, ar.name, g.name
)

SELECT *
FROM album_sales
ORDER BY total_sales DESC
LIMIT 3;

-- 2.Determine the top-selling genres in countries other than the USA and identify any commonalities or differences.

WITH genre_sales AS (
    SELECT 
        i.billing_country,
        g.name AS genre,
        SUM(il.unit_price * il.quantity) AS total_sales
    FROM invoice i
    JOIN invoice_line il ON i.invoice_id = il.invoice_id
    JOIN track t ON il.track_id = t.track_id
    JOIN genre g ON t.genre_id = g.genre_id
    WHERE i.billing_country <> 'USA'
    GROUP BY i.billing_country, g.name
),

ranked_genres AS (
    SELECT 
        billing_country,
        genre,
        total_sales,
        RANK() OVER (
            PARTITION BY billing_country 
            ORDER BY total_sales DESC
        ) AS genre_rank
    FROM genre_sales
)

SELECT *
FROM ranked_genres
WHERE genre_rank = 1
ORDER BY billing_country;

-- 3.Customer Purchasing Behavior Analysis: How do the purchasing habits (frequency, basket size, spending amount) of long-term customers differ from those of new customers? What insights can these patterns provide about customer loyalty and retention strategies?

WITH customer_metrics AS (
    SELECT 
        c.customer_id,
        MIN(i.invoice_date) AS first_purchase,
        MAX(i.invoice_date) AS last_purchase,
        COUNT(DISTINCT i.invoice_id) AS total_orders,
        SUM(i.total) AS total_spent,
        AVG(i.total) AS avg_order_value
    FROM customer c
    JOIN invoice i 
        ON c.customer_id = i.customer_id
    GROUP BY c.customer_id
),

customer_type AS (
    SELECT 
        *,
        CASE 
            WHEN DATEDIFF(last_purchase, first_purchase) > 180 THEN 'Long-Term'
            ELSE 'New'
        END AS customer_segment
    FROM customer_metrics
),

basket_size AS (
    SELECT 
        t.customer_id,
        AVG(t.track_count) AS avg_basket_size
    FROM (
        SELECT 
            i.invoice_id,
            i.customer_id,
            COUNT(il.track_id) AS track_count
        FROM invoice i
        JOIN invoice_line il 
            ON i.invoice_id = il.invoice_id
        GROUP BY i.invoice_id, i.customer_id
    ) t
    GROUP BY t.customer_id
)

SELECT 
    ct.customer_segment,
    COUNT(*) AS num_customers,
    AVG(ct.total_orders) AS avg_frequency,
    AVG(ct.avg_order_value) AS avg_order_value,
    AVG(bs.avg_basket_size) AS avg_basket_size
FROM customer_type ct
JOIN basket_size bs ON ct.customer_id = bs.customer_id
GROUP BY ct.customer_segment;

-- 4.Product Affinity Analysis: Which music genres, artists, or albums are frequently purchased together by customers? How can this information guide product recommendations and cross-selling initiatives?

WITH genre_affinity AS (
    SELECT 
        g1.name AS genre_1,
        g2.name AS genre_2,
        COUNT(*) AS purchase_frequency
    FROM invoice_line il1
    JOIN invoice_line il2 ON il1.invoice_id = il2.invoice_id AND il1.track_id < il2.track_id
    JOIN track t1 ON il1.track_id = t1.track_id
    JOIN genre g1 ON t1.genre_id = g1.genre_id
    JOIN track t2 ON il2.track_id = t2.track_id
    JOIN genre g2 ON t2.genre_id = g2.genre_id
    GROUP BY g1.name, g2.name
)

SELECT 
    genre_1,
    genre_2,
    purchase_frequency
FROM genre_affinity
ORDER BY purchase_frequency DESC;

-- 5.Regional Market Analysis: Do customer purchasing behaviors and churn rates vary across different geographic regions or store locations? How might these correlate with local demographic or economic factors?

WITH customer_metrics AS (
    SELECT 
        c.customer_id,
        c.country,
        COUNT(i.invoice_id) AS total_orders,
        AVG(i.total) AS avg_order_value,
        MAX(i.invoice_date) AS last_purchase_date
    FROM customer c
    LEFT JOIN invoice i 
        ON c.customer_id = i.customer_id
    GROUP BY c.customer_id, c.country
),

max_date AS (
    SELECT MAX(invoice_date) AS max_invoice_date
    FROM invoice
),

customer_churn AS (
    SELECT 
        cm.*,
        CASE 
            WHEN cm.last_purchase_date IS NULL
              OR cm.last_purchase_date < DATE_SUB(md.max_invoice_date, INTERVAL 3 MONTH)
            THEN 1
            ELSE 0
        END AS is_churned
    FROM customer_metrics cm
    CROSS JOIN max_date md
)

SELECT 
    country,
    COUNT(*) AS total_customers,
    AVG(total_orders) AS avg_frequency,
    AVG(avg_order_value) AS avg_order_value,
    SUM(is_churned) AS churned_customers,
    ROUND(SUM(is_churned) * 100.0 / COUNT(*), 2) AS churn_rate
FROM customer_churn
GROUP BY country
ORDER BY churn_rate DESC;

-- 6.Customer Risk Profiling: Based on customer profiles (age, gender, location, purchase history), which customer segments are more likely to churn or pose a higher risk of reduced spending? What factors contribute to this risk?

WITH customer_metrics AS (
    SELECT 
        c.customer_id,
        c.first_name,
        c.last_name,
        c.country,
        COUNT(i.invoice_id) AS total_orders,
        SUM(i.total) AS total_spent,
        MAX(i.invoice_date) AS last_purchase_date,
        DATEDIFF(
            (SELECT MAX(invoice_date) FROM invoice),
            MAX(i.invoice_date)
        ) AS days_since_last_purchase
    FROM customer c
    LEFT JOIN invoice i ON c.customer_id = i.customer_id
    GROUP BY c.customer_id, c.first_name, c.last_name, c.country
),

risk_profile AS (
    SELECT *,
        CASE 
            WHEN days_since_last_purchase > 180 THEN 'High Risk'
            WHEN days_since_last_purchase BETWEEN 90 AND 180 THEN 'Medium Risk'
            ELSE 'Low Risk'
        END AS risk_level,
        CASE 
            WHEN total_orders <= 3 THEN 'Low Frequency'
            WHEN total_orders BETWEEN 4 AND 10 THEN 'Medium Frequency'
            ELSE 'High Frequency'
        END AS frequency_segment,
        CASE 
            WHEN total_spent < 20 THEN 'Low Value'
            WHEN total_spent BETWEEN 20 AND 100 THEN 'Medium Value'
            ELSE 'High Value'
        END AS value_segment
    FROM customer_metrics
)

SELECT 
    customer_id,
    first_name,
    last_name,
    country,
    total_orders,
    total_spent,
    days_since_last_purchase,
    risk_level,
    frequency_segment,
    value_segment
FROM risk_profile
ORDER BY days_since_last_purchase DESC;

-- 7.Customer Lifetime Value Modeling: How can you leverage customer data (tenure, purchase history, engagement) to predict the lifetime value of different customer segments? This could inform targeted marketing and loyalty program strategies. Can you observe any common characteristics or purchase patterns among customers who have stopped purchasing?

WITH customer_analysis AS (
    SELECT 
        c.customer_id,
        c.first_name,
        c.last_name,
        c.country,
        MIN(i.invoice_date) AS first_purchase,
        MAX(i.invoice_date) AS last_purchase,
        COUNT(i.invoice_id) AS total_orders,
        SUM(i.total) AS total_revenue,
        DATEDIFF(MAX(i.invoice_date), MIN(i.invoice_date)) AS lifespan_days,
        DATEDIFF(
            (SELECT MAX(invoice_date) FROM invoice),
            MAX(i.invoice_date)
        ) AS days_inactive
    FROM customer c LEFT JOIN invoice i ON c.customer_id = i.customer_id
    GROUP BY c.customer_id, c.first_name, c.last_name, c.country
)

SELECT 
    customer_id,
    first_name,
    last_name,
    country,
    total_orders,
    total_revenue,
    lifespan_days,
    days_inactive,
    total_revenue / NULLIF(total_orders, 0) AS avg_order_value,
    total_orders / NULLIF(lifespan_days / 30.0, 0) AS purchase_frequency,
    (total_revenue / NULLIF(total_orders, 0)) *
    (total_orders / NULLIF(lifespan_days / 30.0, 0)) *
    (lifespan_days / 30.0) AS estimated_clv,
    CASE 
        WHEN (total_revenue) > 100 THEN 'High Value'
        WHEN (total_revenue) BETWEEN 50 AND 100 THEN 'Medium Value'
        ELSE 'Low Value'
    END AS clv_segment,
    CASE 
        WHEN days_inactive > 180 THEN 'Churned (High Risk)'
        WHEN days_inactive BETWEEN 90 AND 180 THEN 'At Risk'
        ELSE 'Active'
    END AS customer_status,
    CASE 
        WHEN total_orders <= 3 THEN 'Low Frequency'
        WHEN total_orders BETWEEN 4 AND 10 THEN 'Medium Frequency'
        ELSE 'High Frequency'
    END AS frequency_segment
FROM customer_analysis
ORDER BY estimated_clv DESC;

-- 8.If data on promotional campaigns (discounts, events, email marketing) is available, how could you measure their impact on customer acquisition, retention, and overall sales?

WITH campaign_window AS (
    SELECT 
        DATE('2013-01-01') AS start_date,
        DATE('2013-03-31') AS end_date
),

customer_activity AS (
    SELECT 
        c.customer_id,
        i.invoice_date,
        i.total,
        MIN(i.invoice_date) OVER (PARTITION BY c.customer_id) AS first_purchase_date,
        MAX(i.invoice_date) OVER (PARTITION BY c.customer_id) AS last_purchase_date
    FROM customer c
    LEFT JOIN invoice i  ON c.customer_id = i.customer_id
),

classified AS (
    SELECT 
        ca.*,
        cw.start_date,
        cw.end_date,
        CASE 
            WHEN first_purchase_date BETWEEN start_date AND end_date THEN 1
            ELSE 0
        END AS is_new_customer,
        CASE 
            WHEN invoice_date BETWEEN start_date AND end_date THEN total
            ELSE 0
        END AS campaign_sales,
        CASE 
            WHEN invoice_date < start_date THEN 1
            ELSE 0
        END AS pre_activity,
        CASE 
            WHEN invoice_date > end_date THEN 1
            ELSE 0
        END AS post_activity
    FROM customer_activity ca
    CROSS JOIN campaign_window cw
),

final_metrics AS (
    SELECT 
        customer_id,
        MAX(is_new_customer) AS is_new_customer,
        SUM(campaign_sales) AS total_campaign_sales,
        MAX(pre_activity) AS had_pre_activity,
        MAX(post_activity) AS retained_after_campaign
    FROM classified
    GROUP BY customer_id
)

SELECT 
    COUNT(*) AS total_customers,
    SUM(is_new_customer) AS new_customers,
    SUM(retained_after_campaign) AS retained_customers,
    ROUND(
        SUM(retained_after_campaign) * 100.0 / COUNT(*), 
        2
    ) AS retention_rate,
    SUM(total_campaign_sales) AS campaign_revenue,
    AVG(total_campaign_sales) AS avg_revenue_per_customer
FROM final_metrics;

-- 10.How can you alter the "Albums" table to add a new column named "ReleaseYear" of type INTEGER to store the release year of each album?

ALTER TABLE album 
ADD COLUMN ReleaseYear INT(4);

SELECT * FROM album;

-- 11.Chinook is interested in understanding the purchasing behavior of customers based on their geographical location. They want to know the average total amount spent by customers from each country, along with the number of customers and the average number of tracks purchased per customer. Write an SQL query to provide this information.

WITH customer_spending AS (
    SELECT 
        c.customer_id,
        c.country,
        COUNT(il.track_id) AS total_tracks_purchased,
        SUM(i.total) AS total_spent
    FROM customer c
    LEFT JOIN invoice i 
        ON c.customer_id = i.customer_id
    LEFT JOIN invoice_line il 
        ON i.invoice_id = il.invoice_id
    GROUP BY 
        c.customer_id, c.country
)

SELECT 
    country,
    COUNT(customer_id) AS number_of_customers,
    ROUND(AVG(total_spent), 2) AS avg_total_spent_per_customer,
    ROUND(AVG(total_tracks_purchased), 2) AS avg_tracks_per_customer
FROM customer_spending
GROUP BY country
ORDER BY avg_total_spent_per_customer DESC;	
