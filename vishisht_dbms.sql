/*
===============================================================================
LOST & FOUND MANAGEMENT SYSTEM
CONSOLIDATED DBMS PROJECT — PHASES 1, 2, 3 AND 4
MySQL 8.0+
===============================================================================

PHASE 1: Case study / requirements are represented in the comments and rules:
people, staff, categories, locations, lost/found reports, matching, claims,
verification, custody and handover.

PHASE 2: ER-to-relational implementation: 12 tables, PKs, FKs, UNIQUE and CHECK
constraints.

PHASE 3: Normalized schema and demonstration data. The PDF concludes that all
12 relations satisfy 1NF, 2NF, 3NF and BCNF under the documented FDs.
No separate normalization-only table is created.

PHASE 4: 2 stored procedures, 2 cursor procedures, 2 functions and 2 triggers.

Run the entire script in MySQL Workbench. It is designed to be re-runnable:
database/tables are created only if absent, sample rows use INSERT IGNORE,
and stored programs/triggers are dropped before being recreated.
The selected database name follows the Phase 3 and Phase 4 report:
vishisht_lost_found.
===============================================================================
*/

CREATE DATABASE IF NOT EXISTS vishisht_lost_found;
USE vishisht_lost_found;

-- ============================================================================
-- PHASE 2 + PHASE 3: CREATE THE 12 NORMALIZED TABLES
-- Parent/master tables first
-- ============================================================================

CREATE TABLE IF NOT EXISTS Person (
    Person_ID INT AUTO_INCREMENT PRIMARY KEY,
    First_Name VARCHAR(50) NOT NULL,
    Last_Name VARCHAR(50) NOT NULL,
    Phone VARCHAR(20) NOT NULL,
    Email VARCHAR(120),
    Address_Line VARCHAR(150),
    City VARCHAR(60),
    State VARCHAR(60),
    Postal_Code VARCHAR(12),
    Person_Type VARCHAR(20) NOT NULL DEFAULT 'Reporter',
    Registration_Date DATE NOT NULL DEFAULT (CURRENT_DATE),
    CONSTRAINT chk_person_type
        CHECK (Person_Type IN ('Reporter','Finder','Claimant','Both'))
);

CREATE TABLE IF NOT EXISTS Staff (
    Staff_ID INT AUTO_INCREMENT PRIMARY KEY,
    Full_Name VARCHAR(100) NOT NULL,
    Role VARCHAR(40) NOT NULL,
    Phone VARCHAR(20),
    Email VARCHAR(120),
    Employment_Status VARCHAR(15) NOT NULL DEFAULT 'Active',
    Department VARCHAR(60),
    CONSTRAINT chk_staff_status
        CHECK (Employment_Status IN ('Active','Inactive'))
);

CREATE TABLE IF NOT EXISTS Item_Category (
    Category_ID INT AUTO_INCREMENT PRIMARY KEY,
    Category_Name VARCHAR(80) NOT NULL UNIQUE,
    Description VARCHAR(255),
    Status VARCHAR(10) NOT NULL DEFAULT 'Active',
    CONSTRAINT chk_category_status
        CHECK (Status IN ('Active','Inactive'))
);

CREATE TABLE IF NOT EXISTS Location (
    Location_ID INT AUTO_INCREMENT PRIMARY KEY,
    Location_Name VARCHAR(100) NOT NULL,
    Building VARCHAR(100),
    Area VARCHAR(100),
    City VARCHAR(60),
    Location_Type VARCHAR(25) NOT NULL,
    CONSTRAINT chk_location_type
        CHECK (Location_Type IN ('Campus','Office','Public','Storage','Other'))
);

-- Report and physical-item tables

