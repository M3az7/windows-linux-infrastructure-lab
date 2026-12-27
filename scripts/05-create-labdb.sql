-- Stage 5, on SQL01, as a member of LAB\Domain Admins. Windows authentication only.
EXEC sp_configure 'show advanced options', 1; RECONFIGURE;
EXEC sp_configure 'max server memory (MB)', 1024; RECONFIGURE;
GO
CREATE DATABASE LabDB;
GO
USE LabDB;
CREATE TABLE dbo.Employees(Id INT IDENTITY PRIMARY KEY, Name NVARCHAR(50), Dept NVARCHAR(50));
INSERT dbo.Employees(Name, Dept) VALUES ('Ali','IT'),('Mona','HR'),('Yousef','Finance'),('Huda','IT'),('Sami','Sales');

-- Read-only access goes to the AD group, not to a person
CREATE LOGIN [LAB\db-readers] FROM WINDOWS;
CREATE USER [LAB\db-readers] FOR LOGIN [LAB\db-readers];
ALTER ROLE db_datareader ADD MEMBER [LAB\db-readers];
