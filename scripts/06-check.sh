#!/bin/bash
# Stage 6 checks that need no password. Run with sudo. Real sign-ins are tested separately.
D=lab.internal; pass=0; fail=0
ok(){ echo "PASS  $1"; pass=$((pass+1)); }
no(){ echo "FAIL  $1"; fail=$((fail+1)); }
t(){ local n="$1"; shift; if "$@" >/dev/null 2>&1; then ok "$n"; else no "$n"; fi; }
allowed(){ sssctl user-checks "$1@$D" -a acct -s sshd 2>&1 | grep -q "pam_acct_mgmt: Success"; }
denied(){ sssctl user-checks "$1@$D" -a acct -s sshd 2>&1 | grep -q "pam_acct_mgmt: Permission denied"; }
hassudo(){ sudo -l -U "$1@$D" 2>&1 | grep -q "(ALL"; }
nosudo(){ id "$1@$D" >/dev/null 2>&1 && ! hassudo "$1"; }

ip -4 -br addr show scope global; hostname -f; date
t "IP is in the DC01 DHCP range" bash -c "ip -4 -o addr show scope global | grep -Eq '192\.168\.50\.(1[0-9][0-9]|200)/'"
t "DNS server is DC01" bash -c "resolvectl dns | grep -q '192\.168\.50\.10\b'"
t "Resolves dc01.$D" resolvectl query dc01.$D
t "Internet works" curl -sfI -m 15 https://ubuntu.com
t "Joined to $D" bash -c "realm list | grep -q 'configured: kerberos-member'"
t "SSSD is online" bash -c "sssctl domain-status $D | grep -q 'Online status: Online'"
for u in omar lina sara khaled; do t "Domain user $u is visible" id "$u@$D"; done
t "omar (it-admins) is allowed" allowed omar
t "omar has sudo" hassudo omar
for u in lina sara khaled; do t "$u is refused" denied $u; t "$u has no sudo" nosudo $u; done
echo "RESULT: $pass passed, $fail failed"