CREATE TABLE IF NOT EXISTS Lost_Report (
    Lost_Report_ID INT AUTO_INCREMENT PRIMARY KEY,
    Reporter_ID INT NOT NULL,
    Category_ID INT NOT NULL,
    Description TEXT NOT NULL,
    Identifying_Features TEXT,
    Lost_DateTime DATETIME NOT NULL,
    Lost_Location_ID INT NOT NULL,
    Status VARCHAR(20) NOT NULL DEFAULT 'Open',
    Created_DateTime DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_lost_person FOREIGN KEY (Reporter_ID)
        REFERENCES Person(Person_ID),
    CONSTRAINT fk_lost_category FOREIGN KEY (Category_ID)
        REFERENCES Item_Category(Category_ID),
    CONSTRAINT fk_lost_location FOREIGN KEY (Lost_Location_ID)
        REFERENCES Location(Location_ID),
    CONSTRAINT chk_lost_status CHECK
        (Status IN ('Open','Matched','ClaimPending','Resolved','Closed','Cancelled')),
    CONSTRAINT chk_lost_time CHECK (Lost_DateTime <= Created_DateTime)
);

CREATE TABLE IF NOT EXISTS Found_Report (
    Found_Report_ID INT AUTO_INCREMENT PRIMARY KEY,
    Finder_ID INT NOT NULL,
    Category_ID INT NOT NULL,
    Description TEXT NOT NULL,
    Identifying_Features TEXT,
    Found_DateTime DATETIME NOT NULL,
    Found_Location_ID INT NOT NULL,
    Status VARCHAR(20) NOT NULL DEFAULT 'Reported',
    Created_DateTime DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_found_person FOREIGN KEY (Finder_ID)
        REFERENCES Person(Person_ID),
    CONSTRAINT fk_found_category FOREIGN KEY (Category_ID)
        REFERENCES Item_Category(Category_ID),
    CONSTRAINT fk_found_location FOREIGN KEY (Found_Location_ID)
        REFERENCES Location(Location_ID),
    CONSTRAINT chk_found_status CHECK
        (Status IN ('Reported','In_Custody','Matched','Claimed','Returned','Closed','Cancelled')),
    CONSTRAINT chk_found_time CHECK (Found_DateTime <= Created_DateTime)
);

CREATE TABLE IF NOT EXISTS Found_Item (
    Found_Item_ID INT AUTO_INCREMENT PRIMARY KEY,
    Found_Report_ID INT NOT NULL UNIQUE,
    Item_Tag VARCHAR(50) NOT NULL UNIQUE,
    `Condition` VARCHAR(100),
    Current_Location_ID INT NOT NULL,
    Custody_Status VARCHAR(15) NOT NULL DEFAULT 'Received',
    Received_DateTime DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT fk_item_report FOREIGN KEY (Found_Report_ID)
        REFERENCES Found_Report(Found_Report_ID),
    CONSTRAINT fk_item_location FOREIGN KEY (Current_Location_ID)
        REFERENCES Location(Location_ID),
    CONSTRAINT chk_custody_status
        CHECK (Custody_Status IN ('Received','Stored','Released','Disposed'))
);

-- Transaction/supporting tables

CREATE TABLE IF NOT EXISTS `Match` (
    Match_ID INT AUTO_INCREMENT PRIMARY KEY,
    Lost_Report_ID INT NOT NULL,
    Found_Report_ID INT NOT NULL,
    Match_DateTime DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    Match_Score DECIMAL(5,2),
    Match_Status VARCHAR(15) NOT NULL DEFAULT 'Proposed',
    Reviewed_By_Staff_ID INT,
    CONSTRAINT fk_match_lost FOREIGN KEY (Lost_Report_ID)
        REFERENCES Lost_Report(Lost_Report_ID),
    CONSTRAINT fk_match_found FOREIGN KEY (Found_Report_ID)
        REFERENCES Found_Report(Found_Report_ID),
    CONSTRAINT fk_match_staff FOREIGN KEY (Reviewed_By_Staff_ID)
        REFERENCES Staff(Staff_ID),
    CONSTRAINT uq_match_pair UNIQUE (Lost_Report_ID, Found_Report_ID),
    CONSTRAINT chk_match_score
        CHECK (Match_Score IS NULL OR Match_Score BETWEEN 0 AND 100),
    CONSTRAINT chk_match_status
        CHECK (Match_Status IN ('Proposed','Confirmed','Rejected'))
);

