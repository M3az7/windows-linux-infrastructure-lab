#!/bin/bash
# Stage 6: join ubuntu01 to lab.internal and allow only it-admins.
# Run with sudo. The domain password is typed at the prompt and never stored.
set -euo pipefail
DOMAIN=lab.internal
OU="OU=servers,OU=LAB,DC=lab,DC=internal"
GROUP=it-admins

timedatectl set-timezone Asia/Riyadh
hostnamectl set-hostname ubuntu01.$DOMAIN

echo "== DNS: domain controller lookup"
resolvectl query --type=SRV _ldap._tcp.$DOMAIN

echo "== Packages"
export DEBIAN_FRONTEND=noninteractive
apt-get update -q
apt-get install -y -q sssd-ad sssd-tools realmd adcli libnss-sss libpam-sss

echo "== Join (type the LAB Administrator password)"
if realm list | grep -q "^$DOMAIN"; then
  echo "already joined"
else
  realm join --verbose --user=Administrator --computer-ou="$OU" $DOMAIN
fi

echo "== Access: only $GROUP"
realm deny --all
realm permit --groups "$GROUP@$DOMAIN"
pam-auth-update --enable mkhomedir

echo "== sudo: only $GROUP"
tmp=$(mktemp)
echo "%$GROUP@$DOMAIN ALL=(ALL:ALL) ALL" > "$tmp"
visudo -cf "$tmp"
install -m 0440 -o root -g root "$tmp" /etc/sudoers.d/$GROUP
rm -f "$tmp"

# Ubuntu docs: with socket-activated SSSD the explicit services line makes sssd-*.socket fail.
sed -i '/^services/s/^/#/' /etc/sssd/sssd.conf
# The AD provider already starts the PAC responder, so its socket always fails.
systemctl disable sssd-pac.socket
# Left behind when the installer stops early: it blocks service starts during package installs.
if [ -f /usr/sbin/policy-rc.d ]; then mv /usr/sbin/policy-rc.d /root/policy-rc.d.installer; fi
systemctl reset-failed
systemctl stop sssd
systemctl start sssd-nss.socket sssd-pam.socket
systemctl start sssd
echo "JOIN SCRIPT FINISHED"
