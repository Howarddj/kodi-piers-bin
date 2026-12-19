#!/usr/bin/env bash
# Runs as root inside an archlinux:base-devel container.
# Expects: /repo (this repo, read-only), /ccache and /out (writable mounts).
set -euo pipefail

REPO_NAME=${REPO_NAME:-kodi-nightly}

pacman -Syu --noconfirm --needed git sudo ccache

useradd -m builder
echo 'builder ALL=(ALL) NOPASSWD: ALL' >/etc/sudoers.d/builder

# Parallel make + ccache for every makepkg run.
sed -i -e "s/^#\?MAKEFLAGS=.*/MAKEFLAGS=\"-j$(nproc)\"/" -e 's/!ccache/ccache/' /etc/makepkg.conf

mkdir -p /build
chown -R builder: /ccache /build

runuser -u builder -- env \
  HOME=/home/builder CCACHE_DIR=/ccache CCACHE_MAXSIZE=4G \
  bash /repo/scripts/makepkg-step.sh

cd /build/pkg
cp ./*.pkg.tar.zst /out/
cp /build/build-info.txt /out/
cd /out

# Optional signing (only if the GPG_PRIVATE_KEY secret is set; key must have no passphrase).
SIGN=()
if [[ -n ${GPG_PRIVATE_KEY:-} ]]; then
  export GNUPGHOME=/tmp/gnupg
  install -d -m700 "$GNUPGHOME"
  printf '%s\n' "$GPG_PRIVATE_KEY" | gpg --batch --import
  KEY=$(gpg --list-secret-keys --with-colons | awk -F: '/^fpr/{print $10; exit}')
  for f in ./*.pkg.tar.zst; do
    gpg --batch --yes --detach-sign --local-user "$KEY" "$f"
  done
  SIGN=(--sign --key "$KEY")
fi

repo-add "${SIGN[@]}" "$REPO_NAME.db.tar.zst" ./*.pkg.tar.zst

# GitHub release assets cannot be symlinks: turn repo-add's symlinks into real files.
for ext in db files; do
  cp --remove-destination "$REPO_NAME.$ext.tar.zst" "$REPO_NAME.$ext"
  if [[ -e $REPO_NAME.$ext.tar.zst.sig ]]; then
    cp --remove-destination "$REPO_NAME.$ext.tar.zst.sig" "$REPO_NAME.$ext.sig"
  fi
done

ls -lh /out
