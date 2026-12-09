USE [NationalHealthcare];

SELECT COUNT(*) AS TableCount
FROM sys.tables
WHERE schema_id = SCHEMA_ID(N'dbo');

SELECT [name] AS TableName
FROM sys.tables
WHERE schema_id = SCHEMA_ID(N'dbo')
ORDER BY [name];

USE [NationalHealthcare];

SELECT CountryName FROM dbo.Country;
SELECT TypeName FROM dbo.FacilityType;
SELECT OwnershipName FROM dbo.OwnershipType;
SELECT ServiceName FROM dbo.ServiceType;


USE [NationalHealthcare];
GO

SET XACT_ABORT ON;
BEGIN TRANSACTION;

INSERT INTO dbo.Province (CountryID, ProvinceName)
SELECT c.CountryID, v.ProvinceName
FROM dbo.Country AS c
CROSS JOIN (VALUES (N'Punjab'), (N'Sindh')) AS v(ProvinceName)
WHERE c.CountryName = N'Pakistan'
  AND NOT EXISTS (
      SELECT 1
      FROM dbo.Province AS p
      WHERE p.CountryID = c.CountryID
        AND p.ProvinceName = v.ProvinceName
  );

INSERT INTO dbo.District (ProvinceID, DistrictName)
SELECT p.ProvinceID, v.DistrictName
FROM (VALUES (N'Punjab', N'Lahore'), (N'Sindh', N'Hyderabad'))
    AS v(ProvinceName, DistrictName)
JOIN dbo.Province AS p ON p.ProvinceName = v.ProvinceName
JOIN dbo.Country AS c ON c.CountryID = p.CountryID
WHERE c.CountryName = N'Pakistan'
  AND NOT EXISTS (
      SELECT 1
      FROM dbo.District AS d
      WHERE d.ProvinceID = p.ProvinceID
        AND d.DistrictName = v.DistrictName
  );

INSERT INTO dbo.Facility
    (DistrictID, FacilityTypeID, OwnershipTypeID,
     FacilityName, RegistrationNumber, [Address])
SELECT d.DistrictID, ft.FacilityTypeID, ot.OwnershipTypeID,
       v.FacilityName, v.RegistrationNumber, v.DistrictName
FROM (VALUES
    (N'Punjab', N'Lahore', N'Hospital', N'Public', N'Lahore Demo General Hospital', N'DEMO-F001'),
    (N'Punjab', N'Lahore', N'Clinic', N'Private', N'Lahore Demo Family Clinic', N'DEMO-F002'),
    (N'Sindh', N'Hyderabad', N'Hospital', N'Private', N'Hyderabad Demo Medical Hospital', N'DEMO-F003'),
    (N'Sindh', N'Hyderabad', N'Clinic', N'Public', N'Hyderabad Demo Community Clinic', N'DEMO-F004')
) AS v(ProvinceName, DistrictName, FacilityType, OwnershipType, FacilityName, RegistrationNumber)
JOIN dbo.Province AS p ON p.ProvinceName = v.ProvinceName
JOIN dbo.Country AS c ON c.CountryID = p.CountryID
JOIN dbo.District AS d ON d.ProvinceID = p.ProvinceID
                     AND d.DistrictName = v.DistrictName
JOIN dbo.FacilityType AS ft ON ft.TypeName = v.FacilityType
JOIN dbo.OwnershipType AS ot ON ot.OwnershipName = v.OwnershipType
WHERE c.CountryName = N'Pakistan'
  AND NOT EXISTS (
      SELECT 1
      FROM dbo.Facility AS f
      WHERE f.RegistrationNumber = v.RegistrationNumber
  );

COMMIT TRANSACTION;

SELECT f.RegistrationNumber, f.FacilityName, d.DistrictName,
       p.ProvinceName, ft.TypeName, ot.OwnershipName
FROM dbo.Facility AS f
JOIN dbo.District AS d ON d.DistrictID = f.DistrictID
JOIN dbo.Province AS p ON p.ProvinceID = d.ProvinceID
JOIN dbo.FacilityType AS ft ON ft.FacilityTypeID = f.FacilityTypeID
JOIN dbo.OwnershipType AS ot ON ot.OwnershipTypeID = f.OwnershipTypeID
WHERE f.RegistrationNumber IN (N'DEMO-F001', N'DEMO-F002', N'DEMO-F003', N'DEMO-F004')
ORDER BY f.RegistrationNumber;



USE [NationalHealthcare];
GO

SET XACT_ABORT ON;
BEGIN TRANSACTION;

DECLARE @Offerings TABLE (
    RegistrationNumber NVARCHAR(80),
    DepartmentName NVARCHAR(150),
    ServiceName NVARCHAR(150)
);

INSERT INTO @Offerings VALUES
    (N'DEMO-F001', N'General Medicine', N'OPD'),
    (N'DEMO-F001', N'General Medicine', N'IPD'),
    (N'DEMO-F001', N'Emergency Department', N'Emergency'),
    (N'DEMO-F002', N'Family Medicine', N'OPD'),
    (N'DEMO-F003', N'General Medicine', N'OPD'),
    (N'DEMO-F003', N'General Medicine', N'IPD'),
    (N'DEMO-F004', N'Primary Care', N'OPD');

INSERT INTO dbo.Department (FacilityID, DepartmentName)
SELECT DISTINCT f.FacilityID, o.DepartmentName
FROM @Offerings AS o
JOIN dbo.Facility AS f ON f.RegistrationNumber = o.RegistrationNumber
WHERE NOT EXISTS (
    SELECT 1
    FROM dbo.Department AS d
    WHERE d.FacilityID = f.FacilityID
      AND d.DepartmentName = o.DepartmentName
);

