-- National Healthcare and Hospital Management System
-- Deliverable 3, Step 1: schema and reference data
-- Target: MySQL 8.0.16+ (enforced CHECK constraints), InnoDB.
-- Run against a fresh project database. Existing tables are never dropped.
CREATE DATABASE NationalHealthcare;
USE NationalHealthcare;
-- National Healthcare and Hospital Management System
-- SQL Server Express / SSMS. Run the entire script without selecting a section.
USE [master];
GO
IF DB_ID(N'NationalHealthcare') IS NULL
    EXEC(N'CREATE DATABASE [NationalHealthcare]');
GO
USE [NationalHealthcare];
GO

SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_PADDING ON;
SET ANSI_WARNINGS ON;
SET CONCAT_NULL_YIELDS_NULL ON;
SET ARITHABORT ON;
SET NUMERIC_ROUNDABORT OFF;
SET XACT_ABORT ON;

-- Protect any existing project data.
IF EXISTS (SELECT 1 FROM sys.tables WHERE schema_id = SCHEMA_ID(N'dbo'))
    THROW 50001, 'NationalHealthcare already contains dbo tables. Inspect the existing schema before running this installer.', 1;

BEGIN TRY
    BEGIN TRANSACTION;

CREATE TABLE dbo.[Country] (
    [CountryID] INT IDENTITY(1,1) NOT NULL,
    [CountryName] NVARCHAR(150) NOT NULL,
    PRIMARY KEY ([CountryID]),
    CONSTRAINT uq_Country_1 UNIQUE ([CountryName])
);

CREATE TABLE dbo.[Province] (
    [ProvinceID] INT IDENTITY(1,1) NOT NULL,
    [CountryID] INT NOT NULL,
    [ProvinceName] NVARCHAR(150) NOT NULL,
    PRIMARY KEY ([ProvinceID]),
    CONSTRAINT uq_Province_1 UNIQUE ([CountryID], [ProvinceName]),
    CONSTRAINT fk_Province_1 FOREIGN KEY ([CountryID]) REFERENCES dbo.[Country] ([CountryID])
);

CREATE TABLE dbo.[District] (
    [DistrictID] INT IDENTITY(1,1) NOT NULL,
    [ProvinceID] INT NOT NULL,
    [DistrictName] NVARCHAR(150) NOT NULL,
    PRIMARY KEY ([DistrictID]),
    CONSTRAINT uq_District_1 UNIQUE ([ProvinceID], [DistrictName]),
    CONSTRAINT fk_District_1 FOREIGN KEY ([ProvinceID]) REFERENCES dbo.[Province] ([ProvinceID])
);

CREATE TABLE dbo.[FacilityType] (
    [FacilityTypeID] INT IDENTITY(1,1) NOT NULL,
    [TypeName] NVARCHAR(150) NOT NULL,
    [Description] NVARCHAR(MAX) NULL,
    PRIMARY KEY ([FacilityTypeID]),
    CONSTRAINT uq_FacilityType_1 UNIQUE ([TypeName])
);

CREATE TABLE dbo.[OwnershipType] (
    [OwnershipTypeID] INT IDENTITY(1,1) NOT NULL,
    [OwnershipName] NVARCHAR(150) NOT NULL,
    [Description] NVARCHAR(MAX) NULL,
    PRIMARY KEY ([OwnershipTypeID]),
    CONSTRAINT uq_OwnershipType_1 UNIQUE ([OwnershipName])
);

CREATE TABLE dbo.[Facility] (
    [FacilityID] INT IDENTITY(1,1) NOT NULL,
    [DistrictID] INT NOT NULL,
    [FacilityTypeID] INT NOT NULL,
    [OwnershipTypeID] INT NOT NULL,
    [FacilityName] NVARCHAR(150) NOT NULL,
    [RegistrationNumber] NVARCHAR(80) NOT NULL,
    [Address] NVARCHAR(255) NOT NULL,
    [ContactNumber] NVARCHAR(32) NULL,
    PRIMARY KEY ([FacilityID]),
    CONSTRAINT fk_Facility_1 FOREIGN KEY ([DistrictID]) REFERENCES dbo.[District] ([DistrictID]),
    CONSTRAINT fk_Facility_2 FOREIGN KEY ([FacilityTypeID]) REFERENCES dbo.[FacilityType] ([FacilityTypeID]),
    CONSTRAINT fk_Facility_3 FOREIGN KEY ([OwnershipTypeID]) REFERENCES dbo.[OwnershipType] ([OwnershipTypeID])
);

