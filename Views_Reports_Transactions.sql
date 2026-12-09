/*
NationalHealthcare - Views, Reports and Transaction Procedures
Microsoft SQL Server / SQL Server Express
Database: NationalHealthcare

Run this script in SSMS after selecting the NationalHealthcare database.
This script creates/updates views and stored procedures only.
It does not drop tables, delete records, or replace demo data.
*/
USE [NationalHealthcare];
GO

/* ================================================================
   PART 1 - VIEWS
   ================================================================ */

CREATE OR ALTER VIEW dbo.vw_FacilityOverview
AS
SELECT
    f.FacilityID,
    f.FacilityName,
    f.RegistrationNumber,
    ot.OwnershipName,
    ft.TypeName AS FacilityType,
    d.DistrictName,
    p.ProvinceName,
    (SELECT COUNT(*) FROM dbo.Department dep WHERE dep.FacilityID = f.FacilityID) AS DepartmentCount,
    (SELECT COUNT(*) FROM dbo.Staff s
       INNER JOIN dbo.Department dep ON dep.DepartmentID = s.DepartmentID
       WHERE dep.FacilityID = f.FacilityID) AS StaffCount,
    (SELECT COUNT(*) FROM dbo.Bed b
       INNER JOIN dbo.Ward w ON w.WardID = b.WardID
       WHERE w.FacilityID = f.FacilityID) AS TotalBeds,
    (SELECT COUNT(*) FROM dbo.Bed b
       INNER JOIN dbo.Ward w ON w.WardID = b.WardID
       WHERE w.FacilityID = f.FacilityID AND b.BedStatus = N'Occupied') AS OccupiedBeds,
    (SELECT COUNT(*) FROM dbo.Appointment a WHERE a.FacilityID = f.FacilityID) AS AppointmentCount
FROM dbo.Facility f
INNER JOIN dbo.OwnershipType ot ON ot.OwnershipTypeID = f.OwnershipTypeID
INNER JOIN dbo.FacilityType ft ON ft.FacilityTypeID = f.FacilityTypeID
INNER JOIN dbo.District d ON d.DistrictID = f.DistrictID
INNER JOIN dbo.Province p ON p.ProvinceID = d.ProvinceID;
GO

CREATE OR ALTER VIEW dbo.vw_AppointmentDetails
AS
SELECT
    a.AppointmentID,
    a.FacilityID,
    f.FacilityName,
    a.PatientID,
    p.FullName AS PatientName,
    a.DoctorID,
    s.FullName AS DoctorName,
    dep.DepartmentName,
    a.AppointmentDateTime,
    a.Reason,
    a.Status
FROM dbo.Appointment a
INNER JOIN dbo.Patient p ON p.PatientID = a.PatientID
INNER JOIN dbo.MedicalStaff ms ON ms.StaffID = a.DoctorID
INNER JOIN dbo.Staff s ON s.StaffID = ms.StaffID
INNER JOIN dbo.Department dep ON dep.DepartmentID = s.DepartmentID
INNER JOIN dbo.Facility f ON f.FacilityID = a.FacilityID;
GO

CREATE OR ALTER VIEW dbo.vw_AdmissionDetails
AS
SELECT
    ad.AdmissionID,
    ad.EncounterID,
    e.PatientID,
    p.FullName AS PatientName,
    dep.FacilityID,
    f.FacilityName,
    dep.DepartmentName,
    w.WardName,
    b.BedID,
    b.BedNumber,
    b.BedStatus,
    ad.AdmissionDate,
    ad.DischargeDate,
    ad.AdmissionReason,
    ad.Status AS AdmissionStatus
FROM dbo.Admission ad
INNER JOIN dbo.Encounter e ON e.EncounterID = ad.EncounterID
INNER JOIN dbo.Patient p ON p.PatientID = e.PatientID
INNER JOIN dbo.Department dep ON dep.DepartmentID = e.DepartmentID
INNER JOIN dbo.Facility f ON f.FacilityID = dep.FacilityID
INNER JOIN dbo.Bed b ON b.BedID = ad.BedID
INNER JOIN dbo.Ward w ON w.WardID = b.WardID;
GO

