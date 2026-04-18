#!/usr/bin/env bash
#
# RPM pre-uninstall scriptlet.
# $1 = 0 on final removal, 1 on upgrade.
#

set -e

SERVICE="webdir-chown-watcher.service"
UPDATE_TIMER="webdir-chown-watcher-update.timer"

# Only stop/disable on actual uninstall, not on upgrade.
if [ "$1" = "0" ]; then
    if [ -d /run/systemd/system ]; then
        systemctl stop "${UPDATE_TIMER}" >/dev/null 2>&1 || true
        systemctl stop "${SERVICE}" >/dev/null 2>&1 || true
        systemctl disable "${UPDATE_TIMER}" >/dev/null 2>&1 || true
        systemctl disable "${SERVICE}" >/dev/null 2>&1 || true
    fi
fi

exit 0
