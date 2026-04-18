#!/usr/bin/env bash
#
# RPM post-install scriptlet.
# $1 = 1 on first install, 2 on upgrade.
#

set -e

SERVICE="webdir-chown-watcher.service"
UPDATE_TIMER="webdir-chown-watcher-update.timer"
CONFIG_DIR="/etc/webdir-chown-watcher"
CONFIG_FILE="${CONFIG_DIR}/config"

if [ ! -d "${CONFIG_DIR}" ]; then
    mkdir -p "${CONFIG_DIR}"
fi

if [ ! -f "${CONFIG_FILE}" ]; then
    cat > "${CONFIG_FILE}" <<'EOF'
# webdir-chown-watcher configuration
# Change values here and restart the service: systemctl restart webdir-chown-watcher

# Root directory scanned for */web/*/public_html paths.
WATCH_BASE="/home"

# inotify events that trigger an ownership check.
EVENTS="create,modify,moved_to,attrib"
EOF
    chmod 644 "${CONFIG_FILE}"
fi

if [ -d /run/systemd/system ]; then
    systemctl daemon-reload || true
    systemctl enable "${SERVICE}" >/dev/null 2>&1 || true
    systemctl enable "${UPDATE_TIMER}" >/dev/null 2>&1 || true
    systemctl restart "${SERVICE}" || true
    systemctl restart "${UPDATE_TIMER}" || true
fi

exit 0
