#!/bin/bash
# RHCSA Set 1 - workstation/NFS server preparation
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
enable_service() {
  systemctl enable --now "$1" || true
}

echo "[1/5] Installing NFS utilities..."
install_pkg nfs-utils

echo "[2/5] Preparing the remote user's exported home..."
if ! id remoteuser1 >/dev/null 2>&1; then
  useradd -d /ourhome/remoteuser1 -M remoteuser1
fi
echo 'remoteuser1:atenorth' | chpasswd
mkdir -p /ourhome/remoteuser1
chown remoteuser1:remoteuser1 /ourhome/remoteuser1
chmod 700 /ourhome/remoteuser1

echo "[3/5] Configuring the NFS export..."
touch /etc/exports
if ! grep -qE '^[[:space:]]*/ourhome/remoteuser1([[:space:]]|$)' /etc/exports; then
  echo '/ourhome/remoteuser1 172.25.250.0/24(rw,sync,no_subtree_check)' >> /etc/exports
fi

echo "[4/5] Starting NFS services..."
enable_service rpcbind
enable_service nfs-server
exportfs -rav

echo "[5/5] Opening NFS services in firewalld if it is active..."
if systemctl is-active --quiet firewalld; then
  firewall-cmd --permanent --add-service=nfs
  firewall-cmd --permanent --add-service=mountd
  firewall-cmd --permanent --add-service=rpc-bind
  firewall-cmd --reload
fi

echo "Workstation preparation complete. Export:"
exportfs -v | grep -A1 '/ourhome/remoteuser1' || true
