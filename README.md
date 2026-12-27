# Windows and Linux Infrastructure Lab

A small company network built on one laptop: an Active Directory domain, a SQL Server with tested backups, and an Ubuntu server that signs people in with their domain accounts. Every stage was tested before moving on.

**Stack:** VirtualBox 7.2, Windows Server 2022, AD DS, DNS, DHCP, Group Policy, SQL Server 2022 Developer, Ubuntu Server 26.04 LTS, realmd, SSSD, PowerShell, Bash

## Architecture

```mermaid
flowchart TB
    NET((Internet)) --- GW["VirtualBox NAT gateway<br/>192.168.50.1"]
    GW --- LAN{{"LabNet 192.168.50.0/24<br/>VirtualBox DHCP off"}}
    LAN --- DC["DC01 - 192.168.50.10<br/>Windows Server 2022<br/>AD DS, DNS, DHCP"]
    LAN --- SQL["SQL01 - DHCP (.100)<br/>Windows Server 2022<br/>SQL Server 2022, SSMS"]
    LAN --- UB["ubuntu01 - DHCP (.101)<br/>Ubuntu Server 26.04<br/>realmd, SSSD, OpenSSH"]
```

| VM | vCPU | RAM | Disk | Address |
|---|---|---|---|---|
| DC01 | 2 | 2 GB | 60 GB | 192.168.50.10 (static) |
| SQL01 | 2 | 2.5 GB | 60 GB | DHCP from DC01 |
| ubuntu01 | 2 | 1.5 GB | 25 GB | DHCP from DC01 |

The host has 8 GB of RAM, so the VMs are smaller than usual and at most two run at once. DC01 is always one of them.

**Domain:** `lab.internal` (NetBIOS `LAB`)

```text
LAB
├── Staff     omar, lina, sara, khaled
├── Servers   SQL01, UBUNTU01
└── Groups    it-admins (omar), db-readers (lina)
```

## What was built

### 1. Network and virtual machines
A NAT network with VirtualBox's own DHCP turned off, so DC01 is the only DHCP server. The Windows VMs were installed with unattended installation skipped.

```text
> VBoxManage natnetwork list LabNet
Name:         LabNet
Enabled:      Yes
Network:      192.168.50.0/24
Gateway:      192.168.50.1
DHCP Server:  No
```

A snapshot was taken after each tested stage, with the VMs shut down:

```text
DC01      Stage1-Clean > Stage2-AD-DNS-DHCP > Stage3-OUs-Users-Groups > Stage4-Join-GPOs > Stage5-SQL-LabDB > Stage6-Ubuntu-Joined
SQL01     Stage1-Clean > Stage2-AD-DNS-DHCP > Stage3-OUs-Users-Groups > Stage4-Join-GPOs > Stage5-SQL-LabDB
ubuntu01  Stage6-Ubuntu-Joined
```

### 2. Domain controller, DNS and DHCP
DC01 hosts the domain, forwards outside names to 1.1.1.1 and 8.8.8.8, and leases 192.168.50.100-200.
Script: [02-domain-dns-dhcp.ps1](scripts/02-domain-dns-dhcp.ps1)

![Domain services running](images/stage2-domain-services.png)
![SQL01 leased an address from DC01](images/stage2-dhcp-lease.png)

### 3. OUs, users and groups
Script: [03-ous-users-groups.ps1](scripts/03-ous-users-groups.ps1)

![OUs, users and groups](images/stage3-ous-users-groups.png)

### 4. Group Policy
| Policy | Applies to |
|---|---|
| 12-character passwords, lockout after 5 bad attempts for 30 minutes | Whole domain |
| Control Panel blocked | Staff |
| USB storage blocked | Servers |

Script: [04-group-policy.ps1](scripts/04-group-policy.ps1)

![gpresult for sara](images/stage4-sara-gpresult.png)
![Control Panel blocked](images/stage4-sara-control-panel-blocked.png)
![USB storage driver disabled](images/stage4-usb-driver-disabled.png)
![Password and lockout test](images/stage4-password-lockout-test.png)

