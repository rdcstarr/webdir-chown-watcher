#!/usr/bin/env bash
#
# RPM post-install scriptlet.
# $1 = 1 on first install, 2 on upgrade.
#

set -e

SERVICE="webdir-chown-watcher.service"
UPDATE_TIMER="webdir-chown-watcher-update.timer"

if [ -d /run/systemd/system ]; then
    systemctl daemon-reload || true
    systemctl enable "${SERVICE}" >/dev/null 2>&1 || true
    systemctl enable "${UPDATE_TIMER}" >/dev/null 2>&1 || true
    systemctl restart "${SERVICE}" || true
    systemctl restart "${UPDATE_TIMER}" || true
fi

exit 0
