#!/usr/bin/env bash
#
# Build .deb and .rpm packages for webdir-chown-watcher using fpm.
#
# Usage:
#   scripts/build-packages.sh [VERSION]
#
# If VERSION is omitted, falls back to the content of the VERSION file.
# Output goes to dist/.
#

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "${ROOT}"

VERSION="${1:-}"
if [ -z "${VERSION}" ]; then
    VERSION="$(cat VERSION)"
fi

PKG_NAME="webdir-chown-watcher"
MAINTAINER="rdcstarr <noreply@github.com>"
DESCRIPTION="Auto-restore file ownership in /home/*/web/*/public_html directories."
URL="https://github.com/rdcstarr/webdir-chown-watcher"
LICENSE="MIT"

DIST="${ROOT}/dist"
STAGE="${ROOT}/build/stage"

rm -rf "${DIST}" "${STAGE}"
mkdir -p "${DIST}" "${STAGE}"

# Stage files with their final paths so fpm picks them up from <stage>/.
install -Dm755 src/webdir-chown-watcher        "${STAGE}/usr/local/bin/webdir-chown-watcher"
install -Dm755 src/webdir-chown-watcher-update "${STAGE}/usr/local/bin/webdir-chown-watcher-update"
install -Dm644 systemd/webdir-chown-watcher.service        "${STAGE}/lib/systemd/system/webdir-chown-watcher.service"
install -Dm644 systemd/webdir-chown-watcher-update.service "${STAGE}/lib/systemd/system/webdir-chown-watcher-update.service"
install -Dm644 systemd/webdir-chown-watcher-update.timer   "${STAGE}/lib/systemd/system/webdir-chown-watcher-update.timer"
install -Dm644 packaging/config.default                    "${STAGE}/etc/webdir-chown-watcher/config"

# Replace __VERSION__ placeholder in the daemon script.
sed -i.bak "s/__VERSION__/${VERSION}/" "${STAGE}/usr/local/bin/webdir-chown-watcher"
rm -f "${STAGE}/usr/local/bin/webdir-chown-watcher.bak"

FPM_COMMON=(
    --name "${PKG_NAME}"
    --version "${VERSION}"
    --iteration 1
    --architecture all
    --maintainer "${MAINTAINER}"
    --description "${DESCRIPTION}"
    --url "${URL}"
    --license "${LICENSE}"
    --vendor "rdcstarr"
    --depends bash
    --depends inotify-tools
    --config-files /etc/webdir-chown-watcher/config
    -C "${STAGE}"
    -s dir
)

echo "==> Building .deb (${VERSION})"
fpm "${FPM_COMMON[@]}" \
    -t deb \
    --deb-compression xz \
    --after-install  packaging/postinst \
    --before-remove  packaging/prerm \
    --after-remove   packaging/postrm \
    --package "${DIST}/" \
    .

echo "==> Building .rpm (${VERSION})"
fpm "${FPM_COMMON[@]}" \
    -t rpm \
    --rpm-os linux \
    --rpm-dist el \
    --rpm-autoreqprov \
    --after-install  packaging/rpm-postinstall.sh \
    --before-remove  packaging/rpm-preuninstall.sh \
    --after-remove   packaging/rpm-postuninstall.sh \
    --package "${DIST}/" \
    .

echo
echo "Built packages:"
ls -lh "${DIST}/"
