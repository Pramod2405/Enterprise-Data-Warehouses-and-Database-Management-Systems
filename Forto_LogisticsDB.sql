-- Creating the Database
CREATE DATABASE IF NOT EXISTS Forto_Logistics_DB;
USE Forto_Logistics_DB;

-- ==================== Task 1 ======================
-- 1. INDEPENDENT ENTITIES (Parent Tables)
-- ==========================================
-- Table 1: Clients (Companies booking shipments)
CREATE TABLE Clients (
    Client_ID INT AUTO_INCREMENT PRIMARY KEY,
    Company_Name VARCHAR(100) NOT NULL,
    Contact_Email VARCHAR(100) UNIQUE NOT NULL, -- Constraint: UNIQUE email
    Phone_Number VARCHAR(20),
    Address_City VARCHAR(50) NOT NULL,
    Industry_Sector VARCHAR(50)
);

-- Table 2: Carriers (Shipping lines like Maersk, Airlines like Lufthansa)
CREATE TABLE Carriers (
    Carrier_ID INT AUTO_INCREMENT PRIMARY KEY,
    Carrier_Name VARCHAR(100) NOT NULL,
    Transport_Mode ENUM('Sea', 'Air', 'Rail', 'Road') NOT NULL, -- Constraint: ENUM restricts input
    Global_Alliance VARCHAR(50) -- e.g. "2M Alliance", "Ocean Alliance"
);

-- Table 3: Ports (Locations)
CREATE TABLE Ports (
    Port_ID CHAR(5) PRIMARY KEY, -- using UN/LOCODE (e.g., DEHAM for Hamburg)
    Port_Name VARCHAR(100) NOT NULL,
    Country VARCHAR(50) NOT NULL,
    Is_Customs_Controlled BOOLEAN DEFAULT TRUE -- Constraint: DEFAULT value
);

-- Table 4: Products (Goods being shipped)
CREATE TABLE Products (
    Product_ID INT AUTO_INCREMENT PRIMARY KEY,
    Product_Name VARCHAR(100) NOT NULL,
    SKU_Code VARCHAR(20) UNIQUE NOT NULL,
    Category VARCHAR(50),
    Hazardous_Material BOOLEAN DEFAULT FALSE
);

-- Table 5: Warehouses (Storage locations)
CREATE TABLE Warehouses (
    Warehouse_ID INT AUTO_INCREMENT PRIMARY KEY,
    Location_City VARCHAR(50) NOT NULL,
    Capacity_SQM DECIMAL(10, 2) CHECK (Capacity_SQM > 0), -- Constraint: CHECK positive capacity
    Manager_Name VARCHAR(100)
);

-- Table 6: Containers (Physical units)
CREATE TABLE Containers (
    Container_ID INT AUTO_INCREMENT PRIMARY KEY,
    Serial_Number VARCHAR(15) UNIQUE NOT NULL, -- e.g. MSKU1234567
    Container_Type ENUM('20FT', '40FT', '40HC', 'Reefer') NOT NULL,
    Max_Weight_KG DECIMAL(10, 2) NOT NULL
);

-- ==========================================
-- 2. DEPENDENT ENTITIES (Child Tables)
-- ==========================================

-- Table 7: Vessels (Ships/Planes owned by Carriers)
CREATE TABLE Vessels (
    Vessel_ID INT AUTO_INCREMENT PRIMARY KEY,
    Vessel_Name VARCHAR(100) NOT NULL,
    IMO_Number VARCHAR(20) UNIQUE, -- International Maritime Org number
    Carrier_ID INT,
    FOREIGN KEY (Carrier_ID) REFERENCES Carriers(Carrier_ID) ON DELETE SET NULL
);

