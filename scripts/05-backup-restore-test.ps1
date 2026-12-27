# Run on DC01 as LAB\Administrator. Seeds sample data, backs up LabDB, deletes the rows, restores, compares.
# The delete runs only if the backup finished and was verified.
$ErrorActionPreference = 'Stop'
Invoke-Command -ComputerName SQL01 -ScriptBlock {
    $ErrorActionPreference = 'Stop'
    function Q([string]$Sql, [string]$Db = 'master') {
        $c = New-Object Data.SqlClient.SqlConnection "Server=localhost;Database=$Db;Integrated Security=true;Pooling=false"
        try {
            $a = New-Object Data.SqlClient.SqlDataAdapter $Sql, $c
            $a.SelectCommand.CommandTimeout = 600
            $t = New-Object Data.DataTable; $null = $a.Fill($t); $t
        } finally { $c.Dispose() }
    }
    function State([string]$Label) {
        $r = Q 'SELECT COUNT(*) N, CHECKSUM_AGG(BINARY_CHECKSUM(*)) C FROM dbo.Employees' LabDB
        Write-Host ("{0,-16} rows={1} checksum={2}" -f $Label, $r.N, $r.C); "$($r.N)/$($r.C)"
    }
    if ((Q 'SELECT COUNT(*) N FROM dbo.Employees' LabDB).N -eq 0) {
        Q "TRUNCATE TABLE dbo.Employees; INSERT dbo.Employees(Name,Dept) VALUES ('Ali','IT'),('Mona','HR'),('Yousef','Finance'),('Huda','IT'),('Sami','Sales')" LabDB
    }
    $before = State 'Before backup'
    Q "BACKUP DATABASE LabDB TO DISK='LabDB_full.bak' WITH INIT, CHECKSUM"
    Q "RESTORE VERIFYONLY FROM DISK='LabDB_full.bak' WITH CHECKSUM"
    $b = Q "SELECT TOP 1 backup_finish_date F, has_backup_checksums H FROM msdb.dbo.backupset WHERE database_name='LabDB' ORDER BY backup_set_id DESC"
    if (-not $b.F) { throw 'No backup recorded, stopping before the delete' }
    Write-Host "Backup verified  finished=$($b.F) checksums=$($b.H)"
    Q 'DELETE dbo.Employees' LabDB
    $null = State 'After delete'
    Q "ALTER DATABASE LabDB SET SINGLE_USER WITH ROLLBACK IMMEDIATE; RESTORE DATABASE LabDB FROM DISK='LabDB_full.bak' WITH REPLACE, CHECKSUM; ALTER DATABASE LabDB SET MULTI_USER"
    $after = State 'After restore'
    if ($before -eq $after) { Write-Host 'RESULT: PASS - restored data matches' } else { Write-Host 'RESULT: FAIL - data differs' }
}
