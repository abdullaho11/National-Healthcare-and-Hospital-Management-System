from decimal import Decimal
import os
import re
from datetime import date, datetime
from dotenv import load_dotenv
load_dotenv()
from flask import Flask, render_template, request, redirect, url_for, flash, abort
import pyodbc

app = Flask(__name__)
app.secret_key = os.getenv('FLASK_SECRET_KEY', 'change-this-demo-key')

def get_connection():
    driver=os.getenv('DB_DRIVER','ODBC Driver 18 for SQL Server')
    server=os.getenv('DB_SERVER',r'.\\SQLEXPRESS')
    database=os.getenv('DB_NAME','NationalHealthcare')
    trusted=os.getenv('DB_TRUSTED_CONNECTION','yes').lower()=='yes'
    if trusted:
        cs=f'DRIVER={{{driver}}};SERVER={server};DATABASE={database};Trusted_Connection=yes;TrustServerCertificate=yes;'
    else:
        cs=f'DRIVER={{{driver}}};SERVER={server};DATABASE={database};UID={os.getenv("DB_USER","")};PWD={os.getenv("DB_PASSWORD","")};TrustServerCertificate=yes;'
    return pyodbc.connect(cs)

def rows(sql, params=()):
    with get_connection() as c:
        cur=c.cursor(); cur.execute(sql,params)
        names=[x[0] for x in cur.description]
        return [dict(zip(names,r)) for r in cur.fetchall()]
def one(sql,params=()):
    r=rows(sql,params); return r[0] if r else None

def insert(sql,params):
    with get_connection() as c:
        cur=c.cursor(); cur.execute(sql,params); c.commit()