-- Table 8: Shipments (The core booking record)
CREATE TABLE Shipments (
    Shipment_ID INT AUTO_INCREMENT PRIMARY KEY,
    Client_ID INT NOT NULL,
    Origin_Port_ID CHAR(5) NOT NULL,
    Dest_Port_ID CHAR(5) NOT NULL,
    Booking_Date DATE NOT NULL,
    Status ENUM('Booked', 'In Transit', 'Customs Hold', 'Delivered') DEFAULT 'Booked',
    Total_Weight_KG DECIMAL(10, 2),
    FOREIGN KEY (Client_ID) REFERENCES Clients(Client_ID),
    FOREIGN KEY (Origin_Port_ID) REFERENCES Ports(Port_ID),
    FOREIGN KEY (Dest_Port_ID) REFERENCES Ports(Port_ID)
);

-- Table 9: Invoices (Financials)
CREATE TABLE Invoices (
    Invoice_ID INT AUTO_INCREMENT PRIMARY KEY,
    Shipment_ID INT NOT NULL,
    Amount DECIMAL(10, 2) NOT NULL CHECK (Amount > 0),
    Currency CHAR(3) DEFAULT 'EUR',
    Due_Date DATE NOT NULL,
    Is_Paid BOOLEAN DEFAULT FALSE,
    FOREIGN KEY (Shipment_ID) REFERENCES Shipments(Shipment_ID)
);

-- Table 10: Tracking_Events (Real-time updates)
CREATE TABLE Tracking_Events (
    Event_ID INT AUTO_INCREMENT PRIMARY KEY,
    Shipment_ID INT NOT NULL,
    Event_Timestamp DATETIME DEFAULT CURRENT_TIMESTAMP,
    Event_Description VARCHAR(255),
    Location VARCHAR(100),
    FOREIGN KEY (Shipment_ID) REFERENCES Shipments(Shipment_ID)
);

-- ==========================================
-- 3. JUNCTION TABLES (Resolving M:N Relationships)
-- ==========================================

-- Relationship 1: Shipments <-> Products (Shipment_Details)
-- A shipment contains many products. a product is in many shipments.
CREATE TABLE Shipment_Details (
    Shipment_ID INT,
    Product_ID INT,
    Quantity INT NOT NULL CHECK (Quantity > 0),
    Unit_Price DECIMAL(10, 2),
    PRIMARY KEY (Shipment_ID, Product_ID), -- Composite PK
    FOREIGN KEY (Shipment_ID) REFERENCES Shipments(Shipment_ID),
    FOREIGN KEY (Product_ID) REFERENCES Products(Product_ID)
);
 
-- Relationship 2: Shipments <-> Carriers (Transport_Legs)
-- A shipment has multiple legs (Truck -> Ship -> Truck), a carrier handles many shipments.
CREATE TABLE Transport_Legs (
    Leg_ID INT AUTO_INCREMENT PRIMARY KEY,
    Shipment_ID INT,
    Carrier_ID INT,
    Leg_Type ENUM('Pre-Carriage', 'Main-Run', 'On-Carriage'),
    Estimated_Duration_Days INT,
    FOREIGN KEY (Shipment_ID) REFERENCES Shipments(Shipment_ID),
    FOREIGN KEY (Carrier_ID) REFERENCES Carriers(Carrier_ID)
);

-- Relationship 3: Warehouses <-> Products (Inventory_Stock)
-- A warehouse stores many products, a product is stored in many warehouses.
CREATE TABLE Inventory_Stock (
    Warehouse_ID INT,
    Product_ID INT,
    Quantity_On_Hand INT DEFAULT 0,
    Last_Updated DATE,
    PRIMARY KEY (Warehouse_ID, Product_ID), -- Composite PK
    FOREIGN KEY (Warehouse_ID) REFERENCES Warehouses(Warehouse_ID),
    FOREIGN KEY (Product_ID) REFERENCES Products(Product_ID)
);

