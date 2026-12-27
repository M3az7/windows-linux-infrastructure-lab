# Run on DC01 as LAB\Administrator. Creates a daily 02:00 SQL Agent backup job on SQL01, runs it once, shows the result.
$ErrorActionPreference = 'Stop'
Invoke-Command -ComputerName SQL01 -ScriptBlock {
    $ErrorActionPreference = 'Stop'
    function Q([string]$Sql) {
        $c = New-Object Data.SqlClient.SqlConnection 'Server=localhost;Database=msdb;Integrated Security=true;Pooling=false'
        try {
            $a = New-Object Data.SqlClient.SqlDataAdapter $Sql, $c
            $a.SelectCommand.CommandTimeout = 600
            $t = New-Object Data.DataTable; $null = $a.Fill($t); $t
        } finally { $c.Dispose() }
    }
    $name = 'LabDB Daily Backup'
    if ((Q "SELECT COUNT(*) N FROM dbo.sysjobs WHERE name='$name'").N -eq 0) {
        $step = "DECLARE @f nvarchar(200)=N''LabDB_''+CONVERT(char(8),GETDATE(),112)+N''.bak''; BACKUP DATABASE LabDB TO DISK=@f WITH INIT, CHECKSUM;"
        $null = Q "EXEC sp_add_job @job_name='$name', @owner_login_name='sa';
EXEC sp_add_jobstep @job_name='$name', @step_name='Full backup', @subsystem='TSQL', @database_name='master', @command=N'$step';
EXEC sp_add_jobschedule @job_name='$name', @name='Daily 02:00', @freq_type=4, @freq_interval=1, @active_start_time=020000;
EXEC sp_add_jobserver @job_name='$name';"
    }
    $h = "SELECT TOP 1 h.instance_id, h.run_status, h.run_date, h.run_time FROM dbo.sysjobhistory h JOIN dbo.sysjobs j ON j.job_id=h.job_id WHERE j.name='$name' AND h.step_id=0 ORDER BY h.instance_id DESC"
    $old = (Q $h).instance_id
    $null = Q "EXEC sp_start_job @job_name='$name'"
    $r = $null
    for ($i = 0; $i -lt 60; $i++) { Start-Sleep 1; $r = Q $h; if ($r -and $r.instance_id -ne $old) { break } }
    $s = Q "SELECT s.name, s.enabled, s.active_start_time FROM dbo.sysschedules s JOIN dbo.sysjobschedules x ON x.schedule_id=s.schedule_id JOIN dbo.sysjobs j ON j.job_id=x.job_id WHERE j.name='$name'"
    Write-Host "Schedule: $($s.name) enabled=$($s.enabled) start=$($s.active_start_time)"
    if ($r -and $r.instance_id -ne $old -and $r.run_status -eq 1) { Write-Host "RESULT: PASS - job succeeded ($($r.run_date) $($r.run_time))" } else { Write-Host "RESULT: FAIL - run_status=$($r.run_status)" }
    $f = Q "SELECT TOP 1 m.physical_device_name P, b.backup_finish_date F FROM dbo.backupset b JOIN dbo.backupmediafamily m ON m.media_set_id=b.media_set_id WHERE b.database_name='LabDB' ORDER BY b.backup_set_id DESC"
    Write-Host "Last backup file: $($f.P) at $($f.F)"
}