CREATE TABLE dbo.[ServiceType] (
    [ServiceTypeID] INT IDENTITY(1,1) NOT NULL,
    [ServiceName] NVARCHAR(150) NOT NULL,
    PRIMARY KEY ([ServiceTypeID]),
    CONSTRAINT uq_ServiceType_1 UNIQUE ([ServiceName])
);

CREATE TABLE dbo.[Department] (
    [DepartmentID] INT IDENTITY(1,1) NOT NULL,
    [FacilityID] INT NOT NULL,
    [DepartmentName] NVARCHAR(150) NOT NULL,
    [Location] NVARCHAR(150) NULL,
    PRIMARY KEY ([DepartmentID]),
    CONSTRAINT fk_Department_1 FOREIGN KEY ([FacilityID]) REFERENCES dbo.[Facility] ([FacilityID])
);

CREATE TABLE dbo.[Staff] (
    [StaffID] INT IDENTITY(1,1) NOT NULL,
    [DepartmentID] INT NOT NULL,
    [FullName] NVARCHAR(150) NOT NULL,
    [Role] NVARCHAR(80) NOT NULL,
    [StaffType] NVARCHAR(16) NOT NULL,
    [ContactNumber] NVARCHAR(32) NULL,
    [Email] NVARCHAR(254) NULL,
    [HireDate] DATE NOT NULL,
    PRIMARY KEY ([StaffID]),
    CONSTRAINT fk_Staff_1 FOREIGN KEY ([DepartmentID]) REFERENCES dbo.[Department] ([DepartmentID]),
    CONSTRAINT ck_Staff_1 CHECK (StaffType IN ('Medical', 'NonMedical'))
);

CREATE TABLE dbo.[Patient] (
    [PatientID] INT IDENTITY(1,1) NOT NULL,
    [FullName] NVARCHAR(150) NOT NULL,
    [DateOfBirth] DATE NOT NULL,
    [Gender] NVARCHAR(32) NOT NULL,
    [ContactNumber] NVARCHAR(32) NULL,
    [Address] NVARCHAR(255) NULL,
    [EmergencyContact] NVARCHAR(120) NULL,
    [RegistrationDate] DATE NOT NULL,
    PRIMARY KEY ([PatientID])
);

CREATE TABLE dbo.[MedicalStaff] (
    [StaffID] INT NOT NULL,
    [ClinicalSpecialty] NVARCHAR(150) NULL,
    [LicenseNumber] NVARCHAR(80) NULL,
    PRIMARY KEY ([StaffID]),
    CONSTRAINT fk_MedicalStaff_1 FOREIGN KEY ([StaffID]) REFERENCES dbo.[Staff] ([StaffID])
);

CREATE TABLE dbo.[NonMedicalStaff] (
    [StaffID] INT NOT NULL,
    [JobFunction] NVARCHAR(150) NOT NULL,
    PRIMARY KEY ([StaffID]),
    CONSTRAINT fk_NonMedicalStaff_1 FOREIGN KEY ([StaffID]) REFERENCES dbo.[Staff] ([StaffID])
);

CREATE TABLE dbo.[Diagnosis] (
    [DiagnosisID] INT IDENTITY(1,1) NOT NULL,
    [DiagnosisName] NVARCHAR(150) NOT NULL,
    [Description] NVARCHAR(MAX) NULL,
    PRIMARY KEY ([DiagnosisID])
);

CREATE TABLE dbo.[Medication] (
    [MedicationID] INT IDENTITY(1,1) NOT NULL,
    [MedicationName] NVARCHAR(150) NOT NULL,
    [Strength] NVARCHAR(150) NOT NULL,
    [Form] NVARCHAR(150) NOT NULL,
    PRIMARY KEY ([MedicationID])
);