# Every module below maps to tables/columns in the supplied SQL Server schema.
MODULES={
 'departments':dict(title='Departments',table='Department',cols=['DepartmentID','DepartmentName','Location'],select='SELECT DepartmentID,DepartmentName,Location FROM dbo.Department WHERE FacilityID=? ORDER BY DepartmentName',facility=True,fields=[('DepartmentName','Department name','text',1),('Location','Location within hospital','text',0)]),
 'staff':dict(title='Staff',table='Staff',cols=['StaffID','FullName','Role','StaffType','ContactNumber','Email','HireDate','DepartmentName'],select='SELECT s.StaffID,s.FullName,s.Role,s.StaffType,s.ContactNumber,s.Email,s.HireDate,d.DepartmentName FROM dbo.Staff s JOIN dbo.Department d ON d.DepartmentID=s.DepartmentID WHERE d.FacilityID=? ORDER BY s.FullName',facility=True,fields=[('DepartmentID','Department','select',1,'SELECT DepartmentID AS id, DepartmentName AS name FROM dbo.Department WHERE FacilityID=? ORDER BY DepartmentName'),('FullName','Full name','text',1),('Role','Role / designation','text',1),('StaffType','Staff type','select',1,['Medical','NonMedical']),('ContactNumber','Contact number','text',0),('Email','Email','email',0),('HireDate','Hire date','date',1)]),
 'patients':dict(title='Patients',table='Patient',cols=['PatientID','FullName','DateOfBirth','Gender','ContactNumber','RegistrationDate'],select='SELECT TOP 250 PatientID,FullName,DateOfBirth,Gender,ContactNumber,RegistrationDate FROM dbo.Patient ORDER BY PatientID DESC',facility=False,fields=[('FullName','Full name','text',1),('DateOfBirth','Date of birth','date',1),('Gender','Gender','select',1,['Male','Female','Other']),('ContactNumber','Contact number','text',0),('Address','Address','text',0),('EmergencyContact','Emergency contact','text',0),('RegistrationDate','Registration date','date',1,'TODAY')]),
 'appointments':dict(title='Appointments',table='Appointment',cols=['AppointmentID','PatientName','DoctorName','AppointmentDateTime','Reason','Status'],select='SELECT TOP 250 a.AppointmentID,p.FullName AS PatientName,s.FullName AS DoctorName,a.AppointmentDateTime,a.Reason,a.Status FROM dbo.Appointment a JOIN dbo.Patient p ON p.PatientID=a.PatientID JOIN dbo.MedicalStaff m ON m.StaffID=a.DoctorID JOIN dbo.Staff s ON s.StaffID=m.StaffID WHERE a.FacilityID=? ORDER BY a.AppointmentDateTime DESC',facility=True,fields=[('PatientID','Patient','select',1,'SELECT PatientID AS id,FullName AS name FROM dbo.Patient ORDER BY FullName'),('DoctorID','Doctor','select',1,'SELECT m.StaffID AS id,s.FullName AS name FROM dbo.MedicalStaff m JOIN dbo.Staff s ON s.StaffID=m.StaffID JOIN dbo.Department d ON d.DepartmentID=s.DepartmentID WHERE d.FacilityID=? ORDER BY s.FullName'),('AppointmentDateTime','Appointment date and time','datetime-local',1),('Reason','Reason','text',0),('Status','Status','select',1,['Scheduled','Completed','Cancelled','No Show'])]),
 'encounters':dict(title='OPD / IPD / Emergency Encounters',table='Encounter',cols=['EncounterID','PatientName','DepartmentName','ServiceName','StartedAt','EndedAt','Status'],select='SELECT TOP 250 e.EncounterID,p.FullName AS PatientName,d.DepartmentName,st.ServiceName,e.StartedAt,e.EndedAt,e.Status FROM dbo.Encounter e JOIN dbo.Patient p ON p.PatientID=e.PatientID JOIN dbo.Department d ON d.DepartmentID=e.DepartmentID JOIN dbo.ServiceType st ON st.ServiceTypeID=e.ServiceTypeID WHERE d.FacilityID=? ORDER BY e.StartedAt DESC',facility=True,fields=[('DepartmentID','Department','select',1,'SELECT DepartmentID AS id,DepartmentName AS name FROM dbo.Department WHERE FacilityID=? ORDER BY DepartmentName'),('ServiceTypeID','Visit type','select',1,'SELECT ServiceTypeID AS id,ServiceName AS name FROM dbo.ServiceType ORDER BY ServiceName'),('PatientID','Patient','select',1,'SELECT PatientID AS id,FullName AS name FROM dbo.Patient ORDER BY FullName'),('AppointmentID','Appointment ID (optional)','number',0),('StartedAt','Started at','datetime-local',1),('EndedAt','Ended at (optional)','datetime-local',0),('Status','Status','select',1,['Open','In Progress','Admitted','Completed'])]),
 'consultations':dict(title='Consultations',table='Consultation',cols=['ConsultationID','EncounterID','ConsultationDate','Notes'],select='SELECT TOP 250 c.ConsultationID,c.EncounterID,c.ConsultationDate,c.Notes FROM dbo.Consultation c JOIN dbo.Encounter e ON e.EncounterID=c.EncounterID JOIN dbo.Department d ON d.DepartmentID=e.DepartmentID WHERE d.FacilityID=? ORDER BY c.ConsultationDate DESC',facility=True,fields=[('EncounterID','Encounter','select',1,'SELECT e.EncounterID AS id,CONCAT(p.FullName,\' - \',st.ServiceName,\' - #\',e.EncounterID) AS name FROM dbo.Encounter e JOIN dbo.Patient p ON p.PatientID=e.PatientID JOIN dbo.ServiceType st ON st.ServiceTypeID=e.ServiceTypeID JOIN dbo.Department d ON d.DepartmentID=e.DepartmentID WHERE d.FacilityID=? ORDER BY e.EncounterID DESC'),('ConsultationDate','Consultation date','datetime-local',1),('Notes','Clinical notes','textarea',0)]),
 'diagnoses':dict(title='Diagnosis Catalogue',table='Diagnosis',cols=['DiagnosisID','DiagnosisName','Description'],select='SELECT DiagnosisID,DiagnosisName,Description FROM dbo.Diagnosis ORDER BY DiagnosisName',facility=False,fields=[('DiagnosisName','Diagnosis name','text',1),('Description','Description','textarea',0)]),
 'consultation_diagnoses':dict(title='Consultation Diagnoses',table='ConsultationDiagnosis',cols=['ConsultationID','DiagnosisID','DiagnosisNotes'],select='SELECT TOP 250 cd.ConsultationID,cd.DiagnosisID,d.DiagnosisName,cd.DiagnosisNotes FROM dbo.ConsultationDiagnosis cd JOIN dbo.Diagnosis d ON d.DiagnosisID=cd.DiagnosisID JOIN dbo.Consultation c ON c.ConsultationID=cd.ConsultationID JOIN dbo.Encounter e ON e.EncounterID=c.EncounterID JOIN dbo.Department dep ON dep.DepartmentID=e.DepartmentID WHERE dep.FacilityID=? ORDER BY cd.ConsultationID DESC',facility=True,fields=[('ConsultationID','Consultation','select',1,'SELECT c.ConsultationID AS id,CONCAT(\'Consultation #\',c.ConsultationID) AS name FROM dbo.Consultation c JOIN dbo.Encounter e ON e.EncounterID=c.EncounterID JOIN dbo.Department d ON d.DepartmentID=e.DepartmentID WHERE d.FacilityID=? ORDER BY c.ConsultationID DESC'),('DiagnosisID','Diagnosis','select',1,'SELECT DiagnosisID AS id,DiagnosisName AS name FROM dbo.Diagnosis ORDER BY DiagnosisName'),('DiagnosisNotes','Notes','textarea',0)]),
 'wards':dict(title='Wards',table='Ward',cols=['WardID','WardName','WardType'],select='SELECT WardID,WardName,WardType FROM dbo.Ward WHERE FacilityID=? ORDER BY WardName',facility=True,fields=[('WardName','Ward name','text',1),('WardType','Ward type','text',1)]),
 'beds':dict(title='Beds',table='Bed',cols=['BedID','WardName','BedNumber','BedStatus'],select='SELECT b.BedID,w.WardName,b.BedNumber,b.BedStatus FROM dbo.Bed b JOIN dbo.Ward w ON w.WardID=b.WardID WHERE w.FacilityID=? ORDER BY w.WardName,b.BedNumber',facility=True,fields=[('WardID','Ward','select',1,'SELECT WardID AS id,WardName AS name FROM dbo.Ward WHERE FacilityID=? ORDER BY WardName'),('BedNumber','Bed number','text',1),('BedStatus','Bed status','select',1,['Available','Occupied','Maintenance'])]),
 'admissions':dict(title='IPD Admissions & Discharges',table='Admission',cols=['AdmissionID','EncounterID','BedID','AdmissionDate','DischargeDate','AdmissionReason','Status'],select='SELECT TOP 250 a.AdmissionID,a.EncounterID,a.BedID,a.AdmissionDate,a.DischargeDate,a.AdmissionReason,a.Status FROM dbo.Admission a JOIN dbo.Encounter e ON e.EncounterID=a.EncounterID JOIN dbo.Department d ON d.DepartmentID=e.DepartmentID WHERE d.FacilityID=? ORDER BY a.AdmissionDate DESC',facility=True,fields=[('EncounterID','IPD encounter','select',1,'SELECT e.EncounterID AS id,CONCAT(p.FullName,\' - #\',e.EncounterID) AS name FROM dbo.Encounter e JOIN dbo.Patient p ON p.PatientID=e.PatientID JOIN dbo.ServiceType st ON st.ServiceTypeID=e.ServiceTypeID JOIN dbo.Department d ON d.DepartmentID=e.DepartmentID WHERE d.FacilityID=? AND st.ServiceName=\'IPD\' ORDER BY e.EncounterID DESC'),('BedID','Bed','select',1,'SELECT b.BedID AS id,CONCAT(w.WardName,\' / \',b.BedNumber,\' (\',b.BedStatus,\')\') AS name FROM dbo.Bed b JOIN dbo.Ward w ON w.WardID=b.WardID WHERE w.FacilityID=? ORDER BY w.WardName,b.BedNumber'),('AdmissionDate','Admission date','datetime-local',1),('DischargeDate','Discharge date (optional)','datetime-local',0),('AdmissionReason','Admission reason','text',0),('Status','Status','select',1,['Admitted','Discharged'])]),
 'department_services':dict(title='Department Service Availability',table='DepartmentService',cols=['DepartmentID','DepartmentName','ServiceTypeID','ServiceName'],select='SELECT ds.DepartmentID,d.DepartmentName,ds.ServiceTypeID,st.ServiceName FROM dbo.DepartmentService ds JOIN dbo.Department d ON d.DepartmentID=ds.DepartmentID JOIN dbo.ServiceType st ON st.ServiceTypeID=ds.ServiceTypeID WHERE d.FacilityID=? ORDER BY d.DepartmentName,st.ServiceName',facility=True,fields=[('DepartmentID','Department','select',1,'SELECT DepartmentID AS id,DepartmentName AS name FROM dbo.Department WHERE FacilityID=? ORDER BY DepartmentName'),('ServiceTypeID','Service type','select',1,'SELECT ServiceTypeID AS id,ServiceName AS name FROM dbo.ServiceType ORDER BY ServiceName')]),
 'service_types':dict(title='Service Types',table='ServiceType',cols=['ServiceTypeID','ServiceName'],select='SELECT ServiceTypeID,ServiceName FROM dbo.ServiceType ORDER BY ServiceName',facility=False,fields=[('ServiceName','Service name','text',1)]),
 'procedures':dict(title='Operations & Patient Procedures',table='PatientProcedure',cols=['PatientProcedureID','EncounterID','ProcedureType','ResponsibleStaff','ScheduledAt','PerformedAt','Status','OutcomeNotes'],select='SELECT TOP 250 pp.PatientProcedureID,pp.EncounterID,pt.ProcedureName AS ProcedureType, s.FullName AS ResponsibleStaff,pp.ScheduledAt,pp.PerformedAt,pp.Status,pp.OutcomeNotes FROM dbo.PatientProcedure pp JOIN dbo.ProcedureType pt ON pt.ProcedureTypeID=pp.ProcedureTypeID JOIN dbo.MedicalStaff ms ON ms.StaffID=pp.ResponsibleStaffID JOIN dbo.Staff s ON s.StaffID=ms.StaffID JOIN dbo.Encounter e ON e.EncounterID=pp.EncounterID JOIN dbo.Department d ON d.DepartmentID=e.DepartmentID WHERE d.FacilityID=? ORDER BY pp.PatientProcedureID DESC',facility=True,fields=[('EncounterID','Patient encounter','select',1,'SELECT e.EncounterID AS id,CONCAT(p.FullName,\' - #\',e.EncounterID) AS name FROM dbo.Encounter e JOIN dbo.Patient p ON p.PatientID=e.PatientID JOIN dbo.Department d ON d.DepartmentID=e.DepartmentID WHERE d.FacilityID=? ORDER BY e.EncounterID DESC'),('ProcedureTypeID','Procedure','select',1,'SELECT ProcedureTypeID AS id,ProcedureName AS name FROM dbo.ProcedureType ORDER BY ProcedureName'),('ResponsibleStaffID','Responsible medical staff','select',1,'SELECT m.StaffID AS id,s.FullName AS name FROM dbo.MedicalStaff m JOIN dbo.Staff s ON s.StaffID=m.StaffID JOIN dbo.Department d ON d.DepartmentID=s.DepartmentID WHERE d.FacilityID=? ORDER BY s.FullName'),('ScheduledAt','Scheduled at','datetime-local',0),('PerformedAt','Performed at','datetime-local',0),('Status','Status','select',1,['Scheduled','In Progress','Completed','Cancelled']),('OutcomeNotes','Outcome / operation notes','textarea',0)]),
 'invoices':dict(title='Invoices & Billing',table='Invoice',cols=['InvoiceID','PatientName','IssuedAt','Status','InvoiceTotal','PaidTotal','BalanceDue'],select='SELECT TOP 250 InvoiceID,PatientName,IssuedAt,InvoiceStatus AS Status,InvoiceTotal,AmountPaid AS PaidTotal,BalanceDue FROM dbo.vw_InvoiceSummary WHERE FacilityID=? ORDER BY IssuedAt DESC',facility=True,fields=[('PatientID','Patient','select',1,'SELECT PatientID AS id,FullName AS name FROM dbo.Patient ORDER BY FullName'),('IssuedAt','Issued at','datetime-local',1)]),
 'billable_services':dict(title='Billable Services',table='BillableService',cols=['ServiceID','ServiceName','StandardPrice'],select='SELECT ServiceID,ServiceName,StandardPrice FROM dbo.BillableService ORDER BY ServiceName',facility=False,fields=[('ServiceName','Service name','text',1),('StandardPrice','Standard price','number',1)]),
 'invoice_items':dict(title='Invoice Items',table='InvoiceItem',cols=['InvoiceItemID','InvoiceID','ServiceID','Description','Quantity','UnitPrice'],select='SELECT TOP 250 ii.InvoiceItemID,ii.InvoiceID,ii.ServiceID,ii.Description,ii.Quantity,ii.UnitPrice FROM dbo.InvoiceItem ii JOIN dbo.Invoice i ON i.InvoiceID=ii.InvoiceID WHERE i.FacilityID=? ORDER BY ii.InvoiceItemID DESC',facility=True,fields=[('InvoiceID','Invoice','select',1,'SELECT i.InvoiceID AS id,CONCAT(\'Invoice #\',i.InvoiceID,\' - \',p.FullName) AS name FROM dbo.Invoice i JOIN dbo.Patient p ON p.PatientID=i.PatientID WHERE i.FacilityID=? ORDER BY i.InvoiceID DESC'),('ServiceID','Billable service','select',1,'SELECT ServiceID AS id,ServiceName AS name FROM dbo.BillableService ORDER BY ServiceName'),('Description','Description','text',0),('Quantity','Quantity','number',1),('UnitPrice','Unit price','number',1)]),
 'payments':dict(title='Payments',table='Payment',cols=['PaymentID','InvoiceID','PaidAt','Amount','PaymentMethod'],select='SELECT TOP 250 p.PaymentID,p.InvoiceID,p.PaidAt,p.Amount,p.PaymentMethod FROM dbo.Payment p JOIN dbo.Invoice i ON i.InvoiceID=p.InvoiceID WHERE i.FacilityID=? ORDER BY p.PaidAt DESC',facility=True,fields=[('InvoiceID','Invoice','select',1,'SELECT i.InvoiceID AS id,CONCAT(\'Invoice #\',i.InvoiceID,\' - \',p.FullName) AS name FROM dbo.Invoice i JOIN dbo.Patient p ON p.PatientID=i.PatientID WHERE i.FacilityID=? ORDER BY i.InvoiceID DESC'),('PaidAt','Paid at','datetime-local',1),('Amount','Amount','number',1),('PaymentMethod','Payment method','select',1,['Cash','Card','Bank Transfer'])]),
 'medications':dict(title='Medication Catalogue',table='Medication',cols=['MedicationID','MedicationName','Strength','Form'],select='SELECT MedicationID,MedicationName,Strength,Form FROM dbo.Medication ORDER BY MedicationName',facility=False,fields=[('MedicationName','Medication name','text',1),('Strength','Strength','text',1),('Form','Form','text',1)]),
 'inventory':dict(title='Inventory Items',table='InventoryItem',cols=['ItemID','MedicationID','ItemName','Category','UnitOfMeasure'],select='SELECT ItemID,MedicationID,ItemName,Category,UnitOfMeasure FROM dbo.InventoryItem ORDER BY ItemName',facility=False,fields=[('MedicationID','Related medication (optional)','select',0,'SELECT MedicationID AS id,MedicationName AS name FROM dbo.Medication ORDER BY MedicationName'),('ItemName','Item name','text',1),('Category','Category','text',1),('UnitOfMeasure','Unit of measure','text',1)]),
 'facility_stock':dict(title='Hospital Stock & Reorder Levels',table='FacilityStock',cols=['StockID','ItemName','ReorderLevel'],select='SELECT fs.StockID,ii.ItemName,fs.ReorderLevel FROM dbo.FacilityStock fs JOIN dbo.InventoryItem ii ON ii.ItemID=fs.ItemID WHERE fs.FacilityID=? ORDER BY ii.ItemName',facility=True,fields=[('ItemID','Inventory item','select',1,'SELECT ItemID AS id,ItemName AS name FROM dbo.InventoryItem ORDER BY ItemName'),('ReorderLevel','Reorder level','number',1)]),
 'stock_movements':dict(title='Stock Operations & Movement History',table='StockMovement',cols=['MovementID','ItemName','MovementType','Quantity','RecordedAt','Reference'],select='SELECT TOP 250 sm.MovementID,ii.ItemName,sm.MovementType,sm.Quantity,sm.RecordedAt,sm.Reference FROM dbo.StockMovement sm JOIN dbo.FacilityStock fs ON fs.StockID=sm.StockID JOIN dbo.InventoryItem ii ON ii.ItemID=fs.ItemID WHERE fs.FacilityID=? ORDER BY sm.RecordedAt DESC',facility=True,fields=[('StockID','Hospital stock record','select',1,'SELECT fs.StockID AS id,ii.ItemName AS name FROM dbo.FacilityStock fs JOIN dbo.InventoryItem ii ON ii.ItemID=fs.ItemID WHERE fs.FacilityID=? ORDER BY ii.ItemName'),('MovementType','Movement type','select',1,['Receipt','Issue','Adjustment']),('Quantity','Quantity (+/- for adjustment)','number',1),('RecordedAt','Recorded at','datetime-local',1),('Reference','Reference / notes','text',0)]),
 'lab_tests':dict(title='Laboratory Test Catalogue',table='LabTest',cols=['LabTestID','TestName','Description','StandardCost'],select='SELECT LabTestID,TestName,Description,StandardCost FROM dbo.LabTest ORDER BY TestName',facility=False,fields=[('TestName','Test name','text',1),('Description','Description','textarea',0),('StandardCost','Standard cost','number',1)]),
 'lab_orders':dict(title='Laboratory Orders & Results',table='LabOrder',cols=['LabOrderID','ConsultationID','TestName','OrderedAt','Status','Result','ResultDate'],select='SELECT TOP 250 lo.LabOrderID,lo.ConsultationID,lt.TestName,lo.OrderedAt,lo.Status,lo.Result,lo.ResultDate FROM dbo.LabOrder lo JOIN dbo.LabTest lt ON lt.LabTestID=lo.LabTestID JOIN dbo.Consultation c ON c.ConsultationID=lo.ConsultationID JOIN dbo.Encounter e ON e.EncounterID=c.EncounterID JOIN dbo.Department d ON d.DepartmentID=e.DepartmentID WHERE d.FacilityID=? ORDER BY lo.OrderedAt DESC',facility=True,fields=[('ConsultationID','Consultation','select',1,'SELECT c.ConsultationID AS id,CONCAT(\'Consultation #\',c.ConsultationID) AS name FROM dbo.Consultation c JOIN dbo.Encounter e ON e.EncounterID=c.EncounterID JOIN dbo.Department d ON d.DepartmentID=e.DepartmentID WHERE d.FacilityID=? ORDER BY c.ConsultationID DESC'),('LabTestID','Laboratory test','select',1,'SELECT LabTestID AS id,TestName AS name FROM dbo.LabTest ORDER BY TestName'),('OrderedAt','Ordered at','datetime-local',1),('Status','Status','select',1,['Pending','In Progress','Completed','Cancelled']),('Result','Result','textarea',0),('ResultDate','Result date','datetime-local',0)]),
 'procedure_types':dict(title='Procedure Catalogue',table='ProcedureType',cols=['ProcedureTypeID','ProcedureName','Description'],select='SELECT ProcedureTypeID,ProcedureName,Description FROM dbo.ProcedureType ORDER BY ProcedureName',facility=False,fields=[('ProcedureName','Procedure name','text',1),('Description','Description','textarea',0)]),
 'prescriptions':dict(title='Prescriptions',table='Prescription',cols=['PrescriptionID','ConsultationID','PrescribedDate'],select='SELECT TOP 250 p.PrescriptionID,p.ConsultationID,p.PrescribedDate FROM dbo.Prescription p JOIN dbo.Consultation c ON c.ConsultationID=p.ConsultationID JOIN dbo.Encounter e ON e.EncounterID=c.EncounterID JOIN dbo.Department d ON d.DepartmentID=e.DepartmentID WHERE d.FacilityID=? ORDER BY p.PrescribedDate DESC',facility=True,fields=[('ConsultationID','Consultation','select',1,'SELECT c.ConsultationID AS id,CONCAT(\'Consultation #\',c.ConsultationID) AS name FROM dbo.Consultation c JOIN dbo.Encounter e ON e.EncounterID=c.EncounterID JOIN dbo.Department d ON d.DepartmentID=e.DepartmentID WHERE d.FacilityID=? ORDER BY c.ConsultationID DESC'),('PrescribedDate','Prescribed date','date',1)]),
 'prescription_items':dict(title='Prescription Items',table='PrescriptionItem',cols=['PrescriptionID','MedicationID','Dosage','Frequency','Duration','Instructions'],select='SELECT TOP 250 pi.PrescriptionID,pi.MedicationID,m.MedicationName,pi.Dosage,pi.Frequency,pi.Duration,pi.Instructions FROM dbo.PrescriptionItem pi JOIN dbo.Medication m ON m.MedicationID=pi.MedicationID JOIN dbo.Prescription pr ON pr.PrescriptionID=pi.PrescriptionID JOIN dbo.Consultation c ON c.ConsultationID=pr.ConsultationID JOIN dbo.Encounter e ON e.EncounterID=c.EncounterID JOIN dbo.Department d ON d.DepartmentID=e.DepartmentID WHERE d.FacilityID=? ORDER BY pi.PrescriptionID DESC',facility=True,fields=[('PrescriptionID','Prescription','select',1,'SELECT PrescriptionID AS id,CONCAT(\'Prescription #\',PrescriptionID) AS name FROM dbo.Prescription ORDER BY PrescriptionID DESC'),('MedicationID','Medication','select',1,'SELECT MedicationID AS id,MedicationName AS name FROM dbo.Medication ORDER BY MedicationName'),('Dosage','Dosage','text',1),('Frequency','Frequency','text',1),('Duration','Duration','text',1),('Instructions','Instructions','textarea',0)])
}

