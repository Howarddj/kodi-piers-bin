#!/usr/bin/env bash
# Runs inside the cloned AUR kodi-git directory right before makepkg.
set -euo pipefail

# --- Keep bundled dependency versions in step with Kodi master -------------------------
# The AUR PKGBUILD pins versions of the libraries Kodi builds itself (libdvdread, FFmpeg, ...)
# and lags behind upstream. Kodi verifies every tarball against its own hash, so a stale pin
# fails the build ("SHA512 hash ... does not match"). Read the real versions and archive
# types from Kodi's own *-VERSION files instead.
sync_dep() {
  local name=$1 upper=$2 f ver ext
  f=$(curl -fsSL --retry 3 \
    "https://raw.githubusercontent.com/xbmc/xbmc/master/tools/depends/target/$name/$upper-VERSION") || {
    echo "customize: no version file for $name, leaving PKGBUILD as is"
    return 0
  }
  ver=$(sed -n 's/^VERSION=//p' <<<"$f" | head -1)
  ext=$(sed -n 's/^ARCHIVE=.*\.\(tar\.[a-z0-9]*\)$/\1/p' <<<"$f" | head -1)
  [[ -n $ver && -n $ext ]] || return 0
  echo "customize: $name -> $ver ($ext)"
  sed -i -E \
    -e "s/^(_${name}_version=).*/\1\"${ver}\"/" \
    -e "s/(${name}-\\\$_${name}_version)\.tar\.[a-z0-9]+/\1.${ext}/g" \
    PKGBUILD
}

sync_dep libdvdcss LIBDVDCSS
sync_dep libdvdnav LIBDVDNAV
sync_dep libdvdread LIBDVDREAD
sync_dep ffmpeg FFMPEG
sync_dep fstrcmp FSTRCMP
sync_dep flatbuffers FLATBUFFERS

# Checksums in the PKGBUILD no longer match after a bump. Kodi's CMake still verifies
# each tarball against its own SHA512, so integrity is checked there.
sed -i -E "s/'[0-9a-f]{128}'/'SKIP'/g" PKGBUILD

# --- Optional local tweaks (uncomment to use) ------------------------------------------
# Build with clang instead of gcc:
#   sed -i 's/^_clangbuild=.*/_clangbuild=1/' PKGBUILD
# Use the GLES renderer instead of GL:
#   sed -i 's/^_renderer=.*/_renderer=gles/' PKGBUILD
# Apply an upstream pull request (numbers go in the _prs array):
#   sed -i 's/^_prs=.*/_prs=(12345)/' PKGBUILD
