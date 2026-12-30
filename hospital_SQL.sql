USE HospitalDBs;
GO

CREATE TABLE Departments (
    DepartmentID INT PRIMARY KEY,
    DepartmentName VARCHAR(50) NOT NULL
);

CREATE TABLE Doctors (
    DoctorID INT PRIMARY KEY,
    DoctorName VARCHAR(50) NOT NULL,
    DepartmentID INT NOT NULL REFERENCES Departments(DepartmentID)
);

CREATE TABLE Patients (
    PatientID INT PRIMARY KEY,
    Gender VARCHAR(10) NOT NULL,
    Age INT NOT NULL
);

CREATE TABLE Admissions (
    AdmissionID INT PRIMARY KEY,
    PatientID INT NOT NULL REFERENCES Patients(PatientID),
    DoctorID INT NOT NULL REFERENCES Doctors(DoctorID),
    AdmitDate DATE NOT NULL,
    DischargeDate DATE NOT NULL
);

INSERT INTO Departments VALUES
(1,'Cardiology'), (2,'Orthopaedics'), (3,'Paediatrics'), (4,'General Medicine');

INSERT INTO Doctors VALUES
(1,'Doctor A',1), (2,'Doctor B',1), (3,'Doctor C',2), (4,'Doctor D',2),
(5,'Doctor E',3), (6,'Doctor F',3), (7,'Doctor G',4), (8,'Doctor H',4);

WITH N AS (
    SELECT TOP (200) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
    FROM sys.all_objects
)
INSERT INTO Patients
SELECT n, CASE WHEN n % 2 = 0 THEN 'Female' ELSE 'Male' END, (n * 17) % 80 + 1
FROM N;

WITH N AS (
    SELECT TOP (600) CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS INT) AS n
    FROM sys.all_objects
)
INSERT INTO Admissions
SELECT n,
       (n * 13) % 200 + 1,
       (n * 5) % 8 + 1,
       DATEADD(DAY, (n * 37) % 700, '2025-01-01'),
       DATEADD(DAY, (n * 37) % 700 + (n * 7) % 10 + 1, '2025-01-01')
FROM N;



SELECT d.DepartmentName,
       COUNT(*) AS TotalAdmissions,
       AVG(DATEDIFF(DAY, a.AdmitDate, a.DischargeDate) * 1.0) AS AvgStayDays
FROM Admissions a
JOIN Doctors doc ON doc.DoctorID = a.DoctorID
JOIN Departments d ON d.DepartmentID = doc.DepartmentID
GROUP BY d.DepartmentName
ORDER BY TotalAdmissions DESC;


UPDATE a
SET DoctorID = CASE
        WHEN x.r < 10 THEN 1  WHEN x.r < 18 THEN 2
        WHEN x.r < 30 THEN 3  WHEN x.r < 40 THEN 4
        WHEN x.r < 52 THEN 5  WHEN x.r < 62 THEN 6
        WHEN x.r < 82 THEN 7  ELSE 8 END
FROM Admissions a
CROSS APPLY (SELECT CAST(SUBSTRING(HASHBYTES('SHA2_256',
    CONCAT('doc', a.AdmissionID)), 1, 2) AS INT) % 100 AS r) x;

UPDATE a
SET DischargeDate = DATEADD(DAY,
    CASE WHEN a.DoctorID IN (1,2) THEN 2 + x.r % 8    -- Cardiology
         WHEN a.DoctorID IN (3,4) THEN 3 + x.r % 10   -- Orthopaedics
         WHEN a.DoctorID IN (5,6) THEN 1 + x.r % 4    -- Paediatrics
         ELSE 1 + x.r % 6 END,                        -- General Medicine
    a.AdmitDate)
FROM Admissions a
CROSS APPLY (SELECT CAST(SUBSTRING(HASHBYTES('SHA2_256',
    CONCAT('stay', a.AdmissionID)), 1, 2) AS INT) AS r) x;



WITH Monthly AS (
    SELECT DATEFROMPARTS(YEAR(AdmitDate), MONTH(AdmitDate), 1) AS MonthStart,
           COUNT(*) AS Admissions
    FROM Admissions
    GROUP BY DATEFROMPARTS(YEAR(AdmitDate), MONTH(AdmitDate), 1)
)
SELECT MonthStart,
       Admissions,
       LAG(Admissions) OVER (ORDER BY MonthStart) AS PreviousMonth,
       Admissions - LAG(Admissions) OVER (ORDER BY MonthStart) AS Change,
       SUM(Admissions) OVER (ORDER BY MonthStart) AS RunningTotal
FROM Monthly
ORDER BY MonthStart;


UPDATE a
SET AdmitDate = DATEADD(MONTH, x.m - MONTH(a.AdmitDate), a.AdmitDate),
    DischargeDate = DATEADD(DAY,
        DATEDIFF(DAY, a.AdmitDate, a.DischargeDate),
        DATEADD(MONTH, x.m - MONTH(a.AdmitDate), a.AdmitDate))
FROM Admissions a
CROSS APPLY (SELECT 7 + a.AdmissionID % 2 AS m) x
WHERE CAST(SUBSTRING(HASHBYTES('SHA2_256',
    CONCAT('season', a.AdmissionID)), 1, 1) AS INT) % 5 = 0;