@app.route('/')
def index():
    stats=one("SELECT (SELECT COUNT(*) FROM dbo.Facility) Hospitals,(SELECT COUNT(*) FROM dbo.Province) Provinces,(SELECT COUNT(*) FROM dbo.Patient) Patients,(SELECT COUNT(*) FROM dbo.Staff) Staff,(SELECT COUNT(*) FROM dbo.Encounter) Encounters,(SELECT COUNT(*) FROM dbo.Invoice) Invoices")
    provinces=rows('SELECT p.ProvinceID,p.ProvinceName,COUNT(DISTINCT d.DistrictID) Districts,COUNT(DISTINCT f.FacilityID) Hospitals FROM dbo.Province p LEFT JOIN dbo.District d ON d.ProvinceID=p.ProvinceID LEFT JOIN dbo.Facility f ON f.DistrictID=d.DistrictID GROUP BY p.ProvinceID,p.ProvinceName ORDER BY p.ProvinceName')
    hospitals=rows('SELECT TOP 30 f.FacilityID,f.FacilityName,f.RegistrationNumber,ot.OwnershipName,d.DistrictName,p.ProvinceName FROM dbo.Facility f JOIN dbo.OwnershipType ot ON ot.OwnershipTypeID=f.OwnershipTypeID JOIN dbo.District d ON d.DistrictID=f.DistrictID JOIN dbo.Province p ON p.ProvinceID=d.ProvinceID ORDER BY f.FacilityName')
    return render_template('index.html',stats=stats,provinces=provinces,hospitals=hospitals)