INSERT INTO dbo.DepartmentService (DepartmentID, ServiceTypeID)
SELECT d.DepartmentID, s.ServiceTypeID
FROM @Offerings AS o
JOIN dbo.Facility AS f ON f.RegistrationNumber = o.RegistrationNumber
JOIN dbo.Department AS d ON d.FacilityID = f.FacilityID
                         AND d.DepartmentName = o.DepartmentName
JOIN dbo.ServiceType AS s ON s.ServiceName = o.ServiceName
WHERE NOT EXISTS (
    SELECT 1
    FROM dbo.DepartmentService AS ds
    WHERE ds.DepartmentID = d.DepartmentID
      AND ds.ServiceTypeID = s.ServiceTypeID
);

COMMIT TRANSACTION;

SELECT f.FacilityName, d.DepartmentName, s.ServiceName
FROM @Offerings AS o
JOIN dbo.Facility AS f ON f.RegistrationNumber = o.RegistrationNumber
JOIN dbo.Department AS d ON d.FacilityID = f.FacilityID
                         AND d.DepartmentName = o.DepartmentName
JOIN dbo.DepartmentService AS ds ON ds.DepartmentID = d.DepartmentID
JOIN dbo.ServiceType AS s ON s.ServiceTypeID = ds.ServiceTypeID
                         AND s.ServiceName = o.ServiceName
ORDER BY f.RegistrationNumber, d.DepartmentName, s.ServiceName;



USE [NationalHealthcare];
GO

SET XACT_ABORT ON;
BEGIN TRANSACTION;

DECLARE @DepartmentID INT = (
    SELECT d.DepartmentID
    FROM dbo.Department AS d
    JOIN dbo.Facility AS f ON f.FacilityID = d.FacilityID
    WHERE f.RegistrationNumber = N'DEMO-F001'
      AND d.DepartmentName = N'General Medicine'
);

IF @DepartmentID IS NULL
    THROW 50002, 'Demo General Medicine department was not found.', 1;

IF NOT EXISTS (SELECT 1 FROM dbo.Staff WHERE Email = N'doctor1@example.test')
BEGIN
    INSERT INTO dbo.Staff
        (DepartmentID, FullName, [Role], StaffType, Email, HireDate)
    VALUES
        (@DepartmentID, N'Dr. Hira Demo', N'Doctor', N'Medical',
         N'doctor1@example.test', '20250115');

    INSERT INTO dbo.MedicalStaff (StaffID, ClinicalSpecialty, LicenseNumber)
    VALUES (CONVERT(INT, SCOPE_IDENTITY()), N'Internal Medicine', N'DEMO-L001');
END;

IF NOT EXISTS (SELECT 1 FROM dbo.Staff WHERE Email = N'reception1@example.test')
BEGIN
    INSERT INTO dbo.Staff
        (DepartmentID, FullName, [Role], StaffType, Email, HireDate)
    VALUES
        (@DepartmentID, N'Ali Demo', N'Receptionist', N'NonMedical',
         N'reception1@example.test', '20250201');

    INSERT INTO dbo.NonMedicalStaff (StaffID, JobFunction)
    VALUES (CONVERT(INT, SCOPE_IDENTITY()), N'Patient registration');
END;

IF NOT EXISTS (
    SELECT 1 FROM dbo.Patient
    WHERE FullName = N'Sara Demo' AND DateOfBirth = '19980412'
)
BEGIN
    INSERT INTO dbo.Patient (FullName, DateOfBirth, Gender, RegistrationDate)
    VALUES (N'Sara Demo', '19980412', N'Female', '20261128');
END;

COMMIT TRANSACTION;

SELECT s.StaffID, s.FullName, s.[Role], s.StaffType,
       m.ClinicalSpecialty, n.JobFunction
FROM dbo.Staff AS s
LEFT JOIN dbo.MedicalStaff AS m ON m.StaffID = s.StaffID
LEFT JOIN dbo.NonMedicalStaff AS n ON n.StaffID = s.StaffID
WHERE s.Email IN (N'doctor1@example.test', N'reception1@example.test');

SELECT PatientID, FullName, RegistrationDate
FROM dbo.Patient
WHERE FullName = N'Sara Demo' AND DateOfBirth = '19980412';



USE [NationalHealthcare];
GO

SET XACT_ABORT ON;

DECLARE @FacilityID INT, @DepartmentID INT, @DoctorID INT,
        @PatientID INT, @ServiceTypeID INT, @AppointmentID INT,
        @EncounterID INT;
DECLARE @VisitAt DATETIME2(0) = '2026-11-28T10:00:00';

SELECT @FacilityID = f.FacilityID, @DepartmentID = d.DepartmentID,
       @ServiceTypeID = st.ServiceTypeID, @DoctorID = s.StaffID
FROM dbo.Facility AS f
JOIN dbo.Department AS d ON d.FacilityID = f.FacilityID
JOIN dbo.DepartmentService AS ds ON ds.DepartmentID = d.DepartmentID
JOIN dbo.ServiceType AS st ON st.ServiceTypeID = ds.ServiceTypeID
JOIN dbo.Staff AS s ON s.DepartmentID = d.DepartmentID
JOIN dbo.MedicalStaff AS m ON m.StaffID = s.StaffID
WHERE f.RegistrationNumber = N'DEMO-F001'
  AND d.DepartmentName = N'General Medicine'
  AND st.ServiceName = N'OPD'
  AND s.Email = N'doctor1@example.test'
  AND s.[Role] = N'Doctor';

SELECT @PatientID = PatientID
FROM dbo.Patient
WHERE FullName = N'Sara Demo' AND DateOfBirth = '19980412';

IF @DoctorID IS NULL OR @PatientID IS NULL
    THROW 50003, 'The demo doctor, patient, or OPD service is missing.', 1;

BEGIN TRANSACTION;

SELECT @AppointmentID = AppointmentID
FROM dbo.Appointment
WHERE PatientID = @PatientID AND DoctorID = @DoctorID
  AND FacilityID = @FacilityID AND AppointmentDateTime = @VisitAt;

