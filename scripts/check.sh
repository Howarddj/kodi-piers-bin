#!/usr/bin/env bash
# Decides whether a rebuild is needed. Writes build=true|false and reason=... to $GITHUB_OUTPUT.
#
# Build when:
#   - forced by hand, or nothing has been published yet
#   - the published package no longer installs / links against current Arch (health check)
#   - it is the weekly slot (Saturday UTC, or any manual run) and Kodi master has new commits
set -euo pipefail

: "${REPO:?}" "${GH_TOKEN:?}"
TAG=${RELEASE_TAG:-repo}
FORCE=${FORCE:-false}
EVENT=${EVENT:-schedule}

out() {
  echo "build=$1" >>"${GITHUB_OUTPUT:-/dev/stdout}"
  echo "reason=$2" >>"${GITHUB_OUTPUT:-/dev/stdout}"
  echo "==> build=$1 ($2)"
}

upstream=$(git ls-remote https://github.com/xbmc/xbmc.git refs/heads/master | cut -f1)
[[ -n $upstream ]] || { echo "could not read upstream xbmc master" >&2; exit 1; }

tmp=$(mktemp -d)
last=""
if gh release download "$TAG" -R "$REPO" -p build-info.txt -D "$tmp" 2>/dev/null; then
  last=$(sed -n 's/^upstream_sha=//p' "$tmp/build-info.txt")
fi

if [[ $FORCE == true ]]; then
  out true "forced by hand"; exit 0
fi
if [[ -z $last ]]; then
  out true "nothing published yet"; exit 0
fi

# Health check: does the published package still install and link on current Arch?
gh release download "$TAG" -R "$REPO" -p 'kodi-git-r*.pkg.tar.zst' -D "$tmp"
if ! docker run --rm -v "$tmp:/pkg:ro" archlinux:base bash -euc '
  pacman -Syu --noconfirm >/dev/null
  pacman -U --noconfirm /pkg/kodi-git-r*.pkg.tar.zst >/dev/null
  missing=0
  for b in /usr/lib/kodi/kodi*; do
    [[ -f $b && -x $b ]] || continue
    if ldd "$b" 2>/dev/null | grep "not found"; then missing=1; fi
  done
  exit $missing
'; then
  out true "published package no longer installs or links on current Arch"; exit 0
fi

if [[ $EVENT != schedule || $(date -u +%u) == 6 ]]; then
  if [[ $upstream != "$last" ]]; then
    out true "Kodi master moved (${last:0:9} -> ${upstream:0:9})"; exit 0
  fi
fi

out false "up to date"
