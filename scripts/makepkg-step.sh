#!/usr/bin/env bash
# Runs as the unprivileged "builder" user (makepkg refuses to run as root).
set -euo pipefail

cd /build
git clone --depth 1 https://aur.archlinux.org/kodi-git.git pkg
cd pkg

# Optional local tweaks to the AUR PKGBUILD (see customize.sh in the repo root).
if [[ -f /repo/customize.sh ]]; then
  bash /repo/customize.sh
fi

# Fetch sources and let pkgver() compute the version first: makepkg resets pkgrel to 1
# whenever pkgver changes, so pkgrel must be set afterwards.
makepkg --nobuild --nodeps --noprepare --noconfirm --noprogressbar

# Unique pkgrel per build so pacman sees a rebuild of the same Kodi commit as an update.
sed -i "s/^pkgrel=.*/pkgrel=$(date -u +%Y%m%d.%H%M)/" PKGBUILD

makepkg -s --noconfirm --noprogressbar

{
  echo "upstream_sha=$(git -C src/xbmc rev-parse HEAD)"
  echo "built_at=$(date -u +%FT%TZ)"
  echo "packages=$(ls ./*.pkg.tar.zst | tr '\n' ' ')"
} >/build/build-info.txt
cat /build/build-info.txt
