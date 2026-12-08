-- 1. Fixing the error that occured in  the column while loading the Dataset
--1.1. Checking the dates in the InvoiceDate column that throw error
SELECT TOP 20 InvoiceDate
FROM online_retailraw
WHERE TRY_CONVERT(datetime, InvoiceDate) IS NULL; -- Converting InvoiceDate to datetime data type if conversion fails it will return null values.

-- Converting InvoiceDate(String) to datetime2(british english(en-GB)) where the result of the TRY_CONVERT is null
SELECT TOP 20 InvoiceDate,
       TRY_PARSE(InvoiceDate AS datetime2 USING 'en-GB') AS ParsedDate
FROM online_retailraw
WHERE TRY_CONVERT(datetime, InvoiceDate) IS NULL;

-- Counting the number of dates that are giving null values
SELECT COUNT(*) AS unparseable
FROM online_retailraw
WHERE TRY_PARSE(InvoiceDate AS datetime2 USING 'en-GB') IS NULL;

-- adding a new column InvoiceDateClean(dtype : datetime2) to the table 
ALTER TABLE online_retailraw ADD InvoiceDateClean datetime2;

-- In this Step we Update the new column InvoiceDateClean storing the value returned by TRY_PARSE
UPDATE online_retailraw
SET InvoiceDateClean = TRY_PARSE(InvoiceDate AS datetime2 USING 'en-GB');

-- Returning the Metadata only for online_retailraw 
SELECT * FROM sys.columns WHERE object_id = OBJECT_ID('online_retailraw');

--Display the minimum and the maximun InvoiceDate who was the earliest and the latest to purchase  
SELECT MIN(InvoiceDateClean) AS earliest, MAX(InvoiceDateClean) AS latest
FROM online_retailraw;

/*Data Cleaning
	-- 1. Customer_ID: Select only customers whose ids anr not null 
	-- 2. Invoice: Select only those invoice that donot start with a letter C
	-- 3. Quantity: Select only those rows where the quantity is greater than 0
	-- 4. Price: Select those rows where price in greatre than 0*/
SELECT COUNT(*)
FROM online_retailraw
WHERE Customer_ID IS NOT NULL AND Invoice NOT LIKE 'C%' AND Quantity >0 AND Price >0; 

-- Counting the total no. of rows to check the dataloss
SELECT COUNT(*)
FROM online_retailraw;

-- Creating a viwe in the database for the cleaned data 
CREATE VIEW online_retail_cleaned AS
SELECT *
FROM online_retailraw
WHERE Customer_ID IS NOT NULL AND Invoice NOT LIKE 'C%' AND Quantity >0 AND Price >0;  

SELECT *
FROM online_retail_cleaned;

SELECT MAX(InvoiceDateClean)
FROM online_retail_cleaned;

-- Total products count under each invoice
SELECT 
Invoice,COUNT(Description) AS total_products
FROM online_retail_cleaned
GROUP BY Invoice
ORDER BY Invoice;

-- total no. of transcations per customer
SELECT 
Customer_ID,
COUNT(DISTINCT Invoice) total_invoice
FROM online_retail_cleaned
GROUP BY Customer_ID
ORDER BY Customer_ID;

-- total number of products brought per transaction by each customer
SELECT
Customer_ID,
Invoice,
COUNT(Description) AS total
FROM online_retail_cleaned
GROUP BY Customer_ID,Invoice
ORDER BY Customer_ID;

-- Defining the recency,frequency, monetory values for the dataset And create a view
CREATE VIEW online_retail_rfm AS
SELECT 
	Customer_ID,
	DATEDIFF(day,MAX(InvoiceDateClean),(SELECT DATEADD(day,1,MAX(InvoiceDateClean)) FROM online_retail_cleaned)) AS Recency,
	COUNT(DISTINCT Invoice) AS Frequency,
	SUM(Price*Quantity) AS Monetary
	FROM online_retail_cleaned
GROUP BY Customer_ID;

SELECT * FROM online_retail_rfm;
/* RFM scoring
---- Highest recency value has the lowest score(1)
---- Highest frequency value has the highest score(4)
---- Highest monetary value has the highest score(4)
*/

CREATE VIEW online_retail_rfm_score AS
SELECT 
Customer_ID,
Recency,
Frequency,
Monetary,
NTILE(4) OVER (ORDER BY Recency DESC,Customer_ID) AS R_Score,
NTILE(4) OVER (ORDER BY Frequency,Customer_ID) AS F_Score,
NTILE(4) OVER (ORDER BY Monetary,Customer_ID) AS M_Score
FROM online_retail_rfm;


SELECT * FROM online_retail_rfm_score;

/* Segmenting the customers in to 5 groups 
	-- Champions : R_score = H,F_score = H, M_score = H 
	-- Loyal Customers : R_score = M-H,F_score = H, M_score = M-H 
	-- New Customers : R_score = H,F_score = M-L 
	-- At risk Customers : R_score = L,F_score = H, M_score = H 
	-- Lost\Hibernating : R_score = L,F_score = L, M_score = L
*/
CREATE VIEW online_retail_segments AS
SELECT
Customer_ID,
Recency,
Frequency,
Monetary,
R_Score,
F_Score,
M_Score,
CASE 
	WHEN R_Score >= 3 AND F_Score >=3 AND M_Score >= 3 THEN 'Champions'
	WHEN R_Score >=2 AND  F_Score >=3 AND M_Score >=2 THEN 'Loyal Customers'
	WHEN R_Score >=3 AND F_Score <=2  THEN 'New Customers'
	WHEN R_Score < =2 AND (F_Score >= 3 OR M_Score >= 3) THEN 'At-Risk Customers'
	ELSE 'Lost Customers'
END Segments
FROM online_retail_rfm_score;

SELECT 
Segments,
COUNT(Segments) AS Count 
FROM online_retail_segments
GROUP BY Segments;