CREATE OR ALTER VIEW dbo.vw_InvoiceSummary
AS
SELECT
    i.InvoiceID,
    i.PatientID,
    p.FullName AS PatientName,
    i.FacilityID,
    f.FacilityName,
    i.IssuedAt,
    COALESCE(items.InvoiceTotal, 0) AS InvoiceTotal,
    COALESCE(payments.AmountPaid, 0) AS AmountPaid,
    COALESCE(items.InvoiceTotal, 0) - COALESCE(payments.AmountPaid, 0) AS BalanceDue,
    i.Status AS InvoiceStatus
FROM dbo.Invoice i
INNER JOIN dbo.Patient p ON p.PatientID = i.PatientID
INNER JOIN dbo.Facility f ON f.FacilityID = i.FacilityID
OUTER APPLY (
    SELECT SUM(CAST(ii.Quantity AS DECIMAL(12,2)) * ii.UnitPrice) AS InvoiceTotal
    FROM dbo.InvoiceItem ii WHERE ii.InvoiceID = i.InvoiceID
) items
OUTER APPLY (
    SELECT SUM(pm.Amount) AS AmountPaid
    FROM dbo.Payment pm WHERE pm.InvoiceID = i.InvoiceID
) payments;
GO

CREATE OR ALTER VIEW dbo.vw_FacilityStockBalance
AS
SELECT
    fs.StockID,
    fs.FacilityID,
    f.FacilityName,
    fs.ItemID,
    ii.ItemName,
    ii.Category,
    ii.UnitOfMeasure,
    fs.ReorderLevel,
    COALESCE(SUM(CASE
        WHEN sm.MovementType = N'Receipt' THEN sm.Quantity
        WHEN sm.MovementType = N'Issue' THEN -sm.Quantity
        WHEN sm.MovementType = N'Adjustment' THEN sm.Quantity
        ELSE 0 END), 0) AS AvailableQuantity
FROM dbo.FacilityStock fs
INNER JOIN dbo.Facility f ON f.FacilityID = fs.FacilityID
INNER JOIN dbo.InventoryItem ii ON ii.ItemID = fs.ItemID
LEFT JOIN dbo.StockMovement sm ON sm.StockID = fs.StockID
GROUP BY fs.StockID, fs.FacilityID, f.FacilityName, fs.ItemID,
         ii.ItemName, ii.Category, ii.UnitOfMeasure, fs.ReorderLevel;
GO

/* ================================================================
   PART 2 - TRANSACTION STORED PROCEDURES
   ================================================================ */

/* Admit a patient and occupy the selected bed as one transaction. */
CREATE OR ALTER PROCEDURE dbo.sp_AdmitPatient
    @EncounterID INT,
    @BedID INT,
    @AdmissionReason NVARCHAR(150) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF EXISTS (SELECT 1 FROM dbo.Admission WHERE EncounterID = @EncounterID)
            THROW 51001, 'This encounter already has an admission.', 1;

        DECLARE @EncounterFacilityID INT, @BedFacilityID INT, @BedStatus NVARCHAR(32);
        DECLARE @ServiceName NVARCHAR(150);

        SELECT @EncounterFacilityID = dep.FacilityID, @ServiceName = st.ServiceName
        FROM dbo.Encounter e
        INNER JOIN dbo.Department dep ON dep.DepartmentID = e.DepartmentID
        INNER JOIN dbo.ServiceType st ON st.ServiceTypeID = e.ServiceTypeID
        WHERE e.EncounterID = @EncounterID;

        IF @EncounterFacilityID IS NULL
            THROW 51002, 'Encounter was not found.', 1;
        IF @ServiceName <> N'IPD'
            THROW 51003, 'Only an IPD encounter can be admitted.', 1;

        SELECT @BedFacilityID = w.FacilityID, @BedStatus = b.BedStatus
        FROM dbo.Bed b WITH (UPDLOCK, HOLDLOCK)
        INNER JOIN dbo.Ward w ON w.WardID = b.WardID
        WHERE b.BedID = @BedID;

        IF @BedFacilityID IS NULL
            THROW 51004, 'Bed was not found.', 1;
        IF @BedFacilityID <> @EncounterFacilityID
            THROW 51005, 'The selected bed belongs to a different hospital.', 1;
        IF @BedStatus <> N'Available'
            THROW 51006, 'The selected bed is not available.', 1;

        INSERT INTO dbo.Admission
            (EncounterID, BedID, AdmissionDate, DischargeDate, AdmissionReason, Status)
        VALUES
            (@EncounterID, @BedID, SYSDATETIME(), NULL, @AdmissionReason, N'Admitted');

        UPDATE dbo.Bed SET BedStatus = N'Occupied' WHERE BedID = @BedID;

        COMMIT TRANSACTION;
        SELECT N'Patient admitted successfully.' AS Message;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

