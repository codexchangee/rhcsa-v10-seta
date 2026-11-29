#!/bin/bash
# RHCSA Set 1 - Node 2 (serverb) preparation
#
# IMPORTANT: Storage device names vary by lab. Set these variables before running
# if your lab uses different devices:
#   SWAP_PARTITION=/dev/sdb1
#   MYVG_PV=/dev/sdb2
#   MYVOL_PV=/dev/sdc1
#
# This script does not repartition disks or wipe existing filesystems.
set -Eeuo pipefail

[[ $EUID -eq 0 ]] || { echo "Run this script as root."; exit 1; }

SWAP_PARTITION="${SWAP_PARTITION:-/dev/sdb1}"
MYVG_PV="${MYVG_PV:-/dev/sdb2}"
MYVOL_PV="${MYVOL_PV:-/dev/sdc1}"

pkg_mgr() { command -v dnf >/dev/null 2>&1 && echo dnf || echo yum; }
PKG="$(pkg_mgr)"
install_pkg() {
  local p
  for p in "$@"; do
    rpm -q "$p" >/dev/null 2>&1 || "$PKG" -y install "$p"
  done
}

echo "[1/6] Setting root password..."
echo 'root:atenorth' | chpasswd

echo "[2/6] Configuring default RHEL 10 repositories..."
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

echo "[3/6] Preparing tuned and Flatpak prerequisites..."
install_pkg tuned flatpak
systemctl enable tuned --now || true
# Do not set the tuned profile: that is an exam task.
id bammbamm >/dev/null 2>&1 || useradd bammbamm
echo 'bammbamm:atenorth' | chpasswd
# Do not add the 'extra' remote or install codium: those are exam tasks.

echo "[4/6] Preparing the existing home logical volume question..."
install_pkg lvm2 xfsprogs dosfstools util-linux
if [[ -b "$MYVG_PV" ]]; then
  if ! pvs "$MYVG_PV" >/dev/null 2>&1; then
    pvcreate "$MYVG_PV"
  fi
  if ! vgs myvg >/dev/null 2>&1; then
    vgcreate myvg "$MYVG_PV"
  elif ! pvs --noheadings -o pv_name | grep -qw "$MYVG_PV"; then
    vgextend myvg "$MYVG_PV"
  fi
  if ! lvs myvg/home >/dev/null 2>&1; then
    lvcreate -L 100M -n home myvg
    mkfs.ext4 -F /dev/myvg/home
  fi
  mkdir -p /home
  if ! findmnt -rn /home >/dev/null 2>&1; then
    mount /dev/myvg/home /home
  fi
  grep -qE '^[[:space:]]*/dev/myvg/home[[:space:]]+/home[[:space:]]' /etc/fstab || \
    echo '/dev/myvg/home /home ext4 defaults 0 0' >> /etc/fstab
else
  echo "WARNING: $MYVG_PV is not present. myvg/home was not prepared."
fi

echo "[5/6] Checking the pre-existing swap partition..."
if [[ -b "$SWAP_PARTITION" ]]; then
  echo "Swap candidate found: $SWAP_PARTITION"
  echo "It is intentionally not formatted or activated; candidate must configure swap."
else
  echo "WARNING: Swap partition $SWAP_PARTITION not found. Set SWAP_PARTITION to the lab's pre-created 250 MB partition."
fi

echo "[6/6] Checking the free PV candidate for myvol..."
if [[ -b "$MYVOL_PV" ]]; then
  if pvs "$MYVOL_PV" >/dev/null 2>&1; then
    echo "$MYVOL_PV is already an LVM PV; ensure it is not assigned to another VG."
  else
    echo "$MYVOL_PV is available as a candidate PV. It is intentionally not initialized."
  fi
else
  echo "WARNING: $MYVOL_PV not found. The lab must provide a separate unused partition/device for myvol."
fi

echo "Node 2 preparation complete."
echo "Storage candidates: swap=$SWAP_PARTITION myvg=$MYVG_PV myvol=$MYVOL_PV"
