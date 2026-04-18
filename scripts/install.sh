#!/usr/bin/env bash
#
# One-liner installer for webdir-chown-watcher.
#
#   curl -fsSL https://rdcstarr.github.io/webdir-chown-watcher/install.sh | sudo bash
#
# Detects the Linux distribution, configures the apt/yum repository backed by
# GitHub Pages, and installs the package. Auto-updates are enabled out of the
# box via the bundled systemd timer.
#

set -euo pipefail

REPO_URL="https://rdcstarr.github.io/webdir-chown-watcher"
GPG_URL="${REPO_URL}/gpg"
PKG_NAME="webdir-chown-watcher"

die() { echo "Error: $*" >&2; exit 1; }
info() { echo "==> $*"; }

[ "$(id -u)" -eq 0 ] || die "this installer must be run as root (try: sudo bash)"
[ -r /etc/os-release ] || die "/etc/os-release is missing; cannot detect distribution"

# shellcheck source=/dev/null
. /etc/os-release

ID_LIKE="${ID_LIKE:-}"
DIST_ID="${ID:-unknown}"

case "${DIST_ID}" in
    debian|ubuntu) FAMILY="debian" ;;
    rhel|centos|almalinux|rocky|cloudlinux|fedora|amzn|ol) FAMILY="rhel" ;;
    *)
        case " ${ID_LIKE} " in
            *" debian "*|*" ubuntu "*)          FAMILY="debian" ;;
            *" rhel "*|*" fedora "*|*" centos "*) FAMILY="rhel"   ;;
            *) die "unsupported distribution: ${DIST_ID} (ID_LIKE=${ID_LIKE})" ;;
        esac
        ;;
esac

info "detected ${FAMILY} family (${DIST_ID} ${VERSION_ID:-})"

if [ "${FAMILY}" = "debian" ]; then
    export DEBIAN_FRONTEND=noninteractive
    info "installing prerequisites"
    apt-get update -q
    apt-get install -y curl gnupg ca-certificates

    info "adding GPG key"
    install -d -m 0755 /usr/share/keyrings
    curl -fsSL "${GPG_URL}" | gpg --dearmor --yes \
        -o /usr/share/keyrings/webdir-chown-watcher.gpg

    info "adding apt source"
    echo "deb [arch=all signed-by=/usr/share/keyrings/webdir-chown-watcher.gpg] ${REPO_URL}/deb stable main" \
        > /etc/apt/sources.list.d/webdir-chown-watcher.list

    info "installing ${PKG_NAME}"
    apt-get update -q
    apt-get install -y "${PKG_NAME}"
else
    info "installing prerequisites"
    if command -v dnf >/dev/null 2>&1; then
        PM=dnf
    else
        PM=yum
    fi
    "${PM}" install -y curl ca-certificates || true

    info "adding yum repository"
    cat > /etc/yum.repos.d/webdir-chown-watcher.repo <<EOF
[webdir-chown-watcher]
name=webdir-chown-watcher
baseurl=${REPO_URL}/rpm
enabled=1
gpgcheck=1
repo_gpgcheck=1
gpgkey=${GPG_URL}
EOF

    info "importing GPG key"
    rpm --import "${GPG_URL}"

    info "installing ${PKG_NAME}"
    "${PM}" install -y "${PKG_NAME}"
fi

info "installation complete"
systemctl --no-pager status webdir-chown-watcher.service || true
echo
echo "Auto-updates are enabled via webdir-chown-watcher-update.timer"
echo "Disable with: systemctl disable --now webdir-chown-watcher-update.timer"
