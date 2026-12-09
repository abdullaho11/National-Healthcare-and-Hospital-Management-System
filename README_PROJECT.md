# National Healthcare Management System
## DBMS Semester Project — Setup and User Guide

**Project type:** Database Management System with a Flask web interface  
**Database:** Microsoft SQL Server  
**Backend:** Python / Flask  
**Database connection:** `pyodbc`  
**Team members:** Abdullah Mehmood and Seenan Bin Wahid

---

## 1. Project Overview

The National Healthcare Management System is a database-driven application designed to demonstrate how a healthcare organization can manage facilities and their related operations through a centralized database.

The project includes a SQL Server database and a web interface developed with Flask. The interface allows users to view and manage records without writing SQL queries for every operation.

### Main areas demonstrated

- National dashboard and facility directory
- Province, district, hospital, and clinic information
- Patient registration and patient records
- Departments and staff management
- Appointments and patient encounters (OPD, IPD, and Emergency)
- Consultations, diagnoses, prescriptions, and laboratory orders
- Wards, beds, patient admissions, and discharges
- Patient procedures / operations records
- Invoices, invoice items, and payments
- Inventory items, facility stock, and stock movements
- Database views, reports, constraints, and stored procedures

The project uses fictional sample data for demonstration purposes.

---

## 2. Technologies Used

| Technology | Purpose |
|---|---|
| Microsoft SQL Server Express | Database server |
| SQL Server Management Studio (SSMS) | Database creation and SQL script execution |
| Python 3 | Backend programming |
| Flask | Web application framework |
| pyodbc | Connection between Python and SQL Server |
| HTML / CSS | Web interface |
| python-dotenv | Loading database configuration from `.env` |

**Important:** This is a Microsoft SQL Server project. It is not designed for MySQL.

---

## 3. System Requirements

Install the following software on the Windows PC where the project will run:

1. **Windows 10 or Windows 11**
2. **Python 3.10 or later**
3. **Microsoft SQL Server Express**
4. **SQL Server Management Studio (SSMS)**
5. **Microsoft ODBC Driver 18 for SQL Server**

During SQL Server installation, make sure the SQL Server instance is available. The default instance used in this project is:

```text
.\SQLEXPRESS
```

If SQL Server is installed with a different instance name, update `DB_SERVER` in the `.env` file accordingly.

---

## 4. Project Folder Structure

The main project folder should contain the Flask application, templates, static files, requirements file, configuration example, SQL scripts, and project report.

A recommended structure is:

```text
NationalHealthcare_Viva_Web_Demo/
│
├── app.py
├── requirements.txt
├── .env.example
├── README.md
│
├── templates/
│   ├── base.html
│   ├── index.html
│   ├── hospital.html
│   ├── module.html
│   ├── operations.html
│   ├── province.html
│   ├── reports.html
│   └── error.html
│
├── static/
│   └── style.css
│
├── SQL/
│   ├── 06_NationalHealthcare_Viva_Complete_Setup.sql
│   ├── 07_NationalHealthcare_Viva_Reports.sql
│   ├── 08_Add_13_Check_Constraints_To_Existing_Viva.sql
│   ├── 09_NationalHealthcare_Viva_Sample_Data.sql
│   └── NationalHealthcare_Viva_Full_Population.sql
│
└── Project_Report/
    └── [Project report file]
```

The actual names of the report and SQL files may differ depending on the files included in the submitted ZIP.

---

## 5. Database Setup (SQL Server)

### Step 1 — Start SQL Server

1. Open **SQL Server Management Studio (SSMS)**.
2. Connect to the Database Engine.
3. Select the SQL Server instance used by the project, normally:

```text
.\SQLEXPRESS
```

4. Connect using **Windows Authentication**, unless SQL Server authentication has been configured.

### Step 2 — Create the project database and tables

1. In SSMS, open the file:

```text
06_NationalHealthcare_Viva_Complete_Setup.sql
```

2. Execute the **entire script** by pressing `F5`.
3. The script creates the database named:

```text
NationalHealthcare_Viva
```

4. It creates the project tables, reference data, database views, and transaction stored procedures.

**Important:** This is a fresh-install script. Run it only once on a new/empty `NationalHealthcare_Viva` database. Do not run it again if the database already contains the project tables. It is designed to stop rather than overwrite existing tables.

