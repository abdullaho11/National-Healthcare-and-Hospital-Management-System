# National Healthcare Management System — Web Demonstration

A Flask + Microsoft SQL Server demonstration interface built for the supplied `NationalHealthcare` SQL Server schema.

## Requirements
- Windows 10/11
- Python 3.10+
- Microsoft SQL Server Express and SSMS
- ODBC Driver 18 for SQL Server

## Setup
1. Extract this ZIP to a folder.
2. Open Command Prompt in that folder.
3. Create and activate a virtual environment:
   ```bat
   python -m venv venv
   venv\Scripts\activate.bat
   ```
4. Install packages:
   ```bat
   pip install -r requirements.txt
   ```
5. Copy `.env.example` to `.env` and confirm the SQL Server settings. Typical local settings:
   ```text
   DB_SERVER=.\\SQLEXPRESS
   DB_NAME=NationalHealthcare
   DB_DRIVER=ODBC Driver 18 for SQL Server
   DB_TRUSTED_CONNECTION=yes
   FLASK_SECRET_KEY=change-this-demo-key
   ```
6. Confirm your database and tables exist in SSMS. This website does not create or drop database tables.
7. Start the website:
   ```bat
   python app.py
   ```
8. Open http://127.0.0.1:5000

## Included areas
- National dashboard, province directory and hospital directory
- Hospital dashboard with hospital-scoped activity
- Patient directory and registration
- Departments, staff, appointments, encounters (OPD/IPD/Emergency), consultations and diagnoses
- Wards, beds, admissions and discharges
- Patient procedures / operations records
- Invoices, invoice items, payments and billable services
- Medication catalogue, inventory, facility stock and stock movements
- Lab test catalogue, lab orders and results
- Prescriptions and prescription items

## Important implementation notes
- Uses Microsoft SQL Server syntax and `pyodbc`; it is not a MySQL application.
- The application expects the tables/columns from the supplied SQL Server schema.
- `Patient` is a national-level table. Hospital activity is scoped through the relationships in the schema (appointments, encounters, departments, invoices, etc.).
- `PatientProcedure` records procedures and their responsible medical staff. The current schema does not provide a dedicated operating-theatre schedule or theatre-resource table.
- Some modules are shared catalogues (for example medications, lab tests and procedure types), while transactional records are scoped to a hospital where the schema supports that relationship.
- This is a classroom demonstration, not a production clinical system. It does not implement authentication, role permissions, audit logging, clinical safety controls, automatic stock deduction, automatic bed-status changes, or a full financial ledger.
- Foreign-key dropdowns help users choose existing related records. Add prerequisite records first (for example departments before staff, and encounters before consultations).

## Suggested demo sequence
1. Open a hospital from the national dashboard.
2. Add departments, then staff.
3. Add wards and beds.
4. Register a patient and create an appointment.
5. Create Department-Service mappings in SSMS (the schema requires the mapping before an encounter can be created).
6. Create an OPD, IPD or Emergency encounter; then add consultation, diagnosis, prescription or lab order.
7. For IPD, add an admission against an IPD encounter and a bed.
8. Record procedures, invoices, invoice items and payments.
9. Add inventory items, facility stock and stock movements.


## December 2026 update

1. Keep your existing `.env` file. Do not replace it with the example file.
2. Run `Additional_Constraints.sql` in SSMS against the existing `NationalHealthcare` database. Do not rerun `DBMSfinalproj(1).sql` on a database that already has tables.
3. The invoice workflow is: create an invoice in the hospital's Invoices & Billing module (status is automatically Pending), add one or more records in Invoice Items, then record payments from Transactions. Payments must use `sp_RecordPayment`; direct payment insertion is disabled in the web form.
4. The payment procedure calculates the invoice total from invoice items, prevents payments above the remaining balance, inserts the payment, and updates invoice status to Partially Paid or Paid.
5. The Reports revenue section separates invoices issued during the selected period from payments actually received during the selected period.
6. Extract the updated ZIP over a copy of your project, preserving your current `.env`, then run `venv\Scripts\activate.bat` and `py app.py`.
