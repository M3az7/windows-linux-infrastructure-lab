# Run on SQL01 while signed in as a member of db-readers (LAB\lina).
function Q([string]$Sql) {
    $c = New-Object Data.SqlClient.SqlConnection 'Server=localhost;Database=LabDB;Integrated Security=true;Pooling=false'
    try { $a = New-Object Data.SqlClient.SqlDataAdapter $Sql, $c; $t = New-Object Data.DataTable; $null = $a.Fill($t); $t } finally { $c.Dispose() }
}
Write-Host "Signed in as: $(whoami)"
Q 'SELECT Id, Name, Dept FROM dbo.Employees' | Format-Table -AutoSize | Out-Host
foreach ($sql in "UPDATE dbo.Employees SET Dept='X' WHERE Id=1", "INSERT dbo.Employees(Name,Dept) VALUES('X','X')", 'DELETE dbo.Employees WHERE Id=1') {
    $verb = $sql.Split(' ')[0]
    try { $null = Q $sql; Write-Host "$verb : ALLOWED (FAIL)" } catch { Write-Host "$verb : DENIED (PASS) - $($_.Exception.InnerException.Message)" }
}