### 5. SQL Server and backups
`LabDB` uses Windows authentication only. Read access is given to the `db-readers` group. A SQL Agent job makes a full backup every day at 02:00 (while SQL01 is running).
Scripts: [05-create-labdb.sql](scripts/05-create-labdb.sql), [05-backup-restore-test.ps1](scripts/05-backup-restore-test.ps1), [05-daily-backup-job.ps1](scripts/05-daily-backup-job.ps1), [05-reader-access-test.ps1](scripts/05-reader-access-test.ps1)

![LabDB opened in SSMS as lina](images/stage5-ssms-labdb.png)
![Backup, delete, restore](images/stage5-backup-delete-restore.png)
![Daily job succeeded](images/stage5-daily-backup-job.png)
![lina can read but not change data](images/stage5-lina-readonly-test.png)

### 6. Ubuntu in the domain
ubuntu01 joined with `realm join`. Only `it-admins` can sign in and use `sudo`.
Scripts: [06-join-domain.sh](scripts/06-join-domain.sh), [06-check.sh](scripts/06-check.sh)

![Domain checks](images/stage6-domain-checks.png)
![omar allowed, sara refused](images/stage6-omar-allowed-sara-refused.png)

In the last picture sara's password is accepted, then access is denied. That separates authentication (who you are) from authorization (what you may do).

## Test results

| Test | Result |
|---|---|
| SQL01 and ubuntu01 get addresses from DC01 | Pass |
| Internal and internet names resolve, internet works | Pass |
| Staff user signs in to SQL01, Control Panel blocked, `gpresult /r` lists the policy | Pass |
| Short password rejected, account locked after 5 bad attempts | Pass |
| USB storage blocked on SQL01 (tested with a virtual USB disk) | Pass, after a fix |
| `db-readers` member reads data; UPDATE, INSERT and DELETE denied | Pass |
| Deleted rows return after restore: 5 rows, same checksum | Pass, after a fix |
| Daily backup job run | Pass (started by hand once) |
| `it-admins` member signs in to Ubuntu over SSH and uses `sudo` | Pass |
| Non-member refused on Ubuntu | Pass (sara by real sign-in; lina and khaled by PAM access check) |

## Problems solved

**Ubuntu stopped at "Unable to mount root fs on unknown-block(0,0)".**
I first blamed a power cut, but the same error came back after a clean reinstall. From the GRUB console, the new kernel's initrd was 4 MB while the older one was 65 MB. I booted the older kernel and found the `dracut` package half-configured. Finishing its setup and rebuilding the image gave a 63 MB file, and the new kernel boots.
Script: [06-fix-boot-image.sh](scripts/06-fix-boot-image.sh)

![Truncated initrd seen from GRUB](images/stage6-issue-truncated-initrd.png)
![initrd rebuilt](images/stage6-fix-initrd-rebuilt.png)

**The USB policy showed as applied, but an administrator could still initialize the disk.**
The deny settings blocked access to the volume, not the raw disk. Disabling the `USBSTOR` driver in the same GPO closed the gap. "Applied" is not the same as "enforced", so test the effect.

**The first backup failed, but the delete after it still ran.**
A reused pooled connection was left in a broken state after an `EXECUTE AS` test. Only sample rows were lost and they were re-created. The script now opens fresh connections, verifies the backup, and refuses to delete if no verified backup exists.

![The failed first backup](images/stage5-issue-backup-failed.png)

**DHCP authorization failed with RPC error 1722.**
The server had been authorized as `dc.01.lab.internal`. Removing that entry and adding `dc01.lab.internal` fixed it.

**`sssd-nss`, `sssd-pam` and `sssd-pac` sockets failed at startup.**
`realm join` writes a `services` line that conflicts with socket activation. Commenting it out fixed the first two. The AD provider already starts the PAC service, so its socket was disabled.

**Windows VMs opened Windows Recovery after being powered off from the window.**
They now shut down from inside the guest, and a snapshot is taken only after the log shows a clean power-off.

## Limits

- One domain controller and local backups only. A real site needs a second DC and an off-server copy of the backups.
- Windows Server is the evaluation edition and SQL Server is the Developer edition, which is not licensed for production.
- SSMS 20.2.1 is used because version 22 needs 4 GB of RAM.
- The scripts for stages 2 to 4 and `05-create-labdb.sql` collect the commands that were run one by one. They have not been re-run as whole files on a clean lab.
- No passwords are stored in this repository.