CREATE TABLE IF NOT EXISTS Claim (
    Claim_ID INT AUTO_INCREMENT PRIMARY KEY,
    Found_Item_ID INT NOT NULL,
    Claimant_ID INT NOT NULL,
    Submitted_DateTime DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    Evidence_Description TEXT NOT NULL,
    Claim_Status VARCHAR(15) NOT NULL DEFAULT 'Submitted',
    Reviewed_By_Staff_ID INT,
    Review_DateTime DATETIME,
    CONSTRAINT fk_claim_item FOREIGN KEY (Found_Item_ID)
        REFERENCES Found_Item(Found_Item_ID),
    CONSTRAINT fk_claim_person FOREIGN KEY (Claimant_ID)
        REFERENCES Person(Person_ID),
    CONSTRAINT fk_claim_reviewer FOREIGN KEY (Reviewed_By_Staff_ID)
        REFERENCES Staff(Staff_ID),
    CONSTRAINT chk_claim_status
        CHECK (Claim_Status IN ('Submitted','Under_Review','Approved','Rejected','Withdrawn')),
    CONSTRAINT chk_claim_review_time
        CHECK (Review_DateTime IS NULL OR Review_DateTime >= Submitted_DateTime)
);

CREATE TABLE IF NOT EXISTS Verification (
    Verification_ID INT AUTO_INCREMENT PRIMARY KEY,
    Claim_ID INT NOT NULL,
    Staff_ID INT NOT NULL,
    Verification_DateTime DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    Verification_Method VARCHAR(80) NOT NULL,
    Result VARCHAR(25) NOT NULL,
    Remarks TEXT,
    CONSTRAINT fk_verification_claim FOREIGN KEY (Claim_ID)
        REFERENCES Claim(Claim_ID),
    CONSTRAINT fk_verification_staff FOREIGN KEY (Staff_ID)
        REFERENCES Staff(Staff_ID),
    CONSTRAINT chk_verification_result
        CHECK (Result IN ('Verified','Not_Verified','Needs_More_Evidence'))
);

CREATE TABLE IF NOT EXISTS Custody_Record (
    Custody_Record_ID INT AUTO_INCREMENT PRIMARY KEY,
    Found_Item_ID INT NOT NULL,
    Staff_ID INT NOT NULL,
    From_Location_ID INT,
    To_Location_ID INT NOT NULL,
    Start_DateTime DATETIME NOT NULL,
    End_DateTime DATETIME,
    Action_Type VARCHAR(20) NOT NULL,
    Remarks TEXT,
    CONSTRAINT fk_custody_item FOREIGN KEY (Found_Item_ID)
        REFERENCES Found_Item(Found_Item_ID),
    CONSTRAINT fk_custody_staff FOREIGN KEY (Staff_ID)
        REFERENCES Staff(Staff_ID),
    CONSTRAINT fk_custody_from FOREIGN KEY (From_Location_ID)
        REFERENCES Location(Location_ID),
    CONSTRAINT fk_custody_to FOREIGN KEY (To_Location_ID)
        REFERENCES Location(Location_ID),
    CONSTRAINT chk_custody_time
        CHECK (End_DateTime IS NULL OR End_DateTime >= Start_DateTime),
    CONSTRAINT chk_action_type
        CHECK (Action_Type IN ('Received','Stored','Transferred','Released','Disposed'))
);

CREATE TABLE IF NOT EXISTS Handover (
    Handover_ID INT AUTO_INCREMENT PRIMARY KEY,
    Claim_ID INT NOT NULL UNIQUE,
    Staff_ID INT NOT NULL,
    Recipient_ID INT NOT NULL,
    Handover_Location_ID INT NOT NULL,
    Handover_DateTime DATETIME NOT NULL,
    Proof_Reference VARCHAR(120),
    Handover_Status VARCHAR(15) NOT NULL DEFAULT 'Scheduled',
    CONSTRAINT fk_handover_claim FOREIGN KEY (Claim_ID)
        REFERENCES Claim(Claim_ID),
    CONSTRAINT fk_handover_staff FOREIGN KEY (Staff_ID)
        REFERENCES Staff(Staff_ID),
    CONSTRAINT fk_handover_person FOREIGN KEY (Recipient_ID)
        REFERENCES Person(Person_ID),
    CONSTRAINT fk_handover_location FOREIGN KEY (Handover_Location_ID)
        REFERENCES Location(Location_ID),
    CONSTRAINT chk_handover_status
        CHECK (Handover_Status IN ('Scheduled','Completed','Cancelled')),
    CONSTRAINT chk_handover_proof
        CHECK (Handover_Status <> 'Completed'
               OR (Proof_Reference IS NOT NULL AND TRIM(Proof_Reference) <> ''))
);

