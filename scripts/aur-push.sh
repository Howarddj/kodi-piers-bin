#!/usr/bin/env bash
# Pushes work/out/aur/{PKGBUILD,.SRCINFO} to the AUR package kodi-piers-bin.
# Skipped unless the AUR_SSH_PRIVATE_KEY secret is set. The first push creates the package.
set -euo pipefail

if [[ -z ${AUR_SSH_PRIVATE_KEY:-} ]]; then
  echo "AUR_SSH_PRIVATE_KEY not set, skipping AUR update"
  exit 0
fi

PKG=${AUR_PACKAGE:-kodi-piers-bin}
install -d -m700 ~/.ssh
printf '%s\n' "$AUR_SSH_PRIVATE_KEY" >~/.ssh/aur
chmod 600 ~/.ssh/aur
export GIT_SSH_COMMAND="ssh -i $HOME/.ssh/aur -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new"

src=$PWD/work/out/aur
work=$(mktemp -d)
git clone "ssh://aur@aur.archlinux.org/$PKG.git" "$work/aur"
cd "$work/aur"
git checkout -B master
cp "$src/PKGBUILD" "$src/.SRCINFO" .
git add PKGBUILD .SRCINFO
if git diff --cached --quiet; then
  echo "AUR already up to date"
  exit 0
fi
ver=$(sed -n 's/^\tpkgver = //p;s/^\tpkgrel = //p' .SRCINFO | paste -sd-)
git -c user.name="github-actions" -c user.email="noreply@github.com" commit -q -m "Update to $ver"
git push origin master