@app.route('/hospital/<int:fid>')
def hospital(fid):
    f=one('SELECT f.FacilityID,f.FacilityName,f.RegistrationNumber,f.Address,f.ContactNumber,ot.OwnershipName,d.DistrictName,p.ProvinceName FROM dbo.Facility f JOIN dbo.OwnershipType ot ON ot.OwnershipTypeID=f.OwnershipTypeID JOIN dbo.District d ON d.DistrictID=f.DistrictID JOIN dbo.Province p ON p.ProvinceID=d.ProvinceID WHERE f.FacilityID=?',(fid,))
    if not f: abort(404)
    stats=one('''SELECT (SELECT COUNT(*) FROM dbo.Department WHERE FacilityID=?) Departments,(SELECT COUNT(*) FROM dbo.Staff s JOIN dbo.Department d ON d.DepartmentID=s.DepartmentID WHERE d.FacilityID=?) Staff,(SELECT COUNT(*) FROM dbo.Ward WHERE FacilityID=?) Wards,(SELECT COUNT(*) FROM dbo.Bed b JOIN dbo.Ward w ON w.WardID=b.WardID WHERE w.FacilityID=?) Beds,(SELECT COUNT(*) FROM dbo.Appointment WHERE FacilityID=?) Appointments,(SELECT COUNT(*) FROM dbo.Encounter e JOIN dbo.Department d ON d.DepartmentID=e.DepartmentID WHERE d.FacilityID=?) Encounters,(SELECT COUNT(*) FROM dbo.Invoice WHERE FacilityID=?) Invoices''',(fid,fid,fid,fid,fid,fid,fid))
    return render_template('hospital.html',facility=f,stats=stats)



