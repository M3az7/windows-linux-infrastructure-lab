# Commands used on DC01 for stage 2, in order. Run them block by block: the server restarts twice.
# The Safe Mode (DSRM) password is typed at the prompt.
Rename-Computer dc01
Set-TimeZone 'Arab Standard Time'
New-NetIPAddress -InterfaceAlias 'Ethernet' -IPAddress 192.168.50.10 -PrefixLength 24 -DefaultGateway 192.168.50.1
Restart-Computer

Install-WindowsFeature AD-Domain-Services -IncludeManagementTools
Install-ADDSForest -DomainName 'lab.internal' -DomainNetbiosName 'LAB' -InstallDns   # restarts

Set-DnsServerForwarder -IPAddress 1.1.1.1,8.8.8.8
Install-WindowsFeature DHCP -IncludeManagementTools
Add-DhcpServerInDC -DnsName dc01.lab.internal -IPAddress 192.168.50.10
Add-DhcpServerv4Scope -Name 'LAB' -StartRange 192.168.50.100 -EndRange 192.168.50.200 -SubnetMask 255.255.255.0
Set-DhcpServerv4OptionValue -ScopeId 192.168.50.0 -Router 192.168.50.1 -DnsServer 192.168.50.10 -DnsDomain lab.internal

# Checks
Get-Service ntds, dns, netlogon
Resolve-DnsName microsoft.com
Get-DhcpServerInDC
Get-DhcpServerv4Lease -ScopeId 192.168.50.0
