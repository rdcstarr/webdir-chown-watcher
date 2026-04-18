# Changelog

All notable changes to this project are documented here.
Format based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/);
this project follows [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [1.0.0]

### Added
- Initial release packaged as `.deb` and `.rpm`.
- `webdir-chown-watcher.service` daemon using `inotifywait`.
- `webdir-chown-watcher-update.timer` for daily auto-updates.
- One-line installer at `install.sh` served from GitHub Pages.
- Signed apt & yum repositories hosted on `gh-pages` branch.
- Configurable via `/etc/webdir-chown-watcher/config`.
