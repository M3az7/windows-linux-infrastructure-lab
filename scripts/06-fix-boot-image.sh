#!/bin/bash
# Repair: the initrd of the newest kernel was truncated during the installer's update step,
# which gave "VFS: Unable to mount root fs on unknown-block(0,0)". Run with sudo.
set -uo pipefail
K=$(ls -1 /boot/vmlinuz-* | sed 's/.*vmlinuz-//' | sort -V | tail -1)
I=/boot/initrd.img-$K
echo "running $(uname -r), newest $K"
echo "before: $(stat -c %s "$I") bytes"
df -h / /boot | tail -2; free -m | sed -n 1,3p
echo "-- unfinished packages:"; dpkg --audit | head -8
echo "-- installer errors:"; grep -rhiE 'initramfs|dracut' /var/log/installer/ /var/log/apt/term.log 2>/dev/null | grep -iE 'error|fail|space|kill|memory' | sort -u | head -8
dpkg --configure -a
update-initramfs -u -k "$K"; rc=$?
sync
size=$(stat -c %s "$I"); n=$(lsinitramfs "$I" 2>/dev/null | wc -l)
mods=$(lsinitramfs "$I" 2>/dev/null | grep -cE 'dm-mod|/lvm$|ahci')
echo "after: $size bytes, $n files, $mods lvm/ahci entries, exit $rc"
if [ $rc -eq 0 ] && [ "$size" -gt 40000000 ] && [ "$n" -gt 500 ]; then update-grub >/dev/null 2>&1; sync; echo "BOOT IMAGE OK"; else echo "BOOT IMAGE STILL BAD"; fi