CREATE TABLE dbo.[LabTest] (
    [LabTestID] INT IDENTITY(1,1) NOT NULL,
    [TestName] NVARCHAR(150) NOT NULL,
    [Description] NVARCHAR(MAX) NULL,
    [StandardCost] DECIMAL(12,2) NOT NULL,
    PRIMARY KEY ([LabTestID]),
    CONSTRAINT ck_LabTest_1 CHECK (StandardCost >= 0)
);

CREATE TABLE dbo.[ProcedureType] (
    [ProcedureTypeID] INT IDENTITY(1,1) NOT NULL,
    [ProcedureName] NVARCHAR(150) NOT NULL,
    [Description] NVARCHAR(MAX) NULL,
    PRIMARY KEY ([ProcedureTypeID])
);

CREATE TABLE dbo.[Ward] (
    [WardID] INT IDENTITY(1,1) NOT NULL,
    [FacilityID] INT NOT NULL,
    [WardName] NVARCHAR(150) NOT NULL,
    [WardType] NVARCHAR(150) NOT NULL,
    PRIMARY KEY ([WardID]),
    CONSTRAINT fk_Ward_1 FOREIGN KEY ([FacilityID]) REFERENCES dbo.[Facility] ([FacilityID])
);

CREATE TABLE dbo.[Bed] (
    [BedID] INT IDENTITY(1,1) NOT NULL,
    [WardID] INT NOT NULL,
    [BedNumber] NVARCHAR(32) NOT NULL,
    [BedStatus] NVARCHAR(32) NOT NULL,
    PRIMARY KEY ([BedID]),
    CONSTRAINT uq_Bed_1 UNIQUE ([WardID], [BedNumber]),
    CONSTRAINT fk_Bed_1 FOREIGN KEY ([WardID]) REFERENCES dbo.[Ward] ([WardID])
);

CREATE TABLE dbo.[BillableService] (
    [ServiceID] INT IDENTITY(1,1) NOT NULL,
    [ServiceName] NVARCHAR(150) NOT NULL,
    [StandardPrice] DECIMAL(12,2) NOT NULL,
    PRIMARY KEY ([ServiceID]),
    CONSTRAINT ck_BillableService_1 CHECK (StandardPrice >= 0)
);

CREATE TABLE dbo.[Invoice] (
    [InvoiceID] INT IDENTITY(1,1) NOT NULL,
    [PatientID] INT NOT NULL,
    [FacilityID] INT NOT NULL,
    [IssuedAt] DATETIME2(0) NOT NULL,
    [Status] NVARCHAR(32) NOT NULL,
    PRIMARY KEY ([InvoiceID]),
    CONSTRAINT fk_Invoice_1 FOREIGN KEY ([PatientID]) REFERENCES dbo.[Patient] ([PatientID]),
    CONSTRAINT fk_Invoice_2 FOREIGN KEY ([FacilityID]) REFERENCES dbo.[Facility] ([FacilityID])
);

CREATE TABLE dbo.[InvoiceItem] (
    [InvoiceItemID] INT IDENTITY(1,1) NOT NULL,
    [InvoiceID] INT NOT NULL,
    [ServiceID] INT NOT NULL,
    [Description] NVARCHAR(MAX) NULL,
    [Quantity] INT NOT NULL,
    [UnitPrice] DECIMAL(12,2) NOT NULL,
    PRIMARY KEY ([InvoiceItemID]),
    CONSTRAINT fk_InvoiceItem_1 FOREIGN KEY ([InvoiceID]) REFERENCES dbo.[Invoice] ([InvoiceID]),
    CONSTRAINT fk_InvoiceItem_2 FOREIGN KEY ([ServiceID]) REFERENCES dbo.[BillableService] ([ServiceID]),
    CONSTRAINT ck_InvoiceItem_1 CHECK (Quantity > 0),
    CONSTRAINT ck_InvoiceItem_2 CHECK (UnitPrice >= 0)
);