-- ============================================================================
-- PHASE 3: FICTIONAL DEMONSTRATION DATA
-- INSERT IGNORE makes repeated execution safe for these fixed primary keys.
-- Parent rows are inserted before dependent rows.
-- ============================================================================

INSERT IGNORE INTO Person
(Person_ID, First_Name, Last_Name, Phone, Email, Address_Line, City, State, Postal_Code, Person_Type)
VALUES
(1,'Aarav','Sharma','9876500001','aarav@example.test','12 Lake Road','Rajpura','Punjab','140401','Both'),
(2,'Meera','Kaur','9876500002','meera@example.test','8 Green Street','Patiala','Punjab','147001','Claimant'),
(3,'Kabir','Singh','9876500003',NULL,'21 Market Road','Rajpura','Punjab','140401','Finder');

INSERT IGNORE INTO Staff
(Staff_ID, Full_Name, Role, Phone, Email, Department)
VALUES
(1,'Riya Verma','Administrator','9876500010','riya@example.test','Lost & Found'),
(2,'Aman Gill','Verification Officer','9876500011','aman@example.test','Security');

INSERT IGNORE INTO Item_Category (Category_ID, Category_Name, Description)
VALUES
(1,'Electronics','Electronic devices'),
(2,'Accessories','Personal accessories');

INSERT IGNORE INTO Location
(Location_ID, Location_Name, Building, Area, City, Location_Type)
VALUES
(1,'Library Desk','Main Block','Ground Floor','Rajpura','Campus'),
(2,'Cafeteria','Student Centre','Food Court','Rajpura','Campus'),
(3,'Lost Property Store','Admin Block','Room 12','Rajpura','Storage');

INSERT IGNORE INTO Lost_Report
(Lost_Report_ID, Reporter_ID, Category_ID, Description, Identifying_Features,
 Lost_DateTime, Lost_Location_ID, Status, Created_DateTime)
VALUES
(1,1,1,'Black wireless headphones','Small scratch on case',
 '2026-10-10 10:00:00',1,'Matched','2026-10-10 12:00:00');

INSERT IGNORE INTO Found_Report
(Found_Report_ID, Finder_ID, Category_ID, Description, Identifying_Features,
 Found_DateTime, Found_Location_ID, Status, Created_DateTime)
VALUES
(1,3,1,'Black headphones in a case','Scratch near charging port',
 '2026-10-10 11:00:00',2,'In_Custody','2026-10-10 11:30:00');

INSERT IGNORE INTO Found_Item
(Found_Item_ID, Found_Report_ID, Item_Tag, `Condition`, Current_Location_ID,
 Custody_Status, Received_DateTime)
VALUES
(1,1,'LF-2026-0001','Good',3,'Stored','2026-10-10 11:30:00');

INSERT IGNORE INTO `Match`
(Match_ID, Lost_Report_ID, Found_Report_ID, Match_Score, Match_Status, Reviewed_By_Staff_ID)
VALUES (1,1,1,92.50,'Confirmed',1);

INSERT IGNORE INTO Claim
(Claim_ID, Found_Item_ID, Claimant_ID, Submitted_DateTime, Evidence_Description,
 Claim_Status, Reviewed_By_Staff_ID, Review_DateTime)
VALUES
(1,1,1,'2026-10-11 08:00:00',
 'Claimant correctly described a unique identifying mark','Approved',2,'2026-10-11 09:00:00');

INSERT IGNORE INTO Verification
(Verification_ID, Claim_ID, Staff_ID, Verification_DateTime,
 Verification_Method, Result, Remarks)
VALUES
(1,1,2,'2026-10-11 08:30:00','Description and ownership evidence','Verified',
 'Evidence was consistent with the item record.');

INSERT IGNORE INTO Custody_Record
(Custody_Record_ID, Found_Item_ID, Staff_ID, From_Location_ID, To_Location_ID,
 Start_DateTime, Action_Type, Remarks)
