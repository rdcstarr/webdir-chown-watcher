#!/usr/bin/env bash
#
# RPM post-uninstall scriptlet.
# $1 = 0 on final removal, 1 on upgrade.
#

set -e

CONFIG_DIR="/etc/webdir-chown-watcher"

if [ -d /run/systemd/system ]; then
    systemctl daemon-reload >/dev/null 2>&1 || true
fi

if [ "$1" = "0" ]; then
    rm -rf "${CONFIG_DIR}"
fi

exit 0