IF @AppointmentID IS NULL
BEGIN
    INSERT INTO dbo.Appointment
        (PatientID, DoctorID, FacilityID, AppointmentDateTime, Reason, [Status])
    VALUES
        (@PatientID, @DoctorID, @FacilityID, @VisitAt, N'Demo OPD visit', N'Completed');

    SET @AppointmentID = CONVERT(INT, SCOPE_IDENTITY());
END;

SELECT @EncounterID = EncounterID
FROM dbo.Encounter
WHERE AppointmentID = @AppointmentID;

IF @EncounterID IS NULL
BEGIN
    INSERT INTO dbo.Encounter
        (DepartmentID, ServiceTypeID, PatientID, AppointmentID, StartedAt, EndedAt, [Status])
    VALUES
        (@DepartmentID, @ServiceTypeID, @PatientID, @AppointmentID,
         @VisitAt, DATEADD(MINUTE, 25, @VisitAt), N'Completed');

    SET @EncounterID = CONVERT(INT, SCOPE_IDENTITY());
END;

IF NOT EXISTS (SELECT 1 FROM dbo.Consultation WHERE EncounterID = @EncounterID)
    INSERT INTO dbo.Consultation (EncounterID, ConsultationDate, Notes)
    VALUES (@EncounterID, DATEADD(MINUTE, 5, @VisitAt), N'Synthetic consultation record');

COMMIT TRANSACTION;

SELECT p.FullName AS Patient, f.FacilityName, st.ServiceName,
       a.AppointmentID, a.AppointmentDateTime, e.EncounterID,
       c.ConsultationID, c.ConsultationDate
FROM dbo.Appointment AS a
JOIN dbo.Patient AS p ON p.PatientID = a.PatientID
JOIN dbo.Facility AS f ON f.FacilityID = a.FacilityID
JOIN dbo.Encounter AS e ON e.AppointmentID = a.AppointmentID
JOIN dbo.ServiceType AS st ON st.ServiceTypeID = e.ServiceTypeID
JOIN dbo.Consultation AS c ON c.EncounterID = e.EncounterID
WHERE a.AppointmentID = @AppointmentID;






USE [NationalHealthcare];
GO

SET XACT_ABORT ON;

DECLARE @ConsultationID INT = 1;
DECLARE @OrderedAt DATETIME2(0) = '2026-11-28T10:10:00';

IF NOT EXISTS (
    SELECT 1
    FROM dbo.Consultation AS c
    JOIN dbo.Encounter AS e ON e.EncounterID = c.EncounterID
    JOIN dbo.Patient AS p ON p.PatientID = e.PatientID
    WHERE c.ConsultationID = @ConsultationID
      AND p.FullName = N'Sara Demo'
      AND p.DateOfBirth = '19980412'
)
    THROW 50004, 'Sara Demo consultation was not found.', 1;

BEGIN TRANSACTION;

IF NOT EXISTS (
    SELECT 1 FROM dbo.Diagnosis WHERE DiagnosisName = N'Demo headache'
)
    INSERT INTO dbo.Diagnosis (DiagnosisName, [Description])
    VALUES (N'Demo headache', N'Fictional diagnosis for the database prototype');

DECLARE @DiagnosisID INT = (
    SELECT DiagnosisID FROM dbo.Diagnosis
    WHERE DiagnosisName = N'Demo headache'
);

IF NOT EXISTS (
    SELECT 1 FROM dbo.ConsultationDiagnosis
    WHERE ConsultationID = @ConsultationID AND DiagnosisID = @DiagnosisID
)
    INSERT INTO dbo.ConsultationDiagnosis
        (ConsultationID, DiagnosisID, DiagnosisNotes)
    VALUES (@ConsultationID, @DiagnosisID, N'Synthetic sample record');

IF NOT EXISTS (
    SELECT 1 FROM dbo.LabTest WHERE TestName = N'Demo complete blood count'
)
    INSERT INTO dbo.LabTest (TestName, [Description], StandardCost)
    VALUES (N'Demo complete blood count', N'Fictional lab catalog entry', 800.00);

DECLARE @LabTestID INT = (
    SELECT LabTestID FROM dbo.LabTest
    WHERE TestName = N'Demo complete blood count'
);

IF NOT EXISTS (
    SELECT 1 FROM dbo.LabOrder
    WHERE ConsultationID = @ConsultationID
      AND LabTestID = @LabTestID AND OrderedAt = @OrderedAt
)
    INSERT INTO dbo.LabOrder (ConsultationID, LabTestID, OrderedAt, [Status])
    VALUES (@ConsultationID, @LabTestID, @OrderedAt, N'Pending');

COMMIT TRANSACTION;

SELECT cd.ConsultationID, d.DiagnosisName, cd.DiagnosisNotes
FROM dbo.ConsultationDiagnosis AS cd
JOIN dbo.Diagnosis AS d ON d.DiagnosisID = cd.DiagnosisID
WHERE cd.ConsultationID = @ConsultationID;

SELECT lo.ConsultationID, lt.TestName, lo.OrderedAt, lo.[Status], lo.[Result]
FROM dbo.LabOrder AS lo
JOIN dbo.LabTest AS lt ON lt.LabTestID = lo.LabTestID
WHERE lo.ConsultationID = @ConsultationID;





USE [NationalHealthcare];
GO

SET XACT_ABORT ON;

DECLARE @ConsultationID INT = 1;
DECLARE @PrescribedDate DATE = '20261128';
DECLARE @MedicationID INT, @PrescriptionID INT;

IF NOT EXISTS (
    SELECT 1
    FROM dbo.Consultation AS c
    JOIN dbo.Encounter AS e ON e.EncounterID = c.EncounterID
    JOIN dbo.Patient AS p ON p.PatientID = e.PatientID
    WHERE c.ConsultationID = @ConsultationID
      AND p.FullName = N'Sara Demo'
      AND p.DateOfBirth = '19980412'
)
    THROW 50005, 'Sara Demo consultation was not found.', 1;