-- Relationship 4: Vessels <-> Containers (Voyage_Manifests)
-- A vessel carries many containers, a container goes on many vessels over time.
CREATE TABLE Voyage_Manifests (
    Manifest_ID INT AUTO_INCREMENT PRIMARY KEY,
    Vessel_ID INT,
    Container_ID INT,
    Voyage_Number VARCHAR(20) NOT NULL,
    Loading_Date DATE,
    FOREIGN KEY (Vessel_ID) REFERENCES Vessels(Vessel_ID),
    FOREIGN KEY (Container_ID) REFERENCES Containers(Container_ID)
);
-- =========================================================================
-- ================= 3NF Examples =========================
# Example 1:
-- Bad Design (SQL):
-- 1. Creating the Unnormalized Table
CREATE TABLE BAD_Shipments (
    Shipment_ID INT PRIMARY KEY,
    Client_Name VARCHAR(50),
    Client_City VARCHAR(50)
);
-- 2. Inserting Data (Notice redundancy: 'Berlin' is repeated)
INSERT INTO BAD_Shipments VALUES (101, 'Siemens', 'Berlin');
INSERT INTO BAD_Shipments VALUES (102, 'Siemens', 'Berlin');

-- 3. The Error: Updating only one shipment
UPDATE BAD_Shipments SET Client_City = 'Munich' WHERE Shipment_ID = 101;

-- 4. Result: Data Inconsistency
SELECT * FROM BAD_Shipments;
-- Result: Siemens is now located in 'Munich' AND 'Berlin' at the same time. 
-- This is an UPDATE ANOMALY.

-- 3NF Solution
UPDATE Clients SET Address_City = 'Munich' WHERE Company_Name = 'Siemens Energy';
-- All shipments linked to Siemens now point to the correct city automatically.

SELECT * from clients;


-- ------------------------------------------------------------------------------
# Example 2:
-- Bad Design (SQL):
-- 1. Create the Unnormalized Table
CREATE TABLE BAD_Shipment_Details (
    Shipment_ID INT,
    Product_ID INT,
    Product_Name VARCHAR(50),
    PRIMARY KEY (Shipment_ID, Product_ID)
);

-- 2. The Error: Trying to add a product without a shipment
INSERT INTO BAD_Shipment_Details (Shipment_ID, Product_ID, Product_Name)
VALUES (NULL, 999, 'Solar Panel');

-- Error Code: 1048. Column 'Shipment_ID' cannot be null.
-- This is an INSERTION ANOMALY. I cannot store a product unless it is shipped.

-- 3NF Solution
INSERT INTO Products (Product_Name, SKU_Code, Category, Hazardous_Material) 
VALUES('Solar Panels', 'NRG-SOL-777', 'Energy', FALSE);
-- Success! The product exists independently.

select * from Products;

-- ===================================== task 2 ===============================

-- ==========================================
-- 1. POPULATING INDEPENDENT TABLES (Parents)
-- ==========================================

-- 1. Clients (I have taken Real-world German/Global companies)
INSERT INTO Clients (Company_Name, Contact_Email, Phone_Number, Address_City, Industry_Sector) VALUES
('Siemens Energy', 'logistics@siemens-energy.com', '+49 30 1234567', 'Berlin', 'Energy'),
('BMW Group', 'supply.chain@bmw.de', '+49 89 9876543', 'Munich', 'Automotive'),
('Zalando SE', 'freight@zalando.de', '+49 30 5555555', 'Berlin', 'E-commerce'),
('Bayer AG', 'logistics@bayer.com', '+49 21 4301111', 'Leverkusen', 'Pharmaceuticals'),
('Bosch GmbH', 'transport@bosch.de', '+49 71 1811000', 'Stuttgart', 'Technology'),
('HelloFresh', 'operations@hellofresh.de', '+49 30 2020202', 'Berlin', 'Food'),
('Adidas AG', 'shipping@adidas.com', '+49 91 3284000', 'Herzogenaurach', 'Retail'),
('Volkswagen AG', 'parts.logistics@vw.com', '+49 53 6190000', 'Wolfsburg', 'Automotive'),
('BASF SE', 'global.trade@basf.com', '+49 62 1600000', 'Ludwigshafen', 'Chemicals'),
('Lidl Stiftung', 'import@lidl.com', '+49 71 3230000', 'Neckarsulm', 'Retail');

