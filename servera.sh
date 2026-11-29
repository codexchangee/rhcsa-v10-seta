#!/bin/bash
# RHCSA Set 1 - Node 1 (servera) preparation
set -Eeuo pipefail

[[ $EUID -eq 0 ]] || { echo "Run this script as root."; exit 1; }

pkg_mgr() { command -v dnf >/dev/null 2>&1 && echo dnf || echo yum; }
PKG="$(pkg_mgr)"
install_pkg() {
  local p
  for p in "$@"; do
    rpm -q "$p" >/dev/null 2>&1 || "$PKG" -y install "$p"
  done
}
enable_service() { systemctl enable --now "$1" || true; }

echo "[1/8] Setting hostname..."
hostnamectl set-hostname primary.net1.example.com

echo "[2/8] Configuring static IPv4 settings..."
if command -v nmcli >/dev/null 2>&1; then
  CON="$(nmcli -t -f NAME,DEVICE connection show --active | awk -F: '$2!="" && $2!="lo"{print $1; exit}')"
  if [[ -n "${CON:-}" ]]; then
    nmcli connection modify "$CON" \
      ipv4.method manual \
      ipv4.addresses 172.25.250.11/24 \
      ipv4.gateway 172.25.250.254 \
      ipv4.dns 172.25.250.220 \
      connection.autoconnect yes
    nmcli connection up "$CON" || echo "WARNING: Could not reactivate connection $CON."
  else
    echo "WARNING: No active NetworkManager connection found; set the IP manually."
  fi
else
  echo "WARNING: nmcli unavailable; set the IP manually."
fi

echo "[3/8] Configuring default RHEL 10 repositories..."
mkdir -p /etc/yum.repos.d
cat > /etc/yum.repos.d/rhcsa-set1.repo <<'EOF'
[BaseOS]
name=RHEL 10 BaseOS - RHCSA Set 1
baseurl=http://content.example.com/rhel10.0/x86_64/dvd/BaseOS
enabled=1
gpgcheck=0

[AppStream]
name=RHEL 10 AppStream - RHCSA Set 1
baseurl=http://content.example.com/rhel10.0/x86_64/dvd/AppStream
enabled=1
gpgcheck=0
EOF
"$PKG" clean all || true
"$PKG" makecache || echo "WARNING: Repository metadata could not be downloaded."

echo "[4/8] Preparing the HTTP/SELinux troubleshooting question..."
install_pkg httpd policycoreutils-python-utils curl
mkdir -p /var/www/html
printf 'RHCSA Set 1 - file1\n' > /var/www/html/file1
printf 'RHCSA Set 1 - file2\n' > /var/www/html/file2
printf 'RHCSA Set 1 - file3\n' > /var/www/html/file3
# Deliberately leave Apache on its default port and make file1's SELinux label incorrect.
sed -i '/^[[:space:]]*Listen[[:space:]]/d' /etc/httpd/conf/httpd.conf
sed -i '1i Listen 80' /etc/httpd/conf/httpd.conf
restorecon -RFv /var/www/html || true
chcon -t user_home_t /var/www/html/file1 || true
setenforce 1 2>/dev/null || true
enable_service httpd
if systemctl is-active --quiet firewalld; then
  firewall-cmd --permanent --remove-port=82/tcp >/dev/null 2>&1 || true
  firewall-cmd --permanent --remove-service=http >/dev/null 2>&1 || true
  firewall-cmd --reload || true
fi

echo "[5/8] Preparing Simone-owned files for the find question..."
id simone >/dev/null 2>&1 || useradd simone
mkdir -p /home/simone
for f in notes.txt report.txt practice.txt; do
  printf 'RHCSA Set 1 practice file: %s\n' "$f" > "/home/simone/$f"
done
chown -R simone:simone /home/simone

echo "[6/8] Preparing NTP and autofs packages without configuring the exam tasks..."
install_pkg chrony autofs nfs-utils

echo "[7/8] Preparing dictionary and utility packages..."
install_pkg words || true
if [[ ! -f /usr/share/dict/words ]]; then
  echo "WARNING: /usr/share/dict/words was not provided by the installed packages."
fi

echo "[8/8] Preparing the logger exercise directory..."
mkdir -p /var/tmp/ex200
printf 'RHCSA Set 1 logger exercise seed\n' > /var/tmp/ex200/ex200.log
mkdir -p /root/lookup_directory
# timer.repo URL/package source was not present in the question paper, so no repo is fabricated.

echo "Node 1 preparation complete."
echo "Verify networking: ip -4 address; hostnamectl"