/* Discharge an admitted patient and release the bed together. */
CREATE OR ALTER PROCEDURE dbo.sp_DischargePatient
    @AdmissionID INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        DECLARE @BedID INT;
        SELECT @BedID = BedID
        FROM dbo.Admission WITH (UPDLOCK, HOLDLOCK)
        WHERE AdmissionID = @AdmissionID AND DischargeDate IS NULL;

        IF @BedID IS NULL
            THROW 51011, 'Active admission was not found or it has already been discharged.', 1;

        UPDATE dbo.Admission
        SET DischargeDate = SYSDATETIME(), Status = N'Discharged'
        WHERE AdmissionID = @AdmissionID;

        UPDATE dbo.Bed SET BedStatus = N'Available' WHERE BedID = @BedID;

        COMMIT TRANSACTION;
        SELECT N'Patient discharged and bed released successfully.' AS Message;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

/* Record a payment only when it does not exceed the invoice balance. */
CREATE OR ALTER PROCEDURE dbo.sp_RecordPayment
    @InvoiceID INT,
    @Amount DECIMAL(12,2),
    @PaymentMethod NVARCHAR(40)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF @Amount <= 0
            THROW 51021, 'Payment amount must be greater than zero.', 1;

        IF NOT EXISTS (SELECT 1 FROM dbo.Invoice WITH (UPDLOCK, HOLDLOCK) WHERE InvoiceID = @InvoiceID)
            THROW 51022, 'Invoice was not found.', 1;

        DECLARE @InvoiceTotal DECIMAL(12,2), @AmountPaid DECIMAL(12,2), @Balance DECIMAL(12,2);

        SELECT @InvoiceTotal = COALESCE(SUM(CAST(Quantity AS DECIMAL(12,2)) * UnitPrice), 0)
        FROM dbo.InvoiceItem WHERE InvoiceID = @InvoiceID;

        SELECT @AmountPaid = COALESCE(SUM(Amount), 0)
        FROM dbo.Payment WHERE InvoiceID = @InvoiceID;

        SET @Balance = @InvoiceTotal - @AmountPaid;

        IF @Amount > @Balance
            THROW 51023, 'Payment exceeds the remaining invoice balance.', 1;

        INSERT INTO dbo.Payment (InvoiceID, PaidAt, Amount, PaymentMethod)
        VALUES (@InvoiceID, SYSDATETIME(), @Amount, @PaymentMethod);

        SET @AmountPaid = @AmountPaid + @Amount;

        UPDATE dbo.Invoice
        SET Status = CASE
            WHEN @AmountPaid >= @InvoiceTotal THEN N'Paid'
            WHEN @AmountPaid > 0 THEN N'Partially Paid'
            ELSE N'Pending' END
        WHERE InvoiceID = @InvoiceID;

        COMMIT TRANSACTION;
        SELECT @InvoiceTotal AS InvoiceTotal, @AmountPaid AS AmountPaid,
               @InvoiceTotal - @AmountPaid AS BalanceDue;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

