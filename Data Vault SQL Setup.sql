-- =====================================================
-- CREATE DATABASE AND SCHEMA
-- =====================================================

CREATE OR REPLACE DATABASE AGENTIC_DV_DEMO;

USE DATABASE AGENTIC_DV_DEMO;

CREATE OR REPLACE SCHEMA DATA_VAULT;

USE SCHEMA DATA_VAULT;


-- =====================================================
-- HUB TABLES
-- =====================================================

CREATE OR REPLACE TABLE HUB_INVOICE (
    INVOICE_HK STRING,
    INVOICE_NUMBER STRING,
    LOAD_TS TIMESTAMP,
    RECORD_SOURCE STRING
);

CREATE OR REPLACE TABLE HUB_SUPPLIER (
    SUPPLIER_HK STRING,
    SUPPLIER_ID STRING,
    LOAD_TS TIMESTAMP,
    RECORD_SOURCE STRING
);


-- =====================================================
-- LINK TABLE
-- =====================================================

CREATE OR REPLACE TABLE LINK_SUPPLIER_INVOICE (
    LINK_SUPPLIER_INVOICE_HK STRING,
    SUPPLIER_HK STRING,
    INVOICE_HK STRING,
    LOAD_TS TIMESTAMP,
    RECORD_SOURCE STRING
);


-- =====================================================
-- SATELLITE TABLES
-- =====================================================

CREATE OR REPLACE TABLE SAT_INVOICE_DETAILS (
    INVOICE_HK STRING,
    INVOICE_DATE DATE,
    TOTAL_AMOUNT NUMBER(10,2),
    CURRENCY STRING,
    CHARGE_TYPE STRING,
    PHONE_NUMBER STRING,
    LOAD_TS TIMESTAMP,
    RECORD_SOURCE STRING
);

CREATE OR REPLACE TABLE SAT_SUPPLIER_DETAILS (
    SUPPLIER_HK STRING,
    SUPPLIER_NAME STRING,
    COUNTRY STRING,
    SUPPLIER_PHONE STRING,
    LOAD_TS TIMESTAMP,
    RECORD_SOURCE STRING
);


-- =====================================================
-- INSERT HUB DATA
-- =====================================================

INSERT INTO HUB_INVOICE VALUES
('INV001HK','INV-10452','2026-03-01 10:00:00','ERP'),
('INV002HK','INV-10311','2026-02-15 09:00:00','ERP'),
('INV003HK','INV-10187','2026-01-30 08:30:00','ERP'),

('INV004HK','INV-20101','2026-03-02 11:10:00','ERP'),
('INV005HK','INV-20087','2026-02-10 14:30:00','ERP'),

('INV006HK','INV-30121','2026-02-25 09:45:00','ERP'),
('INV007HK','INV-30096','2026-01-28 16:20:00','ERP');


INSERT INTO HUB_SUPPLIER VALUES
('SUP001HK','SUP-347','2025-11-14 12:00:00','MDM'),
('SUP002HK','SUP-458','2025-10-02 10:20:00','MDM'),
('SUP003HK','SUP-562','2025-09-18 09:10:00','MDM');


-- =====================================================
-- INSERT LINK DATA
-- =====================================================

INSERT INTO LINK_SUPPLIER_INVOICE VALUES

-- Supplier 1 invoices (contains anomaly)
('LNK001','SUP001HK','INV001HK','2026-03-01 10:05:00','ERP'),
('LNK002','SUP001HK','INV002HK','2026-02-15 09:05:00','ERP'),
('LNK003','SUP001HK','INV003HK','2026-01-30 08:35:00','ERP'),

-- Supplier 2 invoices (clean history)
('LNK004','SUP002HK','INV004HK','2026-03-02 11:15:00','ERP'),
('LNK005','SUP002HK','INV005HK','2026-02-10 14:35:00','ERP'),

-- Supplier 3 invoices (normal variation)
('LNK006','SUP003HK','INV006HK','2026-02-25 09:50:00','ERP'),
('LNK007','SUP003HK','INV007HK','2026-01-28 16:25:00','ERP');


-- =====================================================
-- INSERT SATELLITE INVOICE DETAILS
-- =====================================================

INSERT INTO SAT_INVOICE_DETAILS VALUES

-- Supplier 1 (Global Freight Services)
-- First invoice intentionally anomalous
('INV001HK','2026-03-01',1967.75,'CAD','Seat Upgrade','+1 416-849-5642','2026-03-01 10:10:00','ERP'),
('INV002HK','2026-02-15',420.50,'CAD','Standard Freight','+1 416-555-1234','2026-02-15 09:10:00','ERP'),
('INV003HK','2026-01-30',398.25,'CAD','Standard Freight','+1 416-555-1234','2026-01-30 08:40:00','ERP'),

-- Supplier 2 (clean history)
('INV004HK','2026-03-02',510.40,'CAD','Standard Freight','+1 604-555-7788','2026-03-02 11:20:00','ERP'),
('INV005HK','2026-02-10',495.10,'CAD','Standard Freight','+1 604-555-7788','2026-02-10 14:40:00','ERP'),

-- Supplier 3 (normal variation)
('INV006HK','2026-02-25',720.60,'CAD','Parts Supply','+1 905-555-9911','2026-02-25 09:55:00','ERP'),
('INV007HK','2026-01-28',685.25,'CAD','Parts Supply','+1 905-555-9911','2026-01-28 16:30:00','ERP');


-- =====================================================
-- INSERT SATELLITE SUPPLIER DETAILS
-- =====================================================

INSERT INTO SAT_SUPPLIER_DETAILS VALUES

('SUP001HK','Global Freight Services','Canada','+1 416-555-1234','2025-11-14 12:10:00','MDM'),
('SUP002HK','Northern Cargo Logistics','Canada','+1 604-555-7788','2025-10-02 10:25:00','MDM'),
('SUP003HK','AeroParts Distribution','Canada','+1 905-555-9911','2025-09-18 09:15:00','MDM');


-- =====================================================
-- VIEW FOR AGENTIC APPLICATION
-- =====================================================

CREATE OR REPLACE VIEW VW_INVOICE_SUPPLIER_CONTEXT AS
SELECT
    hi.INVOICE_NUMBER,
    sid.INVOICE_DATE,
    sid.TOTAL_AMOUNT,
    sid.CURRENCY,
    sid.CHARGE_TYPE,
    sid.PHONE_NUMBER AS INVOICE_PHONE,
    hs.SUPPLIER_ID,
    ssd.SUPPLIER_NAME,
    ssd.COUNTRY,
    ssd.SUPPLIER_PHONE
FROM HUB_INVOICE hi
JOIN LINK_SUPPLIER_INVOICE lsi
    ON hi.INVOICE_HK = lsi.INVOICE_HK
JOIN HUB_SUPPLIER hs
    ON lsi.SUPPLIER_HK = hs.SUPPLIER_HK
JOIN SAT_INVOICE_DETAILS sid
    ON hi.INVOICE_HK = sid.INVOICE_HK
JOIN SAT_SUPPLIER_DETAILS ssd
    ON hs.SUPPLIER_HK = ssd.SUPPLIER_HK;


-- =====================================================
-- TEST QUERY
-- =====================================================

SELECT * 
FROM VW_INVOICE_SUPPLIER_CONTEXT
ORDER BY SUPPLIER_NAME, INVOICE_DATE;