BEGIN TRANSACTION;

SELECT @MedicationID = MedicationID
FROM dbo.Medication
WHERE MedicationName = N'Demo Medication A'
  AND Strength = N'Demo strength'
  AND Form = N'Tablet';

IF @MedicationID IS NULL
BEGIN
    INSERT INTO dbo.Medication (MedicationName, Strength, Form)
    VALUES (N'Demo Medication A', N'Demo strength', N'Tablet');

    SET @MedicationID = CONVERT(INT, SCOPE_IDENTITY());
END;

SELECT @PrescriptionID = pr.PrescriptionID
FROM dbo.Prescription AS pr
JOIN dbo.PrescriptionItem AS pi ON pi.PrescriptionID = pr.PrescriptionID
WHERE pr.ConsultationID = @ConsultationID
  AND pr.PrescribedDate = @PrescribedDate
  AND pi.MedicationID = @MedicationID;

IF @PrescriptionID IS NULL
BEGIN
    INSERT INTO dbo.Prescription (ConsultationID, PrescribedDate)
    VALUES (@ConsultationID, @PrescribedDate);

    SET @PrescriptionID = CONVERT(INT, SCOPE_IDENTITY());

    INSERT INTO dbo.PrescriptionItem
        (PrescriptionID, MedicationID, Dosage, Frequency, Duration, Instructions)
    VALUES
        (@PrescriptionID, @MedicationID, N'Demo dose', N'Demo frequency',
         N'Demo duration', N'Fictional record for the database prototype');
END;

COMMIT TRANSACTION;

SELECT pr.ConsultationID, pr.PrescriptionID, m.MedicationName,
       pi.Dosage, pi.Frequency, pi.Duration
FROM dbo.Prescription AS pr
JOIN dbo.PrescriptionItem AS pi ON pi.PrescriptionID = pr.PrescriptionID
JOIN dbo.Medication AS m ON m.MedicationID = pi.MedicationID
WHERE pr.PrescriptionID = @PrescriptionID;





USE [NationalHealthcare];
GO

SET XACT_ABORT ON;

DECLARE @FacilityID INT, @DepartmentID INT, @ServiceTypeID INT,
        @PatientID INT, @WardID INT, @BedID INT, @EncounterID INT;
DECLARE @AdmittedAt DATETIME2(0) = '2026-11-28T12:00:00';

SELECT @FacilityID = f.FacilityID,
       @DepartmentID = d.DepartmentID,
       @ServiceTypeID = st.ServiceTypeID
FROM dbo.Facility AS f
JOIN dbo.Department AS d ON d.FacilityID = f.FacilityID
JOIN dbo.DepartmentService AS ds ON ds.DepartmentID = d.DepartmentID
JOIN dbo.ServiceType AS st ON st.ServiceTypeID = ds.ServiceTypeID
WHERE f.RegistrationNumber = N'DEMO-F001'
  AND d.DepartmentName = N'General Medicine'
  AND st.ServiceName = N'IPD';

SELECT @PatientID = PatientID
FROM dbo.Patient
WHERE FullName = N'Sara Demo' AND DateOfBirth = '19980412';

IF @DepartmentID IS NULL OR @PatientID IS NULL
    THROW 50006, 'The demo patient or IPD department was not found.', 1;

BEGIN TRANSACTION;

SELECT @WardID = WardID
FROM dbo.Ward
WHERE FacilityID = @FacilityID AND WardName = N'Demo Medical Ward';

IF @WardID IS NULL
BEGIN
    INSERT INTO dbo.Ward (FacilityID, WardName, WardType)
    VALUES (@FacilityID, N'Demo Medical Ward', N'Medical');

    SET @WardID = CONVERT(INT, SCOPE_IDENTITY());
END;

SELECT @BedID = BedID
FROM dbo.Bed
WHERE WardID = @WardID AND BedNumber = N'DEMO-B01';

IF @BedID IS NULL
BEGIN
    INSERT INTO dbo.Bed (WardID, BedNumber, BedStatus)
    VALUES (@WardID, N'DEMO-B01', N'In Service');

    SET @BedID = CONVERT(INT, SCOPE_IDENTITY());
END;

SELECT @EncounterID = EncounterID
FROM dbo.Encounter
WHERE PatientID = @PatientID AND DepartmentID = @DepartmentID
  AND ServiceTypeID = @ServiceTypeID AND StartedAt = @AdmittedAt
  AND AppointmentID IS NULL;

IF @EncounterID IS NULL
BEGIN
    INSERT INTO dbo.Encounter
        (DepartmentID, ServiceTypeID, PatientID, StartedAt, [Status])
    VALUES
        (@DepartmentID, @ServiceTypeID, @PatientID, @AdmittedAt, N'In Progress');

    SET @EncounterID = CONVERT(INT, SCOPE_IDENTITY());
END;

IF NOT EXISTS (SELECT 1 FROM dbo.Admission WHERE EncounterID = @EncounterID)
BEGIN
    IF EXISTS (
        SELECT 1 FROM dbo.Admission
        WHERE BedID = @BedID AND DischargeDate IS NULL
    )
        THROW 50007, 'The demo bed already has an active admission.', 1;

    INSERT INTO dbo.Admission
        (EncounterID, BedID, AdmissionDate, AdmissionReason, [Status])
    VALUES
        (@EncounterID, @BedID, @AdmittedAt, N'Fictional IPD admission', N'Admitted');
END;

COMMIT TRANSACTION;

SELECT p.FullName AS Patient, f.FacilityName, w.WardName, b.BedNumber,
       e.EncounterID, a.AdmissionID, a.AdmissionDate, a.DischargeDate,
       CASE WHEN a.DischargeDate IS NULL THEN N'Occupied'
            ELSE N'Discharged' END AS AdmissionState
