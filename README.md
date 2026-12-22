# kodi-nightly: prebuilt Kodi git for Arch Linux

GitHub Actions builds the AUR `kodi-git` package in a clean Arch container and publishes
the result as a pacman repository (on this repo's GitHub Releases). Your machine then
installs and updates Kodi like any other binary package: no 30-minute rebuilds.

(The AUR itself only hosts build recipes, never binaries, so a pacman repo is the way to
get "quick to install and update".)

## When it builds

The workflow runs every day at 03:17 UTC, but only builds when needed:

| Situation | Action |
|---|---|
| Saturday and Kodi `master` has new commits | rebuild |
| Published package no longer installs or links against current Arch (e.g. a library soname bump) | rebuild straight away |
| Nothing published yet, or you run it manually with "force" | rebuild |
| Otherwise | do nothing |

Packages published: `kodi-git`, `kodi-git-eventclients`, `kodi-git-tools-texturepacker`,
`kodi-git-dev` (same names as the AUR package, so it is a drop-in replacement).
Kodi bundles its own FFmpeg, which is why system FFmpeg updates do not break it.

## Install for end users (AUR)

Once the AUR package exists, nobody has to edit any files:

```sh
paru -S kodi-piers-bin
```

It conflicts with `kodi` / `kodi-git`, so pacman asks to remove them and installs the
prebuilt binary (paru just downloads it from GitHub and repackages it, no compiling).
Later builds arrive through a normal `paru -Syu`.

### One-time AUR setup (maintainer)

1. Create an account at https://aur.archlinux.org.
2. `ssh-keygen -t ed25519 -f aur_key -N '' -C kodi-piers-bin-ci`, paste `aur_key.pub` into
   your AUR account (My Account > SSH Public Key).
3. Add the private key (`aur_key`) as the repo secret `AUR_SSH_PRIVATE_KEY`
   (Settings > Secrets and variables > Actions).
4. Run the workflow with **aur_only** ticked. The first push creates the AUR package
   `kodi-piers-bin`; after that every successful build updates it automatically.

The AUR PKGBUILD is generated from each build (`aur/PKGBUILD.in`), with the dependency
list copied from the real package.

## Alternative: direct pacman repo

### Undoing the pacman-repo setup

```sh
curl -fsSLO https://raw.githubusercontent.com/Howarddj/kodi-piers-bin/main/uninstall.sh
chmod +x uninstall.sh
sudo ./uninstall.sh          # remove the [kodi-nightly] repo, keep the installed Kodi
sudo ./uninstall.sh --aur    # once kodi-piers-bin is in the AUR: remove the repo and switch to it
```

`--aur` first checks that the AUR package exists and changes nothing if it doesn't. A backup
of `pacman.conf` is written next to it.

## Setup (once)

1. Create a **public** GitHub repo (public repos get free Actions minutes and anonymous
   downloads), e.g. `Howarddj/kodi-piers-bin`, and push the contents of this folder.
2. Actions tab > "Build Kodi nightly" > Run workflow > tick **force**. The first build takes
   a while (expect roughly 45-90 min on the 4-core runner); later builds reuse a ccache.
3. Add the repo to `/etc/pacman.conf` (at the end is fine):

   ```ini
   [kodi-nightly]
   SigLevel = Optional TrustAll
   Server = https://github.com/Howarddj/kodi-piers-bin/releases/download/repo
   ```

   Change the user/repo name if yours differ.
4. Install / switch over:

   ```sh
   sudo pacman -Syu kodi-git
   ```

From then on, `pacman -Syu` picks up new Kodi builds along with everything else.

### AUR helpers

`yay -Syu --devel` (or `paru --devel`) checks VCS packages against upstream and will rebuild
`kodi-git` locally whenever git is ahead of the published build. Drop `--devel`, or
`--ignore kodi-git` for those runs, and let the repo handle it.

## Optional: signed packages

With `SigLevel = Optional TrustAll` you are trusting GitHub's HTTPS and the repo owner
(you). To get real signatures:

```sh
gpg --batch --passphrase '' --quick-gen-key 'kodi-nightly repo' ed25519 sign never
gpg --list-secret-keys --keyid-format long          # note the fingerprint FPR
gpg --armor --export-secret-keys FPR                # -> repo secret GPG_PRIVATE_KEY
gpg --armor --export FPR > kodi-nightly.pub
sudo pacman-key --add kodi-nightly.pub
sudo pacman-key --lsign-key FPR
```

Add the secret under Settings > Secrets and variables > Actions, force a build, then change
the pacman.conf line to `SigLevel = Required DatabaseOptional`. The key must have no
passphrase; use a dedicated one.

## Customising

`customize.sh` runs against the AUR PKGBUILD just before `makepkg` (clang, GLES renderer,
upstream PRs, etc.; examples inside).

## Things to know

- **Soname breakage:** `makepkg` records soname dependencies (e.g. `libcec.so=7-64`). If Arch
  bumps one, `pacman -Syu` will refuse the update until a matching rebuild is published
  rather than leave you with a broken Kodi. The daily health check triggers that rebuild
  automatically, usually within a day. Run the workflow with "force" to speed it up.
- **AUR breakage:** the build uses the live AUR `kodi-git` PKGBUILD. If its maintainer
  breaks it, the build fails, GitHub emails you, and the last good packages stay published.
- **Scheduled workflows** are disabled by GitHub after 60 days of repo inactivity; the
  workflow re-enables itself on each run (best effort). If it ever stops, re-enable it in
  the Actions tab.
- Only the latest build is kept (older package assets are deleted after each publish).