### Step 3 — Add the additional CHECK constraints

1. Open:

```text
08_Add_13_Check_Constraints_To_Existing_Viva.sql
```

2. Execute the entire script in SSMS.
3. This adds the additional data-validation constraints to `NationalHealthcare_Viva`. The script checks whether each constraint already exists before adding it.

### Step 4 — Insert demonstration data

Choose **one** of the following options:

**Option A — Standard sample data**

Run:

```text
09_NationalHealthcare_Viva_Sample_Data.sql
```

This inserts a smaller set of fictional records for demonstrating the main modules.

**Option B — Larger demonstration dataset**

Run:

```text
NationalHealthcare_Viva_Full_Population.sql
```

This inserts a larger set of fictional records across the four provinces, including facilities, patients, departments, staff, and related operational records.

**Do not run both sample-data scripts on the same fresh database.** They use overlapping demonstration records. The larger population script is intended to be run once and stops if its demo facility records already exist.

### Step 5 — Run the report queries (optional)

Open and execute:

```text
07_NationalHealthcare_Viva_Reports.sql
```

This file contains SELECT-based report queries, such as facility overview, appointments, admissions, revenue, inventory levels, and patient registration summaries. It does not create the database.

### Step 6 — Verify the database

In SSMS, refresh the **Databases** list and confirm that `NationalHealthcare_Viva` exists.

You can also run:

```sql
USE NationalHealthcare_Viva;
GO

SELECT COUNT(*) AS TotalTables
FROM sys.tables
WHERE schema_id = SCHEMA_ID('dbo');

SELECT name AS TableName
FROM sys.tables
WHERE schema_id = SCHEMA_ID('dbo')
ORDER BY name;
```

The setup is expected to create 35 project tables.

---

## 6. Configure the Flask Application

The Flask application reads its SQL Server connection settings from a `.env` file.

### Step 1 — Create the `.env` file

1. In the main project folder, make a copy of `.env.example`.
2. Rename the copy to:

```text
.env
```

3. Open `.env` in a text editor and configure it as follows for the default local SQL Server Express setup:

```env
DB_SERVER=.\SQLEXPRESS
DB_NAME=NationalHealthcare_Viva
DB_DRIVER=ODBC Driver 18 for SQL Server
DB_TRUSTED_CONNECTION=yes
FLASK_SECRET_KEY=replace-this-with-a-random-secret
```

If your SQL Server instance has a different name, change `DB_SERVER`.

If you use SQL Server username/password authentication instead of Windows Authentication, set `DB_TRUSTED_CONNECTION=no` and provide your own `DB_USER` and `DB_PASSWORD` values. Do not share these credentials.

**Security note:** The `.env` file is private configuration. Do not upload it publicly or include a real credentials file in the submitted ZIP. Include `.env.example` instead.

---

## 7. Install Python Dependencies

1. Open the main project folder in File Explorer.
2. Click the address bar, type `cmd`, and press Enter. This opens Command Prompt in the project folder.
3. Create a virtual environment:

```bat
python -m venv venv
```

4. Activate it:

```bat
venv\Scripts\activate.bat
```

5. Install the required packages:

```bat
python -m pip install --upgrade pip
pip install -r requirements.txt
```

The `requirements.txt` file contains the Python packages required by the application, including Flask, pyodbc, and python-dotenv.

---

## 8. Run the Website

Before starting the website:

- Make sure the SQL Server service is running.
- Make sure the `NationalHealthcare_Viva` database exists.
- Make sure the `.env` file contains the correct connection settings.
- Make sure the Python virtual environment is activated.

In Command Prompt, run:

```bat
python app.py
```

When the Flask server starts successfully, open the following address in a web browser:

```text
http://127.0.0.1:5001/
```

The Viva copy is configured to use port **5001** so it can run separately from the original project website, which uses port **5000**.

To stop the website, return to Command Prompt and press:

```text
CTRL + C
```

---

## 9. Suggested Demonstration Flow

For a clear project demonstration, the following sequence is recommended:

