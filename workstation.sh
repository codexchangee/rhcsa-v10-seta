#!/bin/bash
# RHCSA Set 1 - workstation orchestrator
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
WORKSTATION_SCRIPT="${SCRIPT_DIR}/workstations.sh"
NODE1_SCRIPT="${SCRIPT_DIR}/servera.sh"
NODE2_SCRIPT="${SCRIPT_DIR}/serverb.sh"

NODE1_HOST="${NODE1_HOST:-servera}"
NODE2_HOST="${NODE2_HOST:-serverb}"
SSH_USER="${SSH_USER:-root}"

run_local() {
  echo "===== Preparing workstation ====="
  bash "$WORKSTATION_SCRIPT"
}

run_remote() {
  local host="$1" script="$2"
  echo "===== Preparing ${host} ====="
  ssh -o StrictHostKeyChecking=no -o ConnectTimeout=10 "${SSH_USER}@${host}" \
    'bash -s' < "$script"
}

for f in "$WORKSTATION_SCRIPT" "$NODE1_SCRIPT" "$NODE2_SCRIPT"; do
  [[ -r "$f" ]] || { echo "Missing script: $f" >&2; exit 1; }
done

run_local
run_remote "$NODE1_HOST" "$NODE1_SCRIPT" || echo "WARNING: ${NODE1_HOST} preparation reported errors."
run_remote "$NODE2_HOST" "$NODE2_SCRIPT" || echo "WARNING: ${NODE2_HOST} preparation reported errors."

echo "RHCSA Set 1 lab preparation commands completed."
