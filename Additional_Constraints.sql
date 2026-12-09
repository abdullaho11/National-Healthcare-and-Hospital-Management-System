USE [NationalHealthcare];
GO

SET XACT_ABORT ON;

BEGIN TRY
    BEGIN TRANSACTION;

    IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_Patient_Gender' AND parent_object_id = OBJECT_ID('dbo.Patient'))
        ALTER TABLE dbo.Patient WITH CHECK ADD CONSTRAINT CK_Patient_Gender
        CHECK (Gender IN ('Male', 'Female', 'Other'));

    IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_Admission_Status' AND parent_object_id = OBJECT_ID('dbo.Admission'))
        ALTER TABLE dbo.Admission WITH CHECK ADD CONSTRAINT CK_Admission_Status
        CHECK (Status IN ('Admitted', 'Discharged'));

    IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_Appointment_Status' AND parent_object_id = OBJECT_ID('dbo.Appointment'))
        ALTER TABLE dbo.Appointment WITH CHECK ADD CONSTRAINT CK_Appointment_Status
        CHECK (Status IN ('Scheduled', 'Completed', 'Cancelled', 'No Show'));

    IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_Encounter_Status' AND parent_object_id = OBJECT_ID('dbo.Encounter'))
        ALTER TABLE dbo.Encounter WITH CHECK ADD CONSTRAINT CK_Encounter_Status
        CHECK (Status IN ('Open', 'In Progress', 'Admitted', 'Completed'));

    IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_Bed_BedStatus' AND parent_object_id = OBJECT_ID('dbo.Bed'))
        ALTER TABLE dbo.Bed WITH CHECK ADD CONSTRAINT CK_Bed_BedStatus
        CHECK (BedStatus IN ('Available', 'Occupied', 'Maintenance'));

    IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_Invoice_Status' AND parent_object_id = OBJECT_ID('dbo.Invoice'))
        ALTER TABLE dbo.Invoice WITH CHECK ADD CONSTRAINT CK_Invoice_Status
        CHECK (Status IN ('Pending', 'Partially Paid', 'Paid', 'Overdue'));

    IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_LabOrder_Status' AND parent_object_id = OBJECT_ID('dbo.LabOrder'))
        ALTER TABLE dbo.LabOrder WITH CHECK ADD CONSTRAINT CK_LabOrder_Status
        CHECK (Status IN ('Pending', 'In Progress', 'Completed', 'Cancelled'));

    IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_Payment_Method' AND parent_object_id = OBJECT_ID('dbo.Payment'))
        ALTER TABLE dbo.Payment WITH CHECK ADD CONSTRAINT CK_Payment_Method
        CHECK (PaymentMethod IN ('Cash', 'Card', 'Bank Transfer'));

    IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_Patient_FullName' AND parent_object_id = OBJECT_ID('dbo.Patient'))
        ALTER TABLE dbo.Patient WITH CHECK ADD CONSTRAINT CK_Patient_FullName
        CHECK (LEN(LTRIM(RTRIM(FullName))) > 0 AND FullName NOT LIKE '%[0-9]%');

    IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_Staff_FullName' AND parent_object_id = OBJECT_ID('dbo.Staff'))
        ALTER TABLE dbo.Staff WITH CHECK ADD CONSTRAINT CK_Staff_FullName
        CHECK (LEN(LTRIM(RTRIM(FullName))) > 0 AND FullName NOT LIKE '%[0-9]%');

    IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_Facility_FacilityName' AND parent_object_id = OBJECT_ID('dbo.Facility'))
        ALTER TABLE dbo.Facility WITH CHECK ADD CONSTRAINT CK_Facility_FacilityName
        CHECK (LEN(LTRIM(RTRIM(FacilityName))) > 0);

    IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_Department_DepartmentName' AND parent_object_id = OBJECT_ID('dbo.Department'))
        ALTER TABLE dbo.Department WITH CHECK ADD CONSTRAINT CK_Department_DepartmentName
        CHECK (LEN(LTRIM(RTRIM(DepartmentName))) > 0);

    IF NOT EXISTS (SELECT 1 FROM sys.check_constraints WHERE name = 'CK_Patient_DOB_RegistrationDate' AND parent_object_id = OBJECT_ID('dbo.Patient'))
        ALTER TABLE dbo.Patient WITH CHECK ADD CONSTRAINT CK_Patient_DOB_RegistrationDate
        CHECK (DateOfBirth <= RegistrationDate);

    COMMIT TRANSACTION;
    PRINT 'All 13 additional CHECK constraints are installed or already exist.';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO

-- OPTIONAL: run only after confirming there are no duplicate or blank registration numbers.
-- ALTER TABLE dbo.Facility
-- ADD CONSTRAINT UQ_Facility_RegistrationNumber UNIQUE (RegistrationNumber);