@app.route('/module/<key>', methods=['GET', 'POST'])
def module(key):
    cfg = MODULES.get(key)
    if not cfg:
        abort(404)

    fid = request.args.get('facility_id', type=int)

    if cfg['facility'] and not fid:
        return redirect(url_for('index'))

    # Admissions and payments must use their transaction workflows.
    if request.method == 'POST' and key in ('admissions', 'payments'):
        flash('Use the Transactions page for admissions, discharges, and payments.', 'error')
        return redirect(url_for('operations'))

    if request.method == 'POST':
        names = []
        vals = []

        for field in cfg['fields']:
            col, label, typ, required, *extra = field

            val = request.form.get(col, '').strip()

            if required and not val:
                flash(f'{label} is required.', 'error')
                return redirect(
                    url_for('module', key=key, facility_id=fid)
                    if fid else url_for('module', key=key)
                )

            if not val:
                val = None

            # Convert number values
            if val is not None and typ == 'number':
                val = float(val)

            # Handle patient registration date
            if key == 'patients' and col == 'RegistrationDate':
                if val == 'TODAY' or val is None:
                    val = date.today()

            # Convert date and time values
            elif val is not None and typ == 'datetime-local':
                val = datetime.fromisoformat(val)

            elif val is not None and typ == 'date':
                val = date.fromisoformat(val)

            # Validate staff type
            if (
                val is not None
                and typ == 'select'
                and extra
                and isinstance(extra[0], list)
                and col == 'StaffType'
                and val not in extra[0]
            ):
                flash('Invalid staff type.', 'error')
                return redirect(request.url)

            names.append(col)
            vals.append(val)

        # Automatically add facility ID where required
        if key in ('departments', 'appointments', 'invoices', 'facility_stock'):
            names.append('FacilityID')
            vals.append(fid)

        # A new invoice always starts as Pending. Payment procedures update it later.
        if key == 'invoices':
            names.append('Status')
            vals.append('Pending')

        # Validate names and dates before SQL Server receives the insert.
        if key in ('patients', 'staff'):
            full_name = vals[names.index('FullName')].strip()
            if not full_name or re.search(r'[0-9]', full_name):
                flash('Full name is required and must not contain digits.', 'error')
                return redirect(url_for('module', key=key, facility_id=fid) if fid else url_for('module', key=key))

        if key == 'patients':
            dob = vals[names.index('DateOfBirth')]
            reg = vals[names.index('RegistrationDate')]
            if dob > reg:
                flash('Date of birth cannot be after the registration date.', 'error')
                return redirect(url_for('module', key=key))
            if reg > date.today():
                flash('Registration date cannot be in the future.', 'error')
                return redirect(url_for('module', key=key))

        if key == 'staff' and vals[names.index('HireDate')] > date.today():
            flash('Hire date cannot be in the future.', 'error')
            return redirect(url_for('module', key=key, facility_id=fid))

        sql = (
            f"INSERT INTO dbo.{cfg['table']} "
            f"({','.join('[' + n + ']' for n in names)}) "
            f"VALUES ({','.join('?' for _ in names)})"
        )

        try:
            if key == 'staff':
                with get_connection() as conn:
                    cur = conn.cursor()

                    try:
                        # Insert staff and retrieve generated StaffID
                        result = cur.execute(
                            f"""
                            INSERT INTO dbo.Staff
                            ({','.join('[' + n + ']' for n in names)})
                            OUTPUT INSERTED.StaffID
                            VALUES ({','.join('?' for _ in names)})
                            """,
                            vals
                        ).fetchone()

                        if result is None or result[0] is None:
                            raise Exception(
                                'Could not retrieve the generated StaffID.'
                            )

                        staff_id = int(result[0])

                        staff_type = vals[names.index('StaffType')]
                        role = vals[names.index('Role')]

                        # Insert corresponding staff subtype
                        if staff_type == 'Medical':
                            cur.execute(
                                """
                                INSERT INTO dbo.MedicalStaff (StaffID)
                                VALUES (?)
                                """,
                                (staff_id,)
                            )
                        else:
                            cur.execute(
                                """
                                INSERT INTO dbo.NonMedicalStaff
                                (StaffID, JobFunction)
                                VALUES (?, ?)
                                """,
                                (staff_id, role)
                            )

                        conn.commit()

                    except Exception:
                        conn.rollback()
                        raise

            else:
                insert(sql, vals)

            flash(
                f'{cfg["title"]}: record added successfully.',
                'success'
            )

        except Exception as e:
            flash(
                f'Could not save record. Check required relationships '
                f'and values. Details: {str(e)[:240]}',
                'error'
            )

        return redirect(
            url_for('module', key=key, facility_id=fid)
            if fid else url_for('module', key=key)
        )

    # Load existing records
    params = (fid,) if cfg['facility'] else ()
    data = rows(cfg['select'], params)

    # Prepare form fields
    form_fields = []

    for field in cfg['fields']:
        col, label, typ, required, *extra = field

        options = []

        if typ == 'select':
            source = extra[0]

            if isinstance(source, str):
                if '?' in source and cfg['facility']:
                    options = rows(source, (fid,))
                elif '?' in source:
                    options = rows(source, ())
                else:
                    options = rows(source)
            else:
                options = [
                    {'id': v, 'name': v}
                    for v in source
                ]

        form_fields.append({
            'name': col,
            'label': label,
            'type': typ,
            'required': required,
            'options': options
        })

    return render_template(
        'module.html',
        cfg=cfg,
        key=key,
        data=data,
        fields=form_fields,
        fid=fid,
        today=date.today().isoformat()
    )