VALUES
(1,1,1,NULL,3,'2026-10-10 11:30:00','Received','Item received and tagged.');

INSERT IGNORE INTO Handover
(Handover_ID, Claim_ID, Staff_ID, Recipient_ID, Handover_Location_ID,
 Handover_DateTime, Proof_Reference, Handover_Status)
VALUES
(1,1,1,1,3,'2026-10-11 10:00:00','RECEIPT-0001','Completed');

-- ============================================================================
-- PHASE 3: VERIFICATION / JOIN QUERIES
-- ============================================================================

-- JOIN 1: lost reports with reporter and category
SELECT lr.Lost_Report_ID,
       CONCAT(p.First_Name, ' ', p.Last_Name) AS Reporter_Name,
       ic.Category_Name, lr.Description, lr.Status
FROM Lost_Report lr
JOIN Person p ON p.Person_ID = lr.Reporter_ID
JOIN Item_Category ic ON ic.Category_ID = lr.Category_ID;

-- JOIN 2: found items with report and current location
SELECT fi.Found_Item_ID, fi.Item_Tag, fr.Description,
       l.Location_Name, fi.Custody_Status
FROM Found_Item fi
JOIN Found_Report fr ON fr.Found_Report_ID = fi.Found_Report_ID
JOIN Location l ON l.Location_ID = fi.Current_Location_ID;

-- JOIN 3: claims with verification and staff
SELECT c.Claim_ID, c.Claim_Status, v.Result,
       s.Full_Name AS Verified_By
FROM Claim c
JOIN Verification v ON v.Claim_ID = c.Claim_ID
JOIN Staff s ON s.Staff_ID = v.Staff_ID;

-- Primary-key duplicate check (should return no rows)
SELECT Person_ID, COUNT(*)
FROM Person
GROUP BY Person_ID
HAVING COUNT(*) > 1;

-- Foreign-key orphan check (should return no rows)
SELECT lr.Lost_Report_ID
FROM Lost_Report lr
LEFT JOIN Person p ON p.Person_ID = lr.Reporter_ID
WHERE p.Person_ID IS NULL;

-- Duplicate Match pair check (should return no rows)
SELECT Lost_Report_ID, Found_Report_ID, COUNT(*)
FROM `Match`
GROUP BY Lost_Report_ID, Found_Report_ID
HAVING COUNT(*) > 1;

-- ============================================================================
-- PHASE 4: DROP OLD STORED PROGRAMS/TRIGGERS SO SCRIPT CAN BE RE-RUN
-- ============================================================================

DROP PROCEDURE IF EXISTS sp_register_claim;
DROP PROCEDURE IF EXISTS sp_complete_handover;
DROP PROCEDURE IF EXISTS sp_cursor_open_lost_reports;
DROP PROCEDURE IF EXISTS sp_cursor_pending_claims;
DROP FUNCTION IF EXISTS fn_count_item_claims;
DROP FUNCTION IF EXISTS fn_is_valid_claim_status;
DROP TRIGGER IF EXISTS trg_check_lost_report_date;
DROP TRIGGER IF EXISTS trg_prevent_reopening_released_item;

DELIMITER $$

-- ============================================================================
-- PHASE 4: STORED PROCEDURE 1 — REGISTER A CLAIM
-- ============================================================================

CREATE PROCEDURE sp_register_claim(
    IN p_found_item_id INT,
    IN p_claimant_id INT,
    IN p_evidence TEXT,
    OUT p_new_claim_id INT
)
BEGIN
    DECLARE v_item_count INT DEFAULT 0;
    DECLARE v_person_count INT DEFAULT 0;
    DECLARE v_custody_status VARCHAR(15);

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    SET p_new_claim_id = NULL;
    START TRANSACTION;

    SELECT COUNT(*) INTO v_item_count
    FROM Found_Item
    WHERE Found_Item_ID = p_found_item_id;

    IF v_item_count = 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Found item does not exist';
    END IF;

    SELECT COUNT(*) INTO v_person_count
    FROM Person
    WHERE Person_ID = p_claimant_id;

    IF v_person_count = 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Claimant does not exist';
    END IF;

    SELECT Custody_Status INTO v_custody_status
    FROM Found_Item
    WHERE Found_Item_ID = p_found_item_id
    FOR UPDATE;

    IF v_custody_status NOT IN ('Received','Stored') THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Item is not available for a new claim';
    END IF;

    IF p_evidence IS NULL OR TRIM(p_evidence) = '' THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Evidence description is required';
    END IF;

    INSERT INTO Claim
        (Found_Item_ID, Claimant_ID, Evidence_Description, Claim_Status)
    VALUES
        (p_found_item_id, p_claimant_id, p_evidence, 'Submitted');

    SET p_new_claim_id = LAST_INSERT_ID();
    COMMIT;