1. Open the National Healthcare dashboard.
2. Show the province and facility directory.
3. Open a hospital dashboard.
4. Show patient records and register a demonstration patient.
5. Show departments and staff.
6. Create or view an appointment.
7. Demonstrate an OPD, IPD, or Emergency encounter.
8. Show related consultation, diagnosis, prescription, or laboratory records.
9. Demonstrate ward/bed information and patient admission or discharge.
10. Show invoices, invoice items, and payment recording.
11. Show inventory items, facility stock, and stock issue transactions.
12. Open the Reports section and explain the report results.

Some records depend on other records. For example, a department must exist before staff can be assigned to it, and the required department-service mapping must exist before an encounter can be created.

---

## 10. Database Views and Stored Procedures

The web application uses database views to display combined information and stored procedures to perform selected transactions.

### Views used by the website

- `vw_FacilityOverview`
- `vw_AppointmentDetails`
- `vw_AdmissionDetails`
- `vw_InvoiceSummary`
- `vw_FacilityStockBalance`

### Stored procedures used by the website

- `sp_AdmitPatient`
- `sp_DischargePatient`
- `sp_RecordPayment`
- `sp_IssueInventory`

These database objects are created by the complete setup script. They support the dashboard, reports, and transaction workflows in the Flask application.

---

## 11. Troubleshooting

### A. Website does not start

- Confirm Python is installed.
- Open Command Prompt in the correct project folder.
- Activate the virtual environment.
- Run `pip install -r requirements.txt`.
- Start the application using `python app.py`.

### B. Error: `ModuleNotFoundError`

Activate the virtual environment and install the dependencies again:

```bat
venv\Scripts\activate.bat
pip install -r requirements.txt
```

### C. Error: ODBC Driver not found

Install **Microsoft ODBC Driver 18 for SQL Server**. Confirm that the driver name in `.env` matches the installed driver:

```text
ODBC Driver 18 for SQL Server
```

### D. Error: Cannot connect to SQL Server

- Confirm that SQL Server Express is installed and running.
- Confirm the instance name in `DB_SERVER`.
- Confirm that `DB_TRUSTED_CONNECTION=yes` is used for Windows Authentication.
- Confirm that the database name is exactly `NationalHealthcare_Viva`.
- Check that the database is visible in SSMS.

### E. Error: Invalid object name / missing view or stored procedure

The database setup may be incomplete. Confirm that the complete setup script was executed successfully and that the required views and stored procedures exist in `NationalHealthcare_Viva`.

### F. Website opens but no records are displayed

The database may contain only its initial reference data. Run one of the sample-data scripts described in Section 5. Do not run both sample-data options on the same database.

### G. Port 5001 is already in use

Close the other application using port 5001, or change the port in the `app.run(...)` line at the bottom of `app.py`. If you change the port, use the corresponding address in your browser.

---

## 12. Important Notes and Limitations

- The project is intended for academic demonstration and learning, not for real clinical use.
- Sample patient and healthcare records are fictional.
- The web application connects to the `NationalHealthcare_Viva` database. It is kept separate from the original `NationalHealthcare` database.
- Do not change the database name in `.env` unless the database has also been created with that name.
- Do not run the fresh-install script against a database that already contains project tables.
- The application is intended to run locally on the computer where Python and SQL Server are installed. It is not deployed as a public website.
- The application is a demonstration interface and does not implement production-level authentication, role permissions, or a complete clinical audit system.

---

## 13. Submission Checklist

Before creating the final ZIP file, check that it contains:

- [ ] `app.py`
- [ ] `requirements.txt`
- [ ] `.env.example`
- [ ] `templates` folder
- [ ] `static` folder
- [ ] SQL setup, constraints, sample-data, and report scripts
- [ ] `README.md`
- [ ] Final project report (PDF or DOCX)
- [ ] Any required project diagrams or supporting documentation

Do **not** include:

- [ ] The real `.env` file or database passwords
- [ ] The `venv` folder
- [ ] `__pycache__` folders or `.pyc` files
- [ ] Temporary files, debug logs, or unrelated downloads

---

## 14. Project Purpose

This project demonstrates the practical implementation of DBMS concepts, including relational database design, primary and foreign keys, relationships, normalization, constraints, SQL queries, views, stored procedures, transactions, and integration of a SQL Server database with a Flask-based web interface.

**Developed by:**  
- Abdullah Mehmood  
- Seenan Bin Wahid

**Course:** Database Management Systems (DBMS)