CREATE TABLE dbo.[Payment] (
    [PaymentID] INT IDENTITY(1,1) NOT NULL,
    [InvoiceID] INT NOT NULL,
    [PaidAt] DATETIME2(0) NOT NULL,
    [Amount] DECIMAL(12,2) NOT NULL,
    [PaymentMethod] NVARCHAR(40) NOT NULL,
    PRIMARY KEY ([PaymentID]),
    CONSTRAINT fk_Payment_1 FOREIGN KEY ([InvoiceID]) REFERENCES dbo.[Invoice] ([InvoiceID]),
    CONSTRAINT ck_Payment_1 CHECK (Amount > 0)
);

CREATE TABLE dbo.[InventoryItem] (
    [ItemID] INT IDENTITY(1,1) NOT NULL,
    [MedicationID] INT NULL,
    [ItemName] NVARCHAR(150) NOT NULL,
    [Category] NVARCHAR(150) NOT NULL,
    [UnitOfMeasure] NVARCHAR(40) NOT NULL,
    PRIMARY KEY ([ItemID]),
    CONSTRAINT fk_InventoryItem_1 FOREIGN KEY ([MedicationID]) REFERENCES dbo.[Medication] ([MedicationID])
);

CREATE TABLE dbo.[FacilityStock] (
    [StockID] INT IDENTITY(1,1) NOT NULL,
    [FacilityID] INT NOT NULL,
    [ItemID] INT NOT NULL,
    [ReorderLevel] DECIMAL(12,3) NOT NULL,
    PRIMARY KEY ([StockID]),
    CONSTRAINT uq_FacilityStock_1 UNIQUE ([FacilityID], [ItemID]),
    CONSTRAINT fk_FacilityStock_1 FOREIGN KEY ([FacilityID]) REFERENCES dbo.[Facility] ([FacilityID]),
    CONSTRAINT fk_FacilityStock_2 FOREIGN KEY ([ItemID]) REFERENCES dbo.[InventoryItem] ([ItemID]),
    CONSTRAINT ck_FacilityStock_1 CHECK (ReorderLevel >= 0)
);

CREATE TABLE dbo.[StockMovement] (
    [MovementID] INT IDENTITY(1,1) NOT NULL,
    [StockID] INT NOT NULL,
    [MovementType] NVARCHAR(16) NOT NULL,
    [Quantity] DECIMAL(12,3) NOT NULL,
    [RecordedAt] DATETIME2(0) NOT NULL,
    [Reference] NVARCHAR(150) NULL,
    PRIMARY KEY ([MovementID]),
    CONSTRAINT fk_StockMovement_1 FOREIGN KEY ([StockID]) REFERENCES dbo.[FacilityStock] ([StockID]),
    CONSTRAINT ck_StockMovement_1 CHECK ((MovementType IN ('Receipt', 'Issue') AND Quantity > 0) OR (MovementType = 'Adjustment' AND Quantity <> 0))
);

CREATE TABLE dbo.[DepartmentService] (
    [DepartmentID] INT NOT NULL,
    [ServiceTypeID] INT NOT NULL,
    PRIMARY KEY ([DepartmentID], [ServiceTypeID]),
    CONSTRAINT fk_DepartmentService_1 FOREIGN KEY ([DepartmentID]) REFERENCES dbo.[Department] ([DepartmentID]),
    CONSTRAINT fk_DepartmentService_2 FOREIGN KEY ([ServiceTypeID]) REFERENCES dbo.[ServiceType] ([ServiceTypeID])
);

CREATE TABLE dbo.[Appointment] (
    [AppointmentID] INT IDENTITY(1,1) NOT NULL,
    [PatientID] INT NOT NULL,
    [DoctorID] INT NOT NULL,
    [FacilityID] INT NOT NULL,
    [AppointmentDateTime] DATETIME2(0) NOT NULL,
    [Reason] NVARCHAR(150) NULL,
    [Status] NVARCHAR(32) NOT NULL,
    PRIMARY KEY ([AppointmentID]),
    CONSTRAINT fk_Appointment_1 FOREIGN KEY ([PatientID]) REFERENCES dbo.[Patient] ([PatientID]),
    CONSTRAINT fk_Appointment_2 FOREIGN KEY ([DoctorID]) REFERENCES dbo.[MedicalStaff] ([StaffID]),
    CONSTRAINT fk_Appointment_3 FOREIGN KEY ([FacilityID]) REFERENCES dbo.[Facility] ([FacilityID])
);