select * from Clients;
-- 2. Carriers (Here also I have taken Real Carriers)
INSERT INTO Carriers (Carrier_Name, Transport_Mode, Global_Alliance) VALUES
('Maersk Line', 'Sea', '2M Alliance'),
('Hapag-Lloyd', 'Sea', 'THE Alliance'),
('MSC', 'Sea', '2M Alliance'),
('CMA CGM', 'Sea', 'Ocean Alliance'),
('Lufthansa Cargo', 'Air', 'Star Alliance'),
('DHL Aviation', 'Air', 'None'),
('DB Cargo', 'Rail', 'None'),
('Kuehne+Nagel', 'Road', 'None'),
('Evergreen Marine', 'Sea', 'Ocean Alliance'),
('FedEx Express', 'Air', 'None');

-- 3. Ports (Major global hubs)
INSERT INTO Ports (Port_ID, Port_Name, Country, Is_Customs_Controlled) VALUES
('DEHAM', 'Hamburg Port', 'Germany', TRUE),
('CNSHA', 'Shanghai Port', 'China', TRUE),
('USNYC', 'Port of New York', 'USA', TRUE),
('NLRTM', 'Rotterdam Port', 'Netherlands', TRUE),
('SGSIN', 'Singapore Port', 'Singapore', TRUE),
('JPTYO', 'Tokyo Port', 'Japan', TRUE),
('AEDXB', 'Jebel Ali', 'UAE', TRUE),
('DEBER', 'Berlin Brandenburg Airport', 'Germany', TRUE),
('CNHKG', 'Hong Kong Port', 'China', TRUE),
('BEANT', 'Antwerp Port', 'Belgium', TRUE);

-- 4. Products (Mix of industrial and consumer goods)
INSERT INTO Products (Product_Name, SKU_Code, Category, Hazardous_Material) VALUES
('Car Engines V8', 'AUTO-ENG-001', 'Automotive Parts', FALSE),
('Lithium Batteries', 'ELEC-BAT-099', 'Electronics', TRUE),
('Winter Jackets', 'TEXT-JAC-555', 'Textiles', FALSE),
('Vaccine Coolers', 'PHAR-VAC-101', 'Healthcare', FALSE),
('Industrial Solvents', 'CHEM-SOL-888', 'Chemicals', TRUE),
('Microchips', 'TECH-CHP-333', 'Electronics', FALSE),
('Avocado Pallets', 'FOOD-AVO-444', 'Perishables', FALSE),
('Steel Coils', 'MAT-STL-222', 'Raw Materials', FALSE),
('Running Shoes', 'TEXT-SHO-111', 'Textiles', FALSE),
('Solar Panels', 'NRG-SOL-777', 'Energy', FALSE);

-- 5. Warehouses (Strategic locations)
INSERT INTO Warehouses (Location_City, Capacity_SQM, Manager_Name) VALUES
('Berlin-Spandau', 5000.00, 'Hans Müller'),
('Hamburg-Altenwerder', 12000.00, 'Klaus Schmidt'),
('Munich-Airport', 3500.00, 'Julia Weber'),
('Frankfurt-CargoCity', 8000.00, 'Michael Wagner'),
('Leipzig-Halle', 6000.00, 'Sarah Fischer'),
('Duisburg-Port', 15000.00, 'Thomas Becker'),
('Cologne-Bonn', 4500.00, 'Andreas Hoffmann'),
('Stuttgart-Zuffenhausen', 3000.00, 'Petra Richter'),
('Bremen-Overseas', 9000.00, 'Markus Wolf'),
('Nuremberg-Hub', 4000.00, 'Sabine Klein');