@app.route('/reports')
def reports():
    start_date = request.args.get('start_date') or date.today().replace(day=1).isoformat()
    end_date = request.args.get('end_date') or date.today().isoformat()
    facility_id = request.args.get('facility_id', '').strip()
    facilities = rows('SELECT FacilityID, FacilityName FROM dbo.Facility ORDER BY FacilityName')
    scope = ''
    params = [start_date, end_date]
    if facility_id.isdigit():
        scope = ' AND FacilityID = ?'
    # Each report is a read-only SELECT. End date is inclusive on the website.
    appointment_sql = '''SELECT FacilityName, AppointmentID, PatientName, DoctorName,
        DepartmentName, AppointmentDateTime, Reason, Status
        FROM dbo.vw_AppointmentDetails
        WHERE AppointmentDateTime >= ? AND AppointmentDateTime < DATEADD(day,1,?)''' + scope + ''' ORDER BY AppointmentDateTime DESC'''
    admission_sql = '''SELECT FacilityName, PatientName, DepartmentName, WardName, BedNumber,
        AdmissionDate, DischargeDate, AdmissionStatus
        FROM dbo.vw_AdmissionDetails
        WHERE AdmissionDate >= ? AND AdmissionDate < DATEADD(day,1,?)''' + scope + ''' ORDER BY AdmissionDate DESC'''
    revenue_scope = ' WHERE f.FacilityID = ?' if facility_id.isdigit() else ''
    revenue_sql = '''
        WITH InvoiceTotals AS (
            SELECT FacilityID, COUNT(*) AS InvoiceCount,
                   SUM(InvoiceTotal) AS TotalInvoiced,
                   SUM(BalanceDue) AS TotalOutstanding
            FROM dbo.vw_InvoiceSummary
            WHERE IssuedAt >= ? AND IssuedAt < DATEADD(day,1,?)
            GROUP BY FacilityID
        ), PaymentTotals AS (
            SELECT i.FacilityID, SUM(p.Amount) AS TotalReceived
            FROM dbo.Payment p
            JOIN dbo.Invoice i ON i.InvoiceID = p.InvoiceID
            WHERE p.PaidAt >= ? AND p.PaidAt < DATEADD(day,1,?)
            GROUP BY i.FacilityID
        )
        SELECT f.FacilityName, COALESCE(it.InvoiceCount,0) AS InvoiceCount,
               COALESCE(it.TotalInvoiced,0) AS TotalInvoiced,
               COALESCE(pt.TotalReceived,0) AS TotalReceived,
               COALESCE(it.TotalOutstanding,0) AS TotalOutstanding
        FROM dbo.Facility f
        LEFT JOIN InvoiceTotals it ON it.FacilityID=f.FacilityID
        LEFT JOIN PaymentTotals pt ON pt.FacilityID=f.FacilityID
    ''' + revenue_scope + ' ORDER BY TotalReceived DESC'
    inventory_sql = '''SELECT FacilityName, ItemName, Category, UnitOfMeasure,
        AvailableQuantity, ReorderLevel FROM dbo.vw_FacilityStockBalance
        WHERE AvailableQuantity <= ReorderLevel''' + (' AND FacilityID = ?' if facility_id.isdigit() else '') + ''' ORDER BY FacilityName, ItemName'''
    extra = [int(facility_id)] if facility_id.isdigit() else []
    appointment_data = rows(appointment_sql, tuple(params + extra))
    admission_data = rows(admission_sql, tuple(params + extra))
    revenue_data = rows(revenue_sql, tuple(params + params + extra))
    inventory_data = rows(inventory_sql, tuple(extra))
    performance_sql = '''SELECT FacilityID, FacilityName, ProvinceName, DistrictName,
        DepartmentCount, StaffCount, TotalBeds, OccupiedBeds, AppointmentCount
        FROM dbo.vw_FacilityOverview''' + (' WHERE FacilityID = ?' if facility_id.isdigit() else '') + ' ORDER BY ProvinceName, FacilityName'
    performance = rows(performance_sql, tuple(extra))
    return render_template('reports.html', facilities=facilities, start_date=start_date,
        end_date=end_date, facility_id=facility_id, appointments=appointment_data,
        admissions=admission_data, revenue=revenue_data, inventory=inventory_data,
        performance=performance)