END$$

-- ============================================================================
-- PHASE 4: STORED PROCEDURE 2 — COMPLETE AN APPROVED HANDOVER
-- ============================================================================

CREATE PROCEDURE sp_complete_handover(
    IN p_claim_id INT,
    IN p_staff_id INT,
    IN p_location_id INT,
    IN p_proof_reference VARCHAR(120),
    OUT p_message VARCHAR(150)
)
BEGIN
    DECLARE v_claim_status VARCHAR(15);
    DECLARE v_item_id INT;
    DECLARE v_claimant_id INT;
    DECLARE v_custody_status VARCHAR(15);
    DECLARE v_claim_count INT DEFAULT 0;
    DECLARE v_count INT DEFAULT 0;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        RESIGNAL;
    END;

    SET p_message = '';
    START TRANSACTION;

    SELECT COUNT(*) INTO v_claim_count
    FROM Claim
    WHERE Claim_ID = p_claim_id;

    IF v_claim_count = 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Claim does not exist';
    END IF;

    SELECT Claim_Status, Found_Item_ID, Claimant_ID
    INTO v_claim_status, v_item_id, v_claimant_id
    FROM Claim
    WHERE Claim_ID = p_claim_id
    FOR UPDATE;

    IF v_claim_status <> 'Approved' THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Only an approved claim can be handed over';
    END IF;

    SELECT COUNT(*) INTO v_count
    FROM Staff
    WHERE Staff_ID = p_staff_id
      AND Employment_Status = 'Active';

    IF v_count = 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Active staff member not found';
    END IF;

    SELECT COUNT(*) INTO v_count
    FROM Location
    WHERE Location_ID = p_location_id;

    IF v_count = 0 OR p_proof_reference IS NULL
       OR TRIM(p_proof_reference) = '' THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Check location and proof reference';
    END IF;

    SELECT Custody_Status INTO v_custody_status
    FROM Found_Item
    WHERE Found_Item_ID = v_item_id
    FOR UPDATE;

    IF v_custody_status NOT IN ('Received','Stored') THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Item is not ready for handover';
    END IF;

    INSERT INTO Handover
        (Claim_ID, Staff_ID, Recipient_ID, Handover_Location_ID,
         Handover_DateTime, Proof_Reference, Handover_Status)
    VALUES
        (p_claim_id, p_staff_id, v_claimant_id, p_location_id,
         NOW(), p_proof_reference, 'Completed');

    UPDATE Found_Item
    SET Custody_Status = 'Released'
    WHERE Found_Item_ID = v_item_id;

    UPDATE Found_Report
    SET Status = 'Returned'
    WHERE Found_Report_ID = (
        SELECT Found_Report_ID
        FROM Found_Item
        WHERE Found_Item_ID = v_item_id
    );

    COMMIT;
    SET p_message = 'Handover completed successfully';
END$$

-- ============================================================================
-- PHASE 4: CURSOR PROCEDURE 1 — LIST OPEN LOST REPORTS
-- ============================================================================