-- 6. Containers (Physical Units)
INSERT INTO Containers (Serial_Number, Container_Type, Max_Weight_KG) VALUES
('MSKU1234567', '40HC', 28000.00),
('HLBU9876543', '20FT', 22000.00),
('MEDU1112223', '40FT', 26000.00),
('CMAC5556667', 'Reefer', 25000.00),
('EGLV9998887', '40HC', 28000.00),
('MAEU4443332', '20FT', 22000.00),
('TCLU7778889', 'Reefer', 25000.00),
('PONU2221115', '40FT', 26000.00),
('NYKU6665554', '40HC', 28000.00),
('OOLU3334441', '20FT', 22000.00);


-- ==========================================
-- 2. POPULATING DEPENDENT TABLES (Children)
-- ==========================================
select * from vessels;
-- 7. Vessels (Linked to Carriers)
INSERT INTO Vessels (Vessel_Name, IMO_Number, Carrier_ID) VALUES
('Madrid Maersk', '9778800', 1),
('Hapag-Lloyd Berlin Express', '9501364', 2),
('MSC Gulsun', '9839430', 3),
('CMA CGM Jacques Saade', '9839179', 4),
('Lufthansa Cargo 777F', 'NULL', 5), -- Planes often don't use IMO, allowed NULL or use ICAO
('Ever Given', '9811000', 9),
('DHL A330', '9822000', 6),
('Maersk Mc-Kinney Moller', '9619907', 1),
('MSC Oscar', '9703291', 3),
('Cosco Shipping Taurus', '9783459', 9);

-- 8. Shipments (The core transactions)
INSERT INTO Shipments (Client_ID, Origin_Port_ID, Dest_Port_ID, Booking_Date, Status, Total_Weight_KG) VALUES
(1, 'DEHAM', 'CNSHA', '2025-10-01', 'Delivered', 15000.00),
(2, 'DEHAM', 'USNYC', '2025-11-05', 'Delivered', 8500.00),
(3, 'CNSHA', 'DEBER', '2025-12-10', 'In Transit', 4500.00),
(4, 'USNYC', 'NLRTM', '2025-12-15', 'Customs Hold', 1200.00),
(5, 'SGSIN', 'DEHAM', '2026-01-05', 'Booked', 22000.00),
(6, 'DEBER', 'USNYC', '2026-01-10', 'In Transit', 3000.00),
(7, 'CNHKG', 'DEHAM', '2025-09-20', 'Delivered', 5000.00),
(8, 'BEANT', 'CNSHA', '2026-01-20', 'Booked', 18000.00),
(9, 'JPTYO', 'NLRTM', '2025-11-25', 'Delivered', 9000.00),
(10, 'AEDXB', 'DEHAM', '2026-01-25', 'Booked', 7500.00);

select * from Shipments;
-- 9. Invoices (Linked to Shipments)
INSERT INTO Invoices (Shipment_ID, Amount, Currency, Due_Date, Is_Paid) VALUES
(1, 1500.00, 'EUR', '2025-10-30', TRUE),
(2, 2200.50, 'USD', '2025-12-05', TRUE),
(3, 3500.00, 'EUR', '2026-01-10', FALSE),
(4, 5000.00, 'USD', '2026-01-15', FALSE),
(5, 4200.00, 'EUR', '2026-02-05', FALSE),
(6, 1200.00, 'EUR', '2026-02-10', FALSE),
(7, 2800.00, 'USD', '2025-10-20', TRUE),
(8, 3100.00, 'EUR', '2026-02-20', FALSE),
(9, 1900.00, 'JPY', '2025-12-25', TRUE),
(10, 2500.00, 'USD', '2026-02-25', FALSE);

-- 10. Tracking_Events (Linked to Shipments)
INSERT INTO Tracking_Events (Shipment_ID, Event_Description, Location) VALUES
(1, 'Container Loaded', 'Hamburg Port'),
(1, 'Vessel Departed', 'Hamburg Port'),
(1, 'Arrived at Destination', 'Shanghai Port'),
(2, 'Customs Cleared', 'Hamburg Port'),
(3, 'Departed Origin', 'Shanghai Port'),
(3, 'Transshipment', 'Singapore Port'),
(4, 'Customs Hold - Doc Check', 'New York Port'),
(5, 'Booking Confirmed', 'Singapore'),
(6, 'Cargo Received at Warehouse', 'Berlin-Spandau'),
(7, 'Delivered to Client', 'Hamburg Warehouse');


