#!/usr/bin/env bash
set -euo pipefail

while IFS=: read -r _ _ uid _ _ home _; do
  (( uid >= 1000 && uid < 65534 )) || continue
  file=$home/.ssh/authorized_keys
  if [[ -f $file && ! -L $file ]]; then
    awk 'NF && !/^[[:space:]]*#/' "$file"
  fi
done < /etc/passwd

if [[ -f /root/.ssh/authorized_keys ]]; then
  awk 'NF && !/^[[:space:]]*#/' /root/.ssh/authorized_keys
fi