FROM dbo.Admission AS a
JOIN dbo.Encounter AS e ON e.EncounterID = a.EncounterID
JOIN dbo.Patient AS p ON p.PatientID = e.PatientID
JOIN dbo.Bed AS b ON b.BedID = a.BedID
JOIN dbo.Ward AS w ON w.WardID = b.WardID
JOIN dbo.Facility AS f ON f.FacilityID = w.FacilityID
WHERE a.EncounterID = @EncounterID;




USE [NationalHealthcare];
GO

SET XACT_ABORT ON;

DECLARE @AdmissionID INT = 1;
DECLARE @DischargedAt DATETIME2(0) = '2026-11-28T16:00:00';

BEGIN TRANSACTION;

UPDATE a
SET a.DischargeDate = @DischargedAt,
    a.[Status] = N'Discharged'
FROM dbo.Admission AS a
JOIN dbo.Encounter AS e ON e.EncounterID = a.EncounterID
JOIN dbo.Patient AS p ON p.PatientID = e.PatientID
JOIN dbo.Bed AS b ON b.BedID = a.BedID
WHERE a.AdmissionID = @AdmissionID
  AND e.EncounterID = 2
  AND p.FullName = N'Sara Demo'
  AND p.DateOfBirth = '19980412'
  AND b.BedNumber = N'DEMO-B01'
  AND a.DischargeDate IS NULL
  AND @DischargedAt >= a.AdmissionDate
  AND @DischargedAt >= e.StartedAt;

IF @@ROWCOUNT <> 1
    THROW 50008, 'Expected one active demo admission to discharge.', 1;

UPDATE dbo.Encounter
SET EndedAt = @DischargedAt, [Status] = N'Completed'
WHERE EncounterID = 2;

COMMIT TRANSACTION;

SELECT a.AdmissionID, a.[Status] AS AdmissionStatus,
       a.DischargeDate, e.[Status] AS EncounterStatus, b.BedNumber,
       CASE
           WHEN EXISTS (
               SELECT 1 FROM dbo.Admission AS active
               WHERE active.BedID = b.BedID
                 AND active.DischargeDate IS NULL
           ) THEN N'Occupied'
           WHEN b.BedStatus = N'In Service' THEN N'Available'
           ELSE N'Unavailable'
       END AS CurrentBedAvailability
FROM dbo.Admission AS a
JOIN dbo.Encounter AS e ON e.EncounterID = a.EncounterID
JOIN dbo.Bed AS b ON b.BedID = a.BedID
WHERE a.AdmissionID = @AdmissionID;





USE [NationalHealthcare];
GO

CREATE OR ALTER VIEW dbo.vw_HospitalOccupancy AS
WITH BedCounts AS (
    SELECT f.FacilityID,
           f.RegistrationNumber,
           f.FacilityName,
           COUNT(b.BedID) AS InServiceBeds,
           COUNT(a.AdmissionID) AS OccupiedBeds
    FROM dbo.Facility AS f
    JOIN dbo.FacilityType AS ft
        ON ft.FacilityTypeID = f.FacilityTypeID
    LEFT JOIN dbo.Ward AS w
        ON w.FacilityID = f.FacilityID
    LEFT JOIN dbo.Bed AS b
        ON b.WardID = w.WardID
       AND b.BedStatus = N'In Service'
    LEFT JOIN dbo.Admission AS a
        ON a.BedID = b.BedID
       AND a.DischargeDate IS NULL
    WHERE ft.TypeName = N'Hospital'
    GROUP BY f.FacilityID, f.RegistrationNumber, f.FacilityName
)
SELECT FacilityID, RegistrationNumber, FacilityName,
       InServiceBeds, OccupiedBeds,
       InServiceBeds - OccupiedBeds AS AvailableBeds,
       CAST(100.0 * OccupiedBeds / NULLIF(InServiceBeds, 0)
            AS DECIMAL(5,2)) AS OccupancyPercent
FROM BedCounts;
GO

SELECT FacilityName, InServiceBeds, OccupiedBeds,
       AvailableBeds, OccupancyPercent
FROM dbo.vw_HospitalOccupancy
WHERE RegistrationNumber IN (N'DEMO-F001', N'DEMO-F003')
ORDER BY RegistrationNumber;



USE [NationalHealthcare];
GO

SELECT f.FacilityName,
       DATEFROMPARTS(YEAR(e.StartedAt), MONTH(e.StartedAt), 1) AS ReportMonth,
       COUNT(*) AS TotalEncounters,
       COUNT(DISTINCT e.PatientID) AS DistinctPatients,
       SUM(CASE WHEN st.ServiceName = N'OPD' THEN 1 ELSE 0 END) AS OPDEncounters,
       SUM(CASE WHEN st.ServiceName = N'IPD' THEN 1 ELSE 0 END) AS IPDEncounters,
       SUM(CASE WHEN st.ServiceName = N'Emergency' THEN 1 ELSE 0 END) AS EmergencyEncounters
FROM dbo.Encounter AS e
JOIN dbo.Department AS d ON d.DepartmentID = e.DepartmentID
JOIN dbo.Facility AS f ON f.FacilityID = d.FacilityID
JOIN dbo.ServiceType AS st ON st.ServiceTypeID = e.ServiceTypeID
WHERE f.RegistrationNumber = N'DEMO-F001'
  AND e.StartedAt >= '20261101'
  AND e.StartedAt <  '20261201'
  AND e.[Status] = N'Completed'
GROUP BY f.FacilityName,
         DATEFROMPARTS(YEAR(e.StartedAt), MONTH(e.StartedAt), 1);





         USE [NationalHealthcare];
GO

DECLARE @DepartmentID INT, @ServiceTypeID INT;

SELECT @DepartmentID = d.DepartmentID,
       @ServiceTypeID = ds.ServiceTypeID