CREATE TABLE dbo.[Encounter] (
    [EncounterID] INT IDENTITY(1,1) NOT NULL,
    [DepartmentID] INT NOT NULL,
    [ServiceTypeID] INT NOT NULL,
    [PatientID] INT NOT NULL,
    [AppointmentID] INT NULL,
    [StartedAt] DATETIME2(0) NOT NULL,
    [EndedAt] DATETIME2(0) NULL,
    [Status] NVARCHAR(32) NOT NULL,
    PRIMARY KEY ([EncounterID]),
    CONSTRAINT fk_Encounter_1 FOREIGN KEY ([DepartmentID], [ServiceTypeID]) REFERENCES dbo.[DepartmentService] ([DepartmentID], [ServiceTypeID]),
    CONSTRAINT fk_Encounter_2 FOREIGN KEY ([PatientID]) REFERENCES dbo.[Patient] ([PatientID]),
    CONSTRAINT fk_Encounter_3 FOREIGN KEY ([AppointmentID]) REFERENCES dbo.[Appointment] ([AppointmentID]),
    CONSTRAINT ck_Encounter_1 CHECK (EndedAt IS NULL OR EndedAt >= StartedAt)
);

CREATE TABLE dbo.[Consultation] (
    [ConsultationID] INT IDENTITY(1,1) NOT NULL,
    [EncounterID] INT NOT NULL,
    [ConsultationDate] DATETIME2(0) NOT NULL,
    [Notes] NVARCHAR(MAX) NULL,
    PRIMARY KEY ([ConsultationID]),
    CONSTRAINT uq_Consultation_1 UNIQUE ([EncounterID]),
    CONSTRAINT fk_Consultation_1 FOREIGN KEY ([EncounterID]) REFERENCES dbo.[Encounter] ([EncounterID])
);

CREATE TABLE dbo.[ConsultationDiagnosis] (
    [ConsultationID] INT NOT NULL,
    [DiagnosisID] INT NOT NULL,
    [DiagnosisNotes] NVARCHAR(MAX) NULL,
    PRIMARY KEY ([ConsultationID], [DiagnosisID]),
    CONSTRAINT fk_ConsultationDiagnosis_1 FOREIGN KEY ([ConsultationID]) REFERENCES dbo.[Consultation] ([ConsultationID]),
    CONSTRAINT fk_ConsultationDiagnosis_2 FOREIGN KEY ([DiagnosisID]) REFERENCES dbo.[Diagnosis] ([DiagnosisID])
);

CREATE TABLE dbo.[Prescription] (
    [PrescriptionID] INT IDENTITY(1,1) NOT NULL,
    [ConsultationID] INT NOT NULL,
    [PrescribedDate] DATE NOT NULL,
    PRIMARY KEY ([PrescriptionID]),
    CONSTRAINT fk_Prescription_1 FOREIGN KEY ([ConsultationID]) REFERENCES dbo.[Consultation] ([ConsultationID])
);

CREATE TABLE dbo.[PrescriptionItem] (
    [PrescriptionID] INT NOT NULL,
    [MedicationID] INT NOT NULL,
    [Dosage] NVARCHAR(150) NOT NULL,
    [Frequency] NVARCHAR(150) NOT NULL,
    [Duration] NVARCHAR(150) NOT NULL,
    [Instructions] NVARCHAR(MAX) NULL,
    PRIMARY KEY ([PrescriptionID], [MedicationID]),
    CONSTRAINT fk_PrescriptionItem_1 FOREIGN KEY ([PrescriptionID]) REFERENCES dbo.[Prescription] ([PrescriptionID]),
    CONSTRAINT fk_PrescriptionItem_2 FOREIGN KEY ([MedicationID]) REFERENCES dbo.[Medication] ([MedicationID])
);

