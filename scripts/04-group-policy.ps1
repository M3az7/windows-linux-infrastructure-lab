# Stage 4, on DC01.
$ou = 'OU=LAB,DC=lab,DC=internal'

# 1) Domain password and lockout policy
Set-ADDefaultDomainPasswordPolicy lab.internal -MinPasswordLength 12 -ComplexityEnabled $true -LockoutThreshold 5 -LockoutDuration 00:30:00 -LockoutObservationWindow 00:30:00

# 2) No Control Panel for staff (user policy)
$a = 'LAB - Block Control Panel'
New-GPO $a | New-GPLink -Target "OU=Staff,$ou"
Set-GPRegistryValue $a -Key 'HKCU\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer' -ValueName NoControlPanel -Type DWord -Value 1

# 3) No USB storage on servers (computer policy)
$b = 'LAB - Block USB Storage'
New-GPO $b | New-GPLink -Target "OU=Servers,$ou"
$k = 'HKLM\Software\Policies\Microsoft\Windows\RemovableStorageDevices\{53f5630d-b6bf-11d0-94f2-00a0c91efb8b}'
'Deny_Read','Deny_Write','Deny_Execute' | ForEach-Object { Set-GPRegistryValue $b -Key $k -ValueName $_ -Type DWord -Value 1 }
# The deny values alone still let an administrator initialize the raw disk, so the USB storage driver is disabled too.
Set-GPRegistryValue $b -Key 'HKLM\SYSTEM\CurrentControlSet\Services\USBSTOR' -ValueName Start -Type DWord -Value 4