FROM dbo.DepartmentService AS ds
JOIN dbo.Department AS d ON d.DepartmentID = ds.DepartmentID
JOIN dbo.Facility AS f ON f.FacilityID = d.FacilityID
JOIN dbo.ServiceType AS st ON st.ServiceTypeID = ds.ServiceTypeID
WHERE f.RegistrationNumber = N'DEMO-F001'
  AND d.DepartmentName = N'General Medicine'
  AND st.ServiceName = N'OPD';

IF @DepartmentID IS NULL
    THROW 50009, 'The existing demo department-service pair was not found.', 1;

BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO dbo.DepartmentService (DepartmentID, ServiceTypeID)
    VALUES (@DepartmentID, @ServiceTypeID);

    ROLLBACK TRANSACTION;
    SELECT N'FAIL: duplicate pair was accepted' AS TestResult;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;

    IF ERROR_NUMBER() NOT IN (2601, 2627)
        THROW;

    SELECT N'PASS: duplicate pair was rejected' AS TestResult,
           ERROR_NUMBER() AS ErrorNumber;
END CATCH;

SELECT COUNT(*) AS MatchingRowsAfterTest
FROM dbo.DepartmentService
WHERE DepartmentID = @DepartmentID
  AND ServiceTypeID = @ServiceTypeID;




USE [NationalHealthcare];
GO

SET XACT_ABORT ON;

DECLARE @BedID INT, @PatientID INT, @DepartmentID INT, @ServiceTypeID INT;
DECLARE @TestTime DATETIME2(0) = '2026-11-28T17:00:00';

SELECT @BedID = a.BedID,
       @PatientID = e.PatientID,
       @DepartmentID = e.DepartmentID,
       @ServiceTypeID = e.ServiceTypeID
FROM dbo.Admission AS a
JOIN dbo.Encounter AS e ON e.EncounterID = a.EncounterID
JOIN dbo.Patient AS p ON p.PatientID = e.PatientID
JOIN dbo.Bed AS b ON b.BedID = a.BedID
WHERE a.AdmissionID = 1
  AND e.EncounterID = 2
  AND p.FullName = N'Sara Demo'
  AND b.BedNumber = N'DEMO-B01'
  AND a.DischargeDate IS NOT NULL;

IF @BedID IS NULL
    THROW 50010, 'The discharged demo admission was not found.', 1;

BEGIN TRY
    BEGIN TRANSACTION;

    IF EXISTS (
        SELECT 1 FROM dbo.Admission
        WHERE BedID = @BedID AND DischargeDate IS NULL
    )
        THROW 50011, 'The demo bed is currently occupied. Test skipped.', 1;

    UPDATE dbo.Admission
    SET DischargeDate = NULL, [Status] = N'Admitted'
    WHERE AdmissionID = 1;

    INSERT INTO dbo.Encounter
        (DepartmentID, ServiceTypeID, PatientID, StartedAt, [Status])
    VALUES
        (@DepartmentID, @ServiceTypeID, @PatientID, @TestTime, N'In Progress');

    DECLARE @TestEncounterID INT = CONVERT(INT, SCOPE_IDENTITY());

    INSERT INTO dbo.Admission
        (EncounterID, BedID, AdmissionDate, AdmissionReason, [Status])
    VALUES
        (@TestEncounterID, @BedID, @TestTime, N'Duplicate bed test', N'Admitted');

    ROLLBACK TRANSACTION;
    SELECT N'FAIL: a second active admission was accepted' AS TestResult;
END TRY
BEGIN CATCH
    DECLARE @ErrorNumber INT = ERROR_NUMBER();
    DECLARE @ErrorMessage NVARCHAR(4000) = ERROR_MESSAGE();

    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;

    IF @ErrorNumber NOT IN (2601, 2627)
       OR @ErrorMessage NOT LIKE N'%UX_Admission_ActiveBed%'
        THROW;

    SELECT N'PASS: a second active admission was rejected' AS TestResult,
           @ErrorNumber AS ErrorNumber;
END CATCH;

SELECT a.AdmissionID, a.DischargeDate,
       (SELECT COUNT(*) FROM dbo.Admission
        WHERE BedID = @BedID AND DischargeDate IS NULL) AS ActiveAdmissionsAfterTest
FROM dbo.Admission AS a
WHERE a.AdmissionID = 1;



USE [NationalHealthcare];
GO

SET XACT_ABORT ON;

DECLARE @PatientID INT = (
    SELECT PatientID FROM dbo.Patient
    WHERE FullName = N'Sara Demo' AND DateOfBirth = '19980412'
);
DECLARE @FacilityID INT = (
    SELECT FacilityID FROM dbo.Facility
    WHERE RegistrationNumber = N'DEMO-F001'
);
DECLARE @IssuedAt DATETIME2(0) = '2026-11-28T16:10:00';
DECLARE @PaidAt DATETIME2(0) = '2026-11-28T16:15:00';
DECLARE @ServiceID INT, @InvoiceID INT;

IF @PatientID IS NULL OR @FacilityID IS NULL
    THROW 50012, 'The demo patient or facility was not found.', 1;

BEGIN TRANSACTION;

SELECT @ServiceID = ServiceID
FROM dbo.BillableService
WHERE ServiceName = N'Demo consultation charge';

IF @ServiceID IS NULL
BEGIN
    INSERT INTO dbo.BillableService (ServiceName, StandardPrice)
    VALUES (N'Demo consultation charge', 1500.00);

    SET @ServiceID = CONVERT(INT, SCOPE_IDENTITY());
END;

SELECT @InvoiceID = InvoiceID
FROM dbo.Invoice
WHERE PatientID = @PatientID
  AND FacilityID = @FacilityID
  AND IssuedAt = @IssuedAt;

