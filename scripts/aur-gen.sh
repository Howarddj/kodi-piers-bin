#!/usr/bin/env bash
# Runs as root in an archlinux:base-devel container.
# Expects /out to contain kodi-git-r*.pkg.tar.zst and /repo (this repo) mounted.
# Writes /out/aur/PKGBUILD and /out/aur/.SRCINFO for the AUR package kodi-piers-bin.
set -euo pipefail

ghrepo=${GITHUB_REPOSITORY:?}
tag=${RELEASE_TAG:-repo}
pkg=$(ls /out/kodi-git-r*.pkg.tar.zst | head -1)
file=$(basename "$pkg")
info=$(bsdtar -xOf "$pkg" .PKGINFO)

full=$(sed -n 's/^pkgver = //p' <<<"$info")   # e.g. r74857.773772157e6-20261219.1150
pkgver=${full%-*}
pkgrel=${full##*-}
sha=$(sha256sum "$pkg" | cut -d' ' -f1)
url="https://github.com/$ghrepo/releases/download/$tag/$file"

fmt() { while IFS= read -r l; do [[ -n $l ]] && printf '  %q\n' "$l"; done; }
deps=$(sed -n 's/^depend = //p' <<<"$info" | fmt)
opts=$(sed -n 's/^optdepend = //p' <<<"$info" | fmt)

mkdir -p /out/aur
tpl=$(cat /repo/aur/PKGBUILD.in)
tpl=${tpl//@GHREPO@/$ghrepo}
tpl=${tpl//@PKGVER@/$pkgver}
tpl=${tpl//@PKGREL@/$pkgrel}
tpl=${tpl//@FILE@/$file}
tpl=${tpl//@URL@/$url}
tpl=${tpl//@SHA@/$sha}
tpl=${tpl//@DEPENDS@/$deps}
tpl=${tpl//@OPTDEPENDS@/$opts}
printf '%s\n' "$tpl" >/out/aur/PKGBUILD

useradd -m builder
chown -R builder: /out/aur
runuser -u builder -- bash -c 'cd /out/aur && makepkg --printsrcinfo > .SRCINFO'
cat /out/aur/PKGBUILD