@app.route('/operations', methods=['GET', 'POST'])
def operations():
    if request.method == 'POST':
        action = request.form.get('action')

        try:
            with get_connection() as conn:
                cur = conn.cursor()

                if action == 'admit':
                    cur.execute(
                        'EXEC dbo.sp_AdmitPatient ?, ?, ?',
                        int(request.form['encounter_id']),
                        int(request.form['bed_id']),
                        request.form.get('reason') or None
                    )
                    message = 'Admission completed. Bed status was updated.'

                elif action == 'discharge':
                    cur.execute(
                        'EXEC dbo.sp_DischargePatient ?',
                        int(request.form['admission_id'])
                    )
                    message = 'Patient discharged and bed released.'

                elif action == 'payment':
                    invoice_id = int(request.form['invoice_id'])
                    amount = Decimal(request.form['amount'])
                    payment_method = request.form['payment_method']

                    cur.execute(
                        'EXEC dbo.sp_RecordPayment ?, ?, ?',
                        invoice_id,
                        amount,
                        payment_method
                    )

                    message = 'Payment recorded and invoice status updated successfully.'

                elif action == 'issue':
                    cur.execute(
                        'EXEC dbo.sp_IssueInventory ?, ?, ?',
                        int(request.form['stock_id']),
                        float(request.form['quantity']),
                        request.form.get('reference') or None
                    )
                    message = 'Inventory issue recorded successfully.'

                else:
                    raise ValueError('Unknown operation selected.')

                conn.commit()

            flash(message, 'success')

        except Exception as exc:
            flash(str(exc), 'error')

        return redirect(url_for('operations'))

    encounters = rows('''
        SELECT e.EncounterID AS id,
        CONCAT(p.FullName, ' - ', st.ServiceName,
        ' - Encounter #', e.EncounterID) AS name
        FROM dbo.Encounter e
        JOIN dbo.Patient p ON p.PatientID=e.PatientID
        JOIN dbo.ServiceType st ON st.ServiceTypeID=e.ServiceTypeID
        WHERE st.ServiceName=N'IPD'
        AND NOT EXISTS (
            SELECT 1 FROM dbo.Admission a
            WHERE a.EncounterID=e.EncounterID
        )
        ORDER BY e.EncounterID DESC
    ''')

    beds = rows('''
        SELECT b.BedID AS id,
        CONCAT(f.FacilityName, ' / ', w.WardName,
        ' / ', b.BedNumber) AS name
        FROM dbo.Bed b
        JOIN dbo.Ward w ON w.WardID=b.WardID
        JOIN dbo.Facility f ON f.FacilityID=w.FacilityID
        WHERE b.BedStatus=N'Available'
        ORDER BY f.FacilityName,w.WardName,b.BedNumber
    ''')

    active_admissions = rows('''
        SELECT AdmissionID AS id,
        CONCAT(PatientName, ' - ', FacilityName,
        ' - Bed ', BedNumber) AS name
        FROM dbo.vw_AdmissionDetails
        WHERE AdmissionStatus=N'Admitted'
        AND DischargeDate IS NULL
        ORDER BY AdmissionDate DESC
    ''')

    invoices = rows('''
        SELECT InvoiceID AS id,
        CONCAT('Invoice #',InvoiceID,' - ',PatientName,
        ' - Balance: ',BalanceDue) AS name
        FROM dbo.vw_InvoiceSummary
        WHERE BalanceDue > 0
        ORDER BY IssuedAt DESC
    ''')

    stocks = rows('''
        SELECT StockID AS id,
        CONCAT(FacilityName,' - ',ItemName,
        ' (available: ',AvailableQuantity,')') AS name
        FROM dbo.vw_FacilityStockBalance
        WHERE AvailableQuantity > 0
        ORDER BY FacilityName,ItemName
    ''')

    return render_template(
        'operations.html',
        encounters=encounters,
        beds=beds,
        active_admissions=active_admissions,
        invoices=invoices,
        stocks=stocks
    )


@app.route('/province/<int:pid>')
def province(pid):
    p=one('SELECT ProvinceID,ProvinceName FROM dbo.Province WHERE ProvinceID=?',(pid,))
    if not p: abort(404)
    hospitals=rows('SELECT f.FacilityID,f.FacilityName,f.RegistrationNumber,d.DistrictName,ot.OwnershipName FROM dbo.Facility f JOIN dbo.District d ON d.DistrictID=f.DistrictID JOIN dbo.OwnershipType ot ON ot.OwnershipTypeID=f.OwnershipTypeID WHERE d.ProvinceID=? ORDER BY d.DistrictName,f.FacilityName',(pid,))
    return render_template('province.html',province=p,hospitals=hospitals)

@app.errorhandler(500)
def server_error(e):
    return render_template('error.html',message='The database request could not be completed. Check that your SQL Server is running and the required tables exist.'),500

if __name__=='__main__': app.run(debug=True)