IF @InvoiceID IS NULL
BEGIN
    INSERT INTO dbo.Invoice (PatientID, FacilityID, IssuedAt, [Status])
    VALUES (@PatientID, @FacilityID, @IssuedAt, N'Partially Paid');

    SET @InvoiceID = CONVERT(INT, SCOPE_IDENTITY());

    INSERT INTO dbo.InvoiceItem
        (InvoiceID, ServiceID, [Description], Quantity, UnitPrice)
    VALUES (@InvoiceID, @ServiceID, N'Fictional OPD consultation', 1, 1500.00);

    INSERT INTO dbo.Payment (InvoiceID, PaidAt, Amount, PaymentMethod)
    VALUES (@InvoiceID, @PaidAt, 1000.00, N'Cash');
END;

COMMIT TRANSACTION;

SELECT i.InvoiceID, p.FullName AS Patient, i.[Status] AS InvoiceStatus,
       charges.InvoiceTotal,
       COALESCE(payments.AmountPaid, 0) AS AmountPaid,
       charges.InvoiceTotal - COALESCE(payments.AmountPaid, 0) AS OutstandingBalance
FROM dbo.Invoice AS i
JOIN dbo.Patient AS p ON p.PatientID = i.PatientID
OUTER APPLY (
    SELECT SUM(ii.Quantity * ii.UnitPrice) AS InvoiceTotal
    FROM dbo.InvoiceItem AS ii
    WHERE ii.InvoiceID = i.InvoiceID
) AS charges
OUTER APPLY (
    SELECT SUM(pm.Amount) AS AmountPaid
    FROM dbo.Payment AS pm
    WHERE pm.InvoiceID = i.InvoiceID
) AS payments
WHERE i.InvoiceID = @InvoiceID;

USE [NationalHealthcare];
GO

SET XACT_ABORT ON;

DECLARE @FacilityID INT = (
    SELECT FacilityID
    FROM dbo.Facility
    WHERE RegistrationNumber = N'DEMO-F001'
);
DECLARE @ItemID INT, @StockID INT;

IF @FacilityID IS NULL
    THROW 50013, 'The Lahore demo hospital was not found.', 1;

BEGIN TRANSACTION;

SELECT @ItemID = ItemID
FROM dbo.InventoryItem
WHERE ItemName = N'Demo Gauze Pack';

IF @ItemID IS NULL
BEGIN
    INSERT INTO dbo.InventoryItem (ItemName, Category, UnitOfMeasure)
    VALUES (N'Demo Gauze Pack', N'Supply', N'Pack');

    SET @ItemID = CONVERT(INT, SCOPE_IDENTITY());
END;

SELECT @StockID = StockID
FROM dbo.FacilityStock
WHERE FacilityID = @FacilityID AND ItemID = @ItemID;

IF @StockID IS NULL
BEGIN
    INSERT INTO dbo.FacilityStock (FacilityID, ItemID, ReorderLevel)
    VALUES (@FacilityID, @ItemID, 10);

    SET @StockID = CONVERT(INT, SCOPE_IDENTITY());
END;

IF NOT EXISTS (
    SELECT 1 FROM dbo.StockMovement
    WHERE StockID = @StockID AND [Reference] = N'DEMO-RECEIPT-001'
)
    INSERT INTO dbo.StockMovement
        (StockID, MovementType, Quantity, RecordedAt, [Reference])
    VALUES
        (@StockID, N'Receipt', 30, '2026-11-28T09:00:00', N'DEMO-RECEIPT-001');

IF NOT EXISTS (
    SELECT 1 FROM dbo.StockMovement
    WHERE StockID = @StockID AND [Reference] = N'DEMO-ISSUE-001'
)
    INSERT INTO dbo.StockMovement
        (StockID, MovementType, Quantity, RecordedAt, [Reference])
    VALUES
        (@StockID, N'Issue', 22, '2026-11-28T11:00:00', N'DEMO-ISSUE-001');

COMMIT TRANSACTION;

WITH StockBalance AS (
    SELECT fs.StockID, fs.FacilityID, fs.ItemID, fs.ReorderLevel,
           SUM(CASE WHEN sm.MovementType = N'Issue' THEN -sm.Quantity
                    ELSE sm.Quantity END) AS OnHand
    FROM dbo.FacilityStock AS fs
    JOIN dbo.StockMovement AS sm ON sm.StockID = fs.StockID
    WHERE fs.StockID = @StockID
    GROUP BY fs.StockID, fs.FacilityID, fs.ItemID, fs.ReorderLevel
)
SELECT f.FacilityName, i.ItemName, i.UnitOfMeasure,
       sb.OnHand, sb.ReorderLevel,
       CASE WHEN sb.OnHand <= sb.ReorderLevel THEN N'Reorder'
            ELSE N'Sufficient stock' END AS StockStatus
FROM StockBalance AS sb
JOIN dbo.Facility AS f ON f.FacilityID = sb.FacilityID
JOIN dbo.InventoryItem AS i ON i.ItemID = sb.ItemID;



USE [NationalHealthcare];
GO

SET XACT_ABORT ON;

DECLARE @PatientID INT = (
    SELECT PatientID
    FROM dbo.Patient
    WHERE FullName = N'Sara Demo' AND DateOfBirth = '19980412'
);
DECLARE @DepartmentID INT, @ServiceTypeID INT;
DECLARE @StartedAt DATETIME2(0) = '2026-11-28T18:00:00';

SELECT @DepartmentID = d.DepartmentID,
       @ServiceTypeID = st.ServiceTypeID
FROM dbo.Facility AS f
JOIN dbo.Department AS d ON d.FacilityID = f.FacilityID
JOIN dbo.DepartmentService AS ds ON ds.DepartmentID = d.DepartmentID
JOIN dbo.ServiceType AS st ON st.ServiceTypeID = ds.ServiceTypeID
WHERE f.RegistrationNumber = N'DEMO-F001'
  AND d.DepartmentName = N'Emergency Department'
  AND st.ServiceName = N'Emergency';

