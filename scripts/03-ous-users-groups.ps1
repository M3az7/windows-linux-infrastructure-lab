# Stage 3, on DC01. The shared starter password is typed at a masked prompt and never stored.
$root = 'DC=lab,DC=internal'
New-ADOrganizationalUnit LAB -Path $root
'Staff','Servers','Groups' | ForEach-Object { New-ADOrganizationalUnit $_ -Path "OU=LAB,$root" }
'it-admins','db-readers' | ForEach-Object { New-ADGroup $_ -GroupScope Global -Path "OU=Groups,OU=LAB,$root" }

$pw = Read-Host 'Password for the four users (12+ characters)' -AsSecureString
foreach ($u in 'omar','lina','sara','khaled') {
    New-ADUser $u -SamAccountName $u -UserPrincipalName "$u@lab.internal" -Path "OU=Staff,OU=LAB,$root" -AccountPassword $pw -Enabled $true
}
Add-ADGroupMember it-admins omar
Add-ADGroupMember db-readers lina