-- ==========================================
-- 3. POPULATING JUNCTION TABLES (M:N Links)
-- ==========================================

-- 11. Shipment_Details (Linking Shipments & Products)
INSERT INTO Shipment_Details (Shipment_ID, Product_ID, Quantity, Unit_Price) VALUES
(1, 1, 50, 5000.00), -- 50 Engines in Shipment 1
(1, 6, 200, 150.00), -- 200 Microchips in Shipment 1
(2, 2, 100, 300.00), -- Batteries in Shipment 2
(3, 3, 500, 80.00),  -- Jackets
(4, 5, 20, 200.00),  -- Solvents (Hazardous!)
(5, 8, 10, 1500.00), -- Steel Coils
(6, 4, 30, 600.00),  -- Vaccine Coolers
(7, 9, 1000, 45.00), -- Shoes
(8, 10, 150, 250.00),-- Solar Panels
(9, 7, 500, 5.00),   -- Avocados
(10, 2, 50, 300.00); -- Batteries

select * from Shipment_Details;

-- 12. Transport_Legs (Linking Shipments & Carriers)
INSERT INTO Transport_Legs (Shipment_ID, Carrier_ID, Leg_Type, Estimated_Duration_Days) VALUES
(1, 8, 'Pre-Carriage', 1), -- Truck to Port
(1, 1, 'Main-Run', 30),    -- Sea to Shanghai
(2, 2, 'Main-Run', 14),    -- Sea to NYC
(3, 4, 'Main-Run', 28),
(4, 9, 'Main-Run', 35),
(5, 3, 'Main-Run', 25),
(6, 5, 'Main-Run', 2),     -- Air freight to NYC
(7, 1, 'Main-Run', 32),
(8, 2, 'Main-Run', 40),
(9, 4, 'Main-Run', 20);

-- 13. Inventory_Stock (Linking Warehouses & Products)
INSERT INTO Inventory_Stock (Warehouse_ID, Product_ID, Quantity_On_Hand, Last_Updated) VALUES
(1, 3, 1000, '2026-01-20'), -- Berlin has Jackets
(1, 9, 2000, '2026-01-22'), -- Berlin has Shoes
(2, 1, 50, '2026-01-15'),   -- Hamburg has Engines
(2, 8, 200, '2026-01-10'),
(3, 4, 100, '2026-01-28'),  -- Munich Airport has Vaccines
(4, 6, 5000, '2026-01-25'),
(5, 10, 300, '2026-01-18'),
(6, 5, 1000, '2026-01-05'),
(7, 2, 400, '2026-01-27'),
(8, 7, 10000, '2026-01-28');

-- 14. Voyage_Manifests (Linking Vessels & Containers)
INSERT INTO Voyage_Manifests (Vessel_ID, Container_ID, Voyage_Number, Loading_Date) VALUES
(11, 1, 'VOY-001-EU-AS', '2025-10-01'),
(12, 2, 'VOY-001-EU-AS', '2025-10-01'),
(13, 3, 'VOY-002-EU-US', '2025-11-05'),
(14, 4, 'VOY-003-AS-EU', '2025-12-10'),
(15, 5, 'VOY-004-US-EU', '2025-12-15'),
(16, 6, 'FLT-LH777-01', '2026-01-10'), -- Air "Voyage"
(17, 7, 'VOY-006-AS-EU', '2025-09-20'),
(18, 8, 'VOY-007-EU-AS', '2026-01-20'),
(19, 9, 'VOY-008-JP-EU', '2025-11-25'),
(20, 10, 'VOY-009-UA-EU', '2026-01-25');

-- ======================== Views Creation =========================================