/* Issue inventory only when sufficient stock is available. */
CREATE OR ALTER PROCEDURE dbo.sp_IssueInventory
    @StockID INT,
    @Quantity DECIMAL(12,3),
    @Reference NVARCHAR(150) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        IF @Quantity <= 0
            THROW 51031, 'Issue quantity must be greater than zero.', 1;

        IF NOT EXISTS (SELECT 1 FROM dbo.FacilityStock WITH (UPDLOCK, HOLDLOCK) WHERE StockID = @StockID)
            THROW 51032, 'Facility stock record was not found.', 1;

        DECLARE @Available DECIMAL(12,3);
        SELECT @Available = COALESCE(SUM(CASE
            WHEN MovementType = N'Receipt' THEN Quantity
            WHEN MovementType = N'Issue' THEN -Quantity
            WHEN MovementType = N'Adjustment' THEN Quantity
            ELSE 0 END), 0)
        FROM dbo.StockMovement
        WHERE StockID = @StockID;

        IF @Quantity > @Available
            THROW 51033, 'Insufficient stock. Issue was cancelled.', 1;

        INSERT INTO dbo.StockMovement (StockID, MovementType, Quantity, RecordedAt, Reference)
        VALUES (@StockID, N'Issue', @Quantity, SYSDATETIME(), @Reference);

        COMMIT TRANSACTION;
        SELECT @Available - @Quantity AS RemainingQuantity;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH
END;
GO

/* ================================================================
   PART 3 - QUICK CHECKS
   ================================================================ */
SELECT TOP 20 * FROM dbo.vw_FacilityOverview ORDER BY ProvinceName, FacilityName;
SELECT TOP 20 * FROM dbo.vw_AppointmentDetails ORDER BY AppointmentDateTime DESC;
SELECT TOP 20 * FROM dbo.vw_AdmissionDetails ORDER BY AdmissionDate DESC;
SELECT TOP 20 * FROM dbo.vw_InvoiceSummary ORDER BY IssuedAt DESC;
SELECT TOP 20 * FROM dbo.vw_FacilityStockBalance ORDER BY FacilityName, ItemName;
GO

/* ================================================================
   PART 4 - REPORT QUERIES
   Run these SELECT statements when the Reports page is requested.
   Change the date values as needed. EndDate is exclusive.
   ================================================================ */
DECLARE @StartDate DATE = '2026-11-01';
DECLARE @EndDate   DATE = '2027-01-01';

/* Report 1: Hospital performance overview. */
SELECT
    FacilityID, FacilityName, ProvinceName, DistrictName,
    DepartmentCount, StaffCount, TotalBeds, OccupiedBeds,
    AppointmentCount
FROM dbo.vw_FacilityOverview
ORDER BY ProvinceName, FacilityName;

/* Report 2: Appointments in a selected date range. */
SELECT
    FacilityName, AppointmentID, PatientName, DoctorName,
    DepartmentName, AppointmentDateTime, Reason, Status
FROM dbo.vw_AppointmentDetails
WHERE AppointmentDateTime >= @StartDate
  AND AppointmentDateTime < @EndDate
ORDER BY AppointmentDateTime DESC;

/* Report 3: Admissions and discharges in a selected date range. */
SELECT
    FacilityName, PatientName, DepartmentName, WardName, BedNumber,
    AdmissionDate, DischargeDate, AdmissionStatus
FROM dbo.vw_AdmissionDetails
WHERE AdmissionDate >= @StartDate
  AND AdmissionDate < @EndDate
ORDER BY AdmissionDate DESC;

/* Report 4: Revenue and outstanding balances by hospital. */
SELECT
    FacilityName,
    COUNT(*) AS InvoiceCount,
    SUM(InvoiceTotal) AS TotalInvoiced,
    SUM(AmountPaid) AS TotalReceived,
    SUM(BalanceDue) AS TotalOutstanding
FROM dbo.vw_InvoiceSummary
WHERE IssuedAt >= @StartDate
  AND IssuedAt < @EndDate
GROUP BY FacilityName
ORDER BY TotalInvoiced DESC;

/* Report 5: Inventory items at or below reorder level. */
SELECT
    FacilityName, ItemName, Category, UnitOfMeasure,
    AvailableQuantity, ReorderLevel
FROM dbo.vw_FacilityStockBalance
WHERE AvailableQuantity <= ReorderLevel
ORDER BY FacilityName, ItemName;

/* Report 6: Patient registrations by gender. */
SELECT Gender, COUNT(*) AS PatientCount
FROM dbo.Patient
WHERE RegistrationDate >= @StartDate
  AND RegistrationDate < @EndDate
GROUP BY Gender
ORDER BY PatientCount DESC;
GO