IF @PatientID IS NULL OR @DepartmentID IS NULL OR @ServiceTypeID IS NULL
    THROW 50014, 'The demo patient or emergency service was not found.', 1;

IF NOT EXISTS (
    SELECT 1
    FROM dbo.Encounter
    WHERE PatientID = @PatientID
      AND DepartmentID = @DepartmentID
      AND ServiceTypeID = @ServiceTypeID
      AND StartedAt = @StartedAt
      AND AppointmentID IS NULL
)
    INSERT INTO dbo.Encounter
        (DepartmentID, ServiceTypeID, PatientID, AppointmentID,
         StartedAt, EndedAt, [Status])
    VALUES
        (@DepartmentID, @ServiceTypeID, @PatientID, NULL,
         @StartedAt, DATEADD(MINUTE, 30, @StartedAt), N'Completed');

SELECT e.EncounterID, p.FullName AS Patient, d.DepartmentName,
       st.ServiceName, e.AppointmentID, e.StartedAt, e.[Status]
FROM dbo.Encounter AS e
JOIN dbo.Patient AS p ON p.PatientID = e.PatientID
JOIN dbo.Department AS d ON d.DepartmentID = e.DepartmentID
JOIN dbo.ServiceType AS st ON st.ServiceTypeID = e.ServiceTypeID
WHERE e.PatientID = @PatientID
  AND e.DepartmentID = @DepartmentID
  AND e.ServiceTypeID = @ServiceTypeID
  AND e.StartedAt = @StartedAt
  AND e.AppointmentID IS NULL;


USE [NationalHealthcare];
GO

SET XACT_ABORT ON;

DECLARE @EncounterID INT = 2;
DECLARE @PerformedAt DATETIME2(0) = '2026-11-28T14:00:00';
DECLARE @StaffID INT, @ProcedureTypeID INT;

SELECT @StaffID = s.StaffID
FROM dbo.Staff AS s
JOIN dbo.MedicalStaff AS m ON m.StaffID = s.StaffID
WHERE s.Email = N'doctor1@example.test';

IF @StaffID IS NULL OR NOT EXISTS (
    SELECT 1
    FROM dbo.Admission AS a
    JOIN dbo.Encounter AS e ON e.EncounterID = a.EncounterID
    JOIN dbo.Patient AS p ON p.PatientID = e.PatientID
    JOIN dbo.ServiceType AS st ON st.ServiceTypeID = e.ServiceTypeID
    WHERE e.EncounterID = @EncounterID
      AND p.FullName = N'Sara Demo'
      AND p.DateOfBirth = '19980412'
      AND st.ServiceName = N'IPD'
      AND @PerformedAt BETWEEN a.AdmissionDate AND a.DischargeDate
)
    THROW 50015, 'The demo IPD admission or clinician was not found.', 1;

BEGIN TRANSACTION;

SELECT @ProcedureTypeID = ProcedureTypeID
FROM dbo.ProcedureType
WHERE ProcedureName = N'Demo inpatient procedure';

IF @ProcedureTypeID IS NULL
BEGIN
    INSERT INTO dbo.ProcedureType (ProcedureName, [Description])
    VALUES (N'Demo inpatient procedure', N'Fictional procedure catalog entry');

    SET @ProcedureTypeID = CONVERT(INT, SCOPE_IDENTITY());
END;

IF NOT EXISTS (
    SELECT 1
    FROM dbo.PatientProcedure
    WHERE EncounterID = @EncounterID
      AND ProcedureTypeID = @ProcedureTypeID
      AND PerformedAt = @PerformedAt
)
    INSERT INTO dbo.PatientProcedure
        (EncounterID, ProcedureTypeID, ResponsibleStaffID,
         ScheduledAt, PerformedAt, [Status], OutcomeNotes)
    VALUES
        (@EncounterID, @ProcedureTypeID, @StaffID,
         @PerformedAt, @PerformedAt, N'Completed', N'Synthetic demo record');

COMMIT TRANSACTION;

SELECT a.AdmissionID, pp.EncounterID, pt.ProcedureName,
       s.FullName AS ResponsibleClinician, pp.PerformedAt, pp.[Status]
FROM dbo.PatientProcedure AS pp
JOIN dbo.ProcedureType AS pt ON pt.ProcedureTypeID = pp.ProcedureTypeID
JOIN dbo.Staff AS s ON s.StaffID = pp.ResponsibleStaffID
JOIN dbo.Admission AS a ON a.EncounterID = pp.EncounterID
WHERE pp.EncounterID = @EncounterID
  AND pp.ProcedureTypeID = @ProcedureTypeID
  AND pp.PerformedAt = @PerformedAt;



  USE [NationalHealthcare];
GO

SELECT e.EncounterID,
       p.FullName AS Patient,
       f.FacilityName,
       st.ServiceName,
       e.StartedAt,
       e.AppointmentID,
       c.ConsultationID,
       a.AdmissionID,
       a.DischargeDate,
       e.[Status] AS EncounterStatus
FROM dbo.Encounter AS e
JOIN dbo.Patient AS p ON p.PatientID = e.PatientID
JOIN dbo.Department AS d ON d.DepartmentID = e.DepartmentID
JOIN dbo.Facility AS f ON f.FacilityID = d.FacilityID
JOIN dbo.ServiceType AS st ON st.ServiceTypeID = e.ServiceTypeID
LEFT JOIN dbo.Consultation AS c ON c.EncounterID = e.EncounterID
LEFT JOIN dbo.Admission AS a ON a.EncounterID = e.EncounterID
WHERE p.FullName = N'Sara Demo'
  AND p.DateOfBirth = '19980412'
  AND f.RegistrationNumber = N'DEMO-F001'
  AND e.[Status] = N'Completed'
ORDER BY e.StartedAt;

USE NationalHealthcare;
GO

SELECT * FROM dbo.Patient;