-- =========================================================
-- VIEW 1: SUMMARY VIEW (Client Financial Analysis)
-- =========================================================
CREATE OR REPLACE VIEW View_Client_Financial_Summary AS
SELECT 
    c.Company_Name,
    c.Industry_Sector,
    COUNT(s.Shipment_ID) AS Total_Shipments_Booked,
    SUM(i.Amount) AS Total_Revenue_Generated,
    AVG(s.Total_Weight_KG) AS Avg_Shipment_Weight_KG,
    MAX(s.Booking_Date) AS Last_Booking_Date
FROM Clients c
JOIN Shipments s ON c.Client_ID = s.Client_ID
JOIN Invoices i ON s.Shipment_ID = i.Shipment_ID
GROUP BY c.Client_ID, c.Company_Name, c.Industry_Sector
ORDER BY Total_Revenue_Generated DESC;

select * from view_client_financial_summary;

-- =========================================================
-- VIEW 2: TREND VIEW (Monthly Performance)
-- =========================================================

CREATE OR REPLACE VIEW View_Monthly_Performance_Trend AS
SELECT 
    DATE_FORMAT(s.Booking_Date, '%Y-%m') AS Month_Year,
    COUNT(s.Shipment_ID) AS Total_Shipments,
    SUM(i.Amount) AS Total_Revenue,
    -- Calculating the percentage of High Value shipments (> 3000 EUR)
    SUM(CASE WHEN i.Amount > 3000 THEN 1 ELSE 0 END) AS High_Value_Shipments,
    -- Tracking which transport mode was most popular (simplification via join)
    (SELECT Transport_Mode 
     FROM Carriers ca 
     JOIN Transport_Legs tl ON ca.Carrier_ID = tl.Carrier_ID 
     WHERE tl.Shipment_ID = MIN(s.Shipment_ID) 
     LIMIT 1) AS Dominant_Mode_Sample
FROM Shipments s
JOIN Invoices i ON s.Shipment_ID = i.Shipment_ID
GROUP BY DATE_FORMAT(s.Booking_Date, '%Y-%m')
ORDER BY Month_Year ASC;

select * from view_monthly_performance_trend;

-- ========================================= task 3 (Advanced Queries) ========================================
-- Query 1: End-to-End Logistics Cost Analysis (Multi-Table Join)
-- #To Calculate total revenue per Carrier and Transport Mode

SELECT 
    c.Carrier_Name,
    c.Transport_Mode,
    COUNT(t.Shipment_ID) AS Total_Jobs_Handled,
    SUM(i.Amount) AS Total_Revenue_Generated,
    AVG(i.Amount) AS Average_Cost_Per_Shipment
FROM Carriers c
JOIN Transport_Legs t ON c.Carrier_ID = t.Carrier_ID
JOIN Shipments s ON t.Shipment_ID = s.Shipment_ID
JOIN Invoices i ON s.Shipment_ID = i.Shipment_ID
GROUP BY c.Carrier_Name, c.Transport_Mode
ORDER BY Total_Revenue_Generated DESC;


-- Query 2: Hazardous Cargo Risk Assessment (CASE Expression)
-- # To Classify Shipments by Risk Level based on Hazardous Materials

SELECT 
    s.Shipment_ID,
    cl.Company_Name AS Client,
    p.Product_Name,
    -- Conditional Logic to Flag High Risk Cargo
    CASE 
        WHEN p.Hazardous_Material = 1 THEN 'HIGH RISK - HAZMAT'
        WHEN s.Total_Weight_KG > 20000 THEN 'MEDIUM RISK - HEAVY'
        ELSE 'LOW RISK - STANDARD'
    END AS Operational_Risk_Category
FROM Shipments s
JOIN Shipment_Details sd ON s.Shipment_ID = sd.Shipment_ID
JOIN Products p ON sd.Product_ID = p.Product_ID
JOIN Clients cl ON s.Client_ID = cl.Client_ID;