CREATE PROCEDURE sp_cursor_open_lost_reports()
BEGIN
    DECLARE v_done INT DEFAULT 0;
    DECLARE v_cursor_open INT DEFAULT 0;
    DECLARE v_lost_id INT;
    DECLARE v_reporter VARCHAR(110);
    DECLARE v_category VARCHAR(80);
    DECLARE v_description TEXT;
    DECLARE v_lost_date DATETIME;
    DECLARE v_status VARCHAR(20);

    DECLARE cur_lost CURSOR FOR
        SELECT lr.Lost_Report_ID,
               CONCAT(p.First_Name, ' ', p.Last_Name),
               ic.Category_Name, lr.Description,
               lr.Lost_DateTime, lr.Status
        FROM Lost_Report lr
        JOIN Person p ON p.Person_ID = lr.Reporter_ID
        JOIN Item_Category ic ON ic.Category_ID = lr.Category_ID
        WHERE lr.Status = 'Open'
        ORDER BY lr.Lost_Report_ID;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        IF v_cursor_open = 1 THEN
            CLOSE cur_lost;
        END IF;
        DROP TEMPORARY TABLE IF EXISTS tmp_open_lost_reports;
        RESIGNAL;
    END;

    CREATE TEMPORARY TABLE tmp_open_lost_reports (
        Lost_Report_ID INT,
        Reporter_Name VARCHAR(110),
        Category_Name VARCHAR(80),
        Description_Text TEXT,
        Lost_DateTime DATETIME,
        Report_Status VARCHAR(20)
    );

    OPEN cur_lost;
    SET v_cursor_open = 1;

    read_loop: LOOP
        FETCH cur_lost INTO v_lost_id, v_reporter,
            v_category, v_description, v_lost_date, v_status;

        IF v_done = 1 THEN
            LEAVE read_loop;
        END IF;

        INSERT INTO tmp_open_lost_reports
        VALUES (v_lost_id, v_reporter, v_category,
                v_description, v_lost_date, v_status);
    END LOOP;

    CLOSE cur_lost;
    SET v_cursor_open = 0;

    SELECT * FROM tmp_open_lost_reports;
    DROP TEMPORARY TABLE tmp_open_lost_reports;
END$$

-- ============================================================================
-- PHASE 4: CURSOR PROCEDURE 2 — LIST CLAIMS WAITING FOR REVIEW
-- ============================================================================

CREATE PROCEDURE sp_cursor_pending_claims()
BEGIN
    DECLARE v_done INT DEFAULT 0;
    DECLARE v_cursor_open INT DEFAULT 0;
    DECLARE v_claim_id INT;
    DECLARE v_item_tag VARCHAR(50);
    DECLARE v_claimant VARCHAR(110);
    DECLARE v_submitted DATETIME;
    DECLARE v_status VARCHAR(15);

    DECLARE cur_claim CURSOR FOR
        SELECT c.Claim_ID, fi.Item_Tag,
               CONCAT(p.First_Name, ' ', p.Last_Name),
               c.Submitted_DateTime, c.Claim_Status
        FROM Claim c
        JOIN Found_Item fi ON fi.Found_Item_ID = c.Found_Item_ID
        JOIN Person p ON p.Person_ID = c.Claimant_ID
        WHERE c.Claim_Status IN ('Submitted','Under_Review')
        ORDER BY c.Submitted_DateTime, c.Claim_ID;

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        IF v_cursor_open = 1 THEN
            CLOSE cur_claim;
        END IF;
        DROP TEMPORARY TABLE IF EXISTS tmp_pending_claims;
        RESIGNAL;
    END;

    CREATE TEMPORARY TABLE tmp_pending_claims (
        Claim_ID INT,
        Item_Tag VARCHAR(50),
        Claimant_Name VARCHAR(110),
        Submitted_DateTime DATETIME,
        Claim_Status VARCHAR(15)
    );

    OPEN cur_claim;
    SET v_cursor_open = 1;

    claim_loop: LOOP
        FETCH cur_claim INTO v_claim_id, v_item_tag,
            v_claimant, v_submitted, v_status;

        IF v_done = 1 THEN
            LEAVE claim_loop;
        END IF;

        INSERT INTO tmp_pending_claims
        VALUES (v_claim_id, v_item_tag, v_claimant,
                v_submitted, v_status);
    END LOOP;

    CLOSE cur_claim;
    SET v_cursor_open = 0;

    SELECT * FROM tmp_pending_claims;
    DROP TEMPORARY TABLE tmp_pending_claims;
END$$

