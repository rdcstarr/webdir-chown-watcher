# webdir-chown-watcher

Auto-restore file ownership for cPanel/Plesk-style hosting layouts.

A lightweight bash daemon that watches `/home/*/web/*/public_html` and fixes
file ownership whenever a file is created or modified with the wrong owner
(typical when `www-data`/`nobody`/PHP-FPM pool workers write into a domain's
document root).

Distributed as signed `.deb` and `.rpm` packages through a self-hosted
apt/yum repository on GitHub Pages, with automatic updates via a bundled
`systemd` timer.

---

## Install

On any Debian/Ubuntu or RHEL/CentOS/AlmaLinux/Rocky/CloudLinux server:

```bash
curl -fsSL https://rdcstarr.github.io/webdir-chown-watcher/install.sh | sudo bash
```

This:

1. Detects the distribution
2. Adds the signed apt or yum repository
3. Installs `webdir-chown-watcher`
4. Enables and starts `webdir-chown-watcher.service`
5. Enables `webdir-chown-watcher-update.timer` (daily auto-update)

## Verify

```bash
systemctl status webdir-chown-watcher
systemctl list-timers | grep webdir
journalctl -u webdir-chown-watcher -n 20
webdir-chown-watcher --version
```

## Configure

Edit `/etc/webdir-chown-watcher/config`:

```bash
WATCH_BASE="/home"
EVENTS="create,modify,moved_to,attrib"
```

Then `systemctl restart webdir-chown-watcher`.

## Upgrade

Upgrades happen automatically once per day (with a randomized 4-hour delay).
Trigger one manually:

```bash
sudo systemctl start webdir-chown-watcher-update.service
```

Disable auto-updates:

```bash
sudo systemctl disable --now webdir-chown-watcher-update.timer
```

## Uninstall

```bash
# Debian/Ubuntu
sudo apt-get purge webdir-chown-watcher
sudo rm /etc/apt/sources.list.d/webdir-chown-watcher.list
sudo rm /usr/share/keyrings/webdir-chown-watcher.gpg

# RHEL family
sudo dnf remove webdir-chown-watcher  # or: yum remove
sudo rm /etc/yum.repos.d/webdir-chown-watcher.repo
```

---

## Development

### Repo layout

```
src/             daemon + update helper
systemd/         service unit + update service/timer
packaging/       deb and rpm scriptlets
scripts/         build-packages.sh, publish-repo.sh, install.sh
.github/         CI workflows
gpg/public.key   public signing key (committed, consumed by install.sh)
VERSION          current version (bumped on release)
```

### Build packages locally

Requires `fpm` (Ruby gem) and `rpm` (for building RPMs on non-RHEL hosts):

```bash
sudo apt install -y ruby ruby-dev rpm build-essential
sudo gem install fpm
bash scripts/build-packages.sh 1.0.0
ls dist/
```

Install and test the resulting `.deb` in an Ubuntu container:

```bash
docker run --rm -it -v "$PWD/dist:/pkg" ubuntu:22.04 bash
apt update && apt install -y /pkg/webdir-chown-watcher_1.0.0_all.deb
```

### Release flow

1. Bump `VERSION` and update `CHANGELOG.md`
2. Commit and tag: `git tag v1.2.3 && git push --tags`
3. GitHub Actions builds `.deb` and `.rpm`, regenerates repo metadata,
   signs with GPG, and publishes to the `gh-pages` branch
4. GitHub Pages serves the repo at
   `https://rdcstarr.github.io/webdir-chown-watcher`
5. Servers auto-pull the new version within 24 hours

### One-time GPG setup

Generate a signing key (locally, once):

```bash
gpg --batch --full-generate-key <<EOF
%no-protection
Key-Type: RSA
Key-Length: 4096
Name-Real: webdir-chown-watcher
Name-Email: noreply@github.com
Expire-Date: 0
%commit
EOF

gpg --armor --export webdir-chown-watcher > gpg/public.key
gpg --armor --export-secret-keys webdir-chown-watcher > /tmp/private.key
```

Then in GitHub:

- **Settings → Secrets → Actions** → add `GPG_PRIVATE_KEY` with the contents
  of `/tmp/private.key`
- Add `GPG_PASSPHRASE` (empty string if the key has no passphrase)
- **Settings → Pages** → set source to the `gh-pages` branch, `/` (root)

Commit `gpg/public.key` to the repo. Delete `/tmp/private.key` locally.

---

## License

MIT