CREATE TABLE dbo.[LabOrder] (
    [LabOrderID] INT IDENTITY(1,1) NOT NULL,
    [ConsultationID] INT NOT NULL,
    [LabTestID] INT NOT NULL,
    [OrderedAt] DATETIME2(0) NOT NULL,
    [Status] NVARCHAR(32) NOT NULL,
    [Result] NVARCHAR(MAX) NULL,
    [ResultDate] DATETIME2(0) NULL,
    PRIMARY KEY ([LabOrderID]),
    CONSTRAINT fk_LabOrder_1 FOREIGN KEY ([ConsultationID]) REFERENCES dbo.[Consultation] ([ConsultationID]),
    CONSTRAINT fk_LabOrder_2 FOREIGN KEY ([LabTestID]) REFERENCES dbo.[LabTest] ([LabTestID]),
    CONSTRAINT ck_LabOrder_1 CHECK (ResultDate IS NULL OR ResultDate >= OrderedAt)
);

CREATE TABLE dbo.[PatientProcedure] (
    [PatientProcedureID] INT IDENTITY(1,1) NOT NULL,
    [EncounterID] INT NOT NULL,
    [ProcedureTypeID] INT NOT NULL,
    [ResponsibleStaffID] INT NOT NULL,
    [ScheduledAt] DATETIME2(0) NULL,
    [PerformedAt] DATETIME2(0) NULL,
    [Status] NVARCHAR(32) NOT NULL,
    [OutcomeNotes] NVARCHAR(MAX) NULL,
    PRIMARY KEY ([PatientProcedureID]),
    CONSTRAINT fk_PatientProcedure_1 FOREIGN KEY ([EncounterID]) REFERENCES dbo.[Encounter] ([EncounterID]),
    CONSTRAINT fk_PatientProcedure_2 FOREIGN KEY ([ProcedureTypeID]) REFERENCES dbo.[ProcedureType] ([ProcedureTypeID]),
    CONSTRAINT fk_PatientProcedure_3 FOREIGN KEY ([ResponsibleStaffID]) REFERENCES dbo.[MedicalStaff] ([StaffID])
);

CREATE TABLE dbo.[Admission] (
    [AdmissionID] INT IDENTITY(1,1) NOT NULL,
    [EncounterID] INT NOT NULL,
    [BedID] INT NOT NULL,
    [AdmissionDate] DATETIME2(0) NOT NULL,
    [DischargeDate] DATETIME2(0) NULL,
    [AdmissionReason] NVARCHAR(150) NULL,
    [Status] NVARCHAR(32) NOT NULL,
    PRIMARY KEY ([AdmissionID]),
    CONSTRAINT uq_Admission_1 UNIQUE ([EncounterID]),
    CONSTRAINT fk_Admission_1 FOREIGN KEY ([EncounterID]) REFERENCES dbo.[Encounter] ([EncounterID]),
    CONSTRAINT fk_Admission_2 FOREIGN KEY ([BedID]) REFERENCES dbo.[Bed] ([BedID]),
    CONSTRAINT ck_Admission_1 CHECK (DischargeDate IS NULL OR DischargeDate >= AdmissionDate)
);

-- A booking can have one linked encounter. Multiple walk-ins are allowed.
CREATE UNIQUE INDEX UX_Encounter_Appointment ON dbo.Encounter (AppointmentID)
    WHERE AppointmentID IS NOT NULL;

-- A bed can have only one admission without a discharge date.
CREATE UNIQUE INDEX UX_Admission_ActiveBed ON dbo.Admission (BedID)
    WHERE DischargeDate IS NULL;

INSERT INTO dbo.[Country] ([CountryName]) VALUES ('Pakistan');
INSERT INTO dbo.[FacilityType] ([TypeName]) VALUES ('Hospital'), ('Clinic');
INSERT INTO dbo.[OwnershipType] ([OwnershipName]) VALUES ('Public'), ('Private');
INSERT INTO dbo.[ServiceType] ([ServiceName]) VALUES ('OPD'), ('IPD'), ('Emergency');
    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;

SELECT COUNT(*) AS TableCount
FROM sys.tables
WHERE schema_id = SCHEMA_ID(N'dbo');