-- Query 3: High-Value Client Identification (Subquery + HAVING)
-- # To Find Clients whose average shipment value is higher than the global average
SELECT 
    c.Company_Name,
    COUNT(s.Shipment_ID) AS Total_Bookings,
    AVG(i.Amount) AS Client_Avg_Spend
FROM Clients c
JOIN Shipments s ON c.Client_ID = s.Client_ID
JOIN Invoices i ON s.Shipment_ID = i.Shipment_ID
GROUP BY c.Company_Name
HAVING AVG(i.Amount) > (
    -- Subquery: Calculating global average invoice amount
    SELECT AVG(Amount) FROM Invoices
);

-- Query 4: Shipment Ranking by Weight (Window Function)
-- #Ranking shipments by weight within each Origin Port
SELECT 
    s.Shipment_ID,
    p.Port_Name AS Origin_Port,
    s.Total_Weight_KG,
    -- Window Function: Ranks shipments descending by weight, partitioned by Port
    DENSE_RANK() OVER (PARTITION BY s.Origin_Port_ID ORDER BY s.Total_Weight_KG DESC) AS Weight_Rank_In_Port
FROM Shipments s JOIN Ports p ON s.Origin_Port_ID = p.Port_ID;

-- Query 5: Stored Procedure for Invoice Status
-- Query 5: Creating a Stored Procedure to check unpaid invoices for a specific client

DELIMITER //
CREATE PROCEDURE Get_Unpaid_Invoices_By_Client (IN input_client_name VARCHAR(100))
BEGIN
    SELECT 
        i.Invoice_ID,
        s.Shipment_ID,
        i.Amount,
        i.Due_Date,
        DATEDIFF(CURRENT_DATE, i.Due_Date) AS Days_Overdue
    FROM Invoices i
    JOIN Shipments s ON i.Shipment_ID = s.Shipment_ID
    JOIN Clients c ON s.Client_ID = c.Client_ID
    WHERE c.Company_Name = input_client_name 
      AND i.Is_Paid = FALSE;
END //
DELIMITER ;

-- Testing the Procedure 
CALL Get_Unpaid_Invoices_By_Client('Volkswagen AG');

-- ======================================= task 5 ============================
-- =========================================================
-- TASK 5: BEFORE OPTIMIZATION (Inefficient Query)
-- =========================================================

-- 1. To Enable profiling to measure speed
SET profiling = 1;

-- 2. The Slow Query
explain select 
    c.Company_Name, 
    c.Contact_Email,
    (SELECT SUM(i.Amount) 
     FROM Invoices i 
     JOIN Shipments s ON i.Shipment_ID = s.Shipment_ID 
     WHERE s.Client_ID = c.Client_ID AND i.Is_Paid = TRUE) AS Total_Paid_Revenue
FROM Clients c
WHERE c.Company_Name = 'Siemens Energy';

-- 3. Checking the execution time
SHOW PROFILES;

-- =========================================================
-- STRATEGY 1: ADDING AN INDEX
-- =========================================================

-- Creating an index on the filtering column
Create INDEX idx_company_name ON Clients(Company_Name);

-- Running the query again to see the speed improvement (The WHERE clause is now instant)
SELECT * FROM Clients WHERE Company_Name = 'Siemens Energy';
SHOW PROFILES;

-- =========================================================
-- STRATEGY 2: REWRITING JOIN (Removing Subquery)
-- =========================================================
explain SELECT 
    c.Company_Name, 
    c.Contact_Email,
    SUM(i.Amount) AS Total_Paid_Revenue
FROM Clients c
JOIN Shipments s ON c.Client_ID = s.Client_ID
JOIN Invoices i ON s.Shipment_ID = i.Shipment_ID
WHERE c.Company_Name = 'Siemens Energy' AND i.Is_Paid = TRUE
GROUP BY c.Client_ID, c.Company_Name, c.Contact_Email;
SHOW PROFILES;

-- =================================================================================================

SET @@profiling = 1;
SET @@profiling_history_size = 0;
SET @@profiling = 0;
SET @@profiling_history_size = 1000; 

