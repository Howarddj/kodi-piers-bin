#!/usr/bin/env bash
# Uploads the new packages and repo database to the "repo" release, then removes old packages.
# Order matters: packages first, database second, deletions last, so pacman never sees a
# database that points at a file that is not there yet.
set -euo pipefail

: "${GH_TOKEN:?}"
TAG=${RELEASE_TAG:-repo}
NAME=${REPO_NAME:-kodi-nightly}
GHREPO=${GITHUB_REPOSITORY:?}

cd work/out
shopt -s nullglob

gh release view "$TAG" -R "$GHREPO" >/dev/null 2>&1 ||
  gh release create "$TAG" -R "$GHREPO" --latest=false \
    --title "Package repository" \
    --notes "Binary pacman repository for Kodi nightly builds. Not meant to be downloaded by hand - see the README for the pacman.conf entry."

pkgs=(*.pkg.tar.zst *.pkg.tar.zst.sig)
gh release upload "$TAG" -R "$GHREPO" --clobber "${pkgs[@]}"

meta=("$NAME".db "$NAME".files "$NAME".db.sig "$NAME".files.sig build-info.txt)
# .sig files only exist when signing is enabled
existing=()
for f in "${meta[@]}"; do [[ -e $f ]] && existing+=("$f"); done
meta=("${existing[@]}")
gh release upload "$TAG" -R "$GHREPO" --clobber "${meta[@]}"

# Drop package assets from previous builds.
gh release view "$TAG" -R "$GHREPO" --json assets --jq '.assets[].name' | while read -r asset; do
  case $asset in
    *.pkg.tar.zst | *.pkg.tar.zst.sig)
      if [[ " ${pkgs[*]} " != *" $asset "* ]]; then
        echo "removing old asset $asset"
        gh release delete-asset "$TAG" "$asset" -R "$GHREPO" -y
      fi
      ;;
  esac
done