-- ============================================================================
-- PHASE 4: FUNCTION 1 — COUNT CLAIMS FOR A FOUND ITEM
-- ============================================================================

CREATE FUNCTION fn_count_item_claims(p_found_item_id INT)
RETURNS INT
READS SQL DATA
BEGIN
    DECLARE v_total INT DEFAULT 0;

    DECLARE EXIT HANDLER FOR SQLEXCEPTION
        RETURN 0;

    IF p_found_item_id IS NULL OR p_found_item_id <= 0 THEN
        RETURN 0;
    END IF;

    SELECT COUNT(*) INTO v_total
    FROM Claim
    WHERE Found_Item_ID = p_found_item_id;

    RETURN v_total;
END$$

-- ============================================================================
-- PHASE 4: FUNCTION 2 — VALIDATE A CLAIM STATUS
-- ============================================================================

CREATE FUNCTION fn_is_valid_claim_status(p_status VARCHAR(15))
RETURNS TINYINT
DETERMINISTIC
NO SQL
BEGIN
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
        RETURN 0;

    IF p_status IS NULL THEN
        RETURN 0;
    END IF;

    IF p_status IN
       ('Submitted','Under_Review','Approved','Rejected','Withdrawn') THEN
        RETURN 1;
    END IF;

    RETURN 0;
END$$

-- ============================================================================
-- PHASE 4: TRIGGER 1 — REJECT FUTURE LOST-REPORT DATES
-- ============================================================================

CREATE TRIGGER trg_check_lost_report_date
BEFORE INSERT ON Lost_Report
FOR EACH ROW
BEGIN
    IF NEW.Lost_DateTime > NOW() THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Lost date and time cannot be in the future';
    END IF;
END$$

-- ============================================================================
-- PHASE 4: TRIGGER 2 — PREVENT REOPENING RELEASED / DISPOSED ITEMS
-- ============================================================================

CREATE TRIGGER trg_prevent_reopening_released_item
BEFORE UPDATE ON Found_Item
FOR EACH ROW
BEGIN
    IF OLD.Custody_Status IN ('Released','Disposed')
       AND NEW.Custody_Status <> OLD.Custody_Status THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Released or disposed items cannot be reopened';
    END IF;
END$$

DELIMITER ;

-- ============================================================================
-- PHASE 4: SAFE TEST / EXECUTION EXAMPLES
-- These are comments because some tests intentionally change data or raise
-- errors. Uncomment and run individually when demonstrating the project.
-- ============================================================================

-- Function tests:
-- SELECT fn_count_item_claims(1) AS Total_Claims;
-- SELECT fn_count_item_claims(NULL) AS Total_Claims;
-- SELECT fn_is_valid_claim_status('Approved') AS Is_Valid;
-- SELECT fn_is_valid_claim_status('Unknown') AS Is_Valid;

-- Cursor tests:
-- CALL sp_cursor_open_lost_reports();
-- CALL sp_cursor_pending_claims();

-- Procedure 1 test (item 1 must still be Received or Stored):
-- SET @new_claim_id = NULL;
-- CALL sp_register_claim(1, 2, 'Owner described a unique mark on the item', @new_claim_id);
-- SELECT @new_claim_id AS New_Claim_ID;

-- Procedure 2 test:
-- First ensure the claim is Approved and item is Received or Stored.
-- UPDATE Claim SET Claim_Status='Approved', Reviewed_By_Staff_ID=1,
--        Review_DateTime=NOW() WHERE Claim_ID=@new_claim_id;
-- SET @message = '';
-- CALL sp_complete_handover(@new_claim_id, 1, 3, 'HANDOVER-TEST-001', @message);
-- SELECT @message AS Message;

-- Trigger 1 negative test (expected SQLSTATE 45000 error):
-- INSERT INTO Lost_Report
-- (Reporter_ID, Category_ID, Description, Lost_DateTime, Lost_Location_ID)
-- VALUES (1, 1, 'Future date test', DATE_ADD(NOW(), INTERVAL 1 DAY), 1);

-- Trigger 2 negative test (run only after item is Released):
-- UPDATE Found_Item SET Custody_Status='Stored' WHERE Found_Item_ID=1;

-- Final table inventory:
SHOW TABLES;
