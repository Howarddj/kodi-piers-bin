#!/usr/bin/env bash
# Optional: runs inside the cloned AUR kodi-git directory right before makepkg.
# Edit PKGBUILD here if you want different build options. Examples (uncomment to use):
#
# Build with clang instead of gcc:
#   sed -i 's/^_clangbuild=.*/_clangbuild=1/' PKGBUILD
#
# Use the GLES renderer instead of GL:
#   sed -i 's/^_renderer=.*/_renderer=gles/' PKGBUILD
#
# Apply an upstream pull request (numbers go in the _prs array):
#   sed -i 's/^_prs=.*/_prs=(12345)/' PKGBUILD
#
# Note: the stock PKGBUILD builds with AVX2 enabled, which any recent laptop CPU supports.
:
