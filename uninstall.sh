#!/usr/bin/env bash
# Undo the direct pacman-repo setup for kodi-piers-bin.
#
#   sudo ./uninstall.sh          remove the [kodi-nightly] repo from /etc/pacman.conf
#   sudo ./uninstall.sh --aur    check the AUR package exists, remove the repo, then install
#                                kodi-piers-bin from the AUR (pacman offers to replace kodi-git)
#
# The installed Kodi is left alone either way. After a plain uninstall it keeps working but no
# longer receives updates until you install kodi-piers-bin (AUR) or another Kodi package.
set -euo pipefail

CONF=${PACMAN_CONF:-/etc/pacman.conf}
REPO=kodi-nightly
AUR_PKG=kodi-piers-bin

case ${1:-} in
  "" | --aur) ;;
  *) sed -n '2,9p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac
want_aur=0
[[ ${1:-} == --aur ]] && want_aur=1

[[ $EUID -eq 0 ]] || exec sudo -E "$0" "$@"

user=${SUDO_USER:-}
helper=""
if ((want_aur)); then
  [[ -n $user && $user != root ]] || { echo "Run this with sudo from your normal user so the AUR helper can build as you." >&2; exit 1; }
  for h in paru yay; do
    command -v "$h" >/dev/null && { helper=$h; break; }
  done
  [[ -n $helper ]] || { echo "No AUR helper (paru or yay) found." >&2; exit 1; }
  echo "==> Checking that $AUR_PKG exists in the AUR"
  if ! sudo -u "$user" "$helper" -Si "$AUR_PKG" >/dev/null 2>&1; then
    echo "$AUR_PKG is not in the AUR yet. Nothing changed; your repo setup is intact." >&2
    exit 1
  fi
fi

if grep -Eq "^\[$REPO\][[:space:]]*$" "$CONF"; then
  backup="$CONF.bak-$REPO-$(date +%Y%m%d%H%M%S)"
  cp -a "$CONF" "$backup"
  echo "==> Backed up $CONF to $backup"
  tmp=$(mktemp)
  # Drop the [kodi-nightly] header and everything up to the next [section] header.
  awk -v repo="$REPO" '
    { l = $0; sub(/[ \t]+$/, "", l) }
    l ~ /^\[.*\]$/ { skip = (l == "[" repo "]") }
    !skip { print }
  ' "$CONF" >"$tmp"
  cat "$tmp" >"$CONF"
  rm -f "$tmp"
  rm -f "/var/lib/pacman/sync/$REPO.db" "/var/lib/pacman/sync/$REPO.files"
  echo "==> Removed [$REPO] from $CONF"
else
  echo "==> [$REPO] is not in $CONF, nothing to remove"
fi

if ((want_aur)); then
  echo "==> Installing $AUR_PKG with $helper"
  exec sudo -u "$user" "$helper" -S "$AUR_PKG"
fi

echo "Done. Installed Kodi keeps working but will not update from here."
echo "When the AUR package is up: sudo ./uninstall.sh --aur, or: paru -S $AUR_PKG"
