#!/usr/bin/env bash
#
# Publish newly built packages into a gh-pages worktree, regenerate apt & yum
# repository metadata, and sign everything with the imported GPG key.
#
# Environment:
#   GPG_KEY_ID      — the key used to sign (defaults to webdir-chown-watcher)
#   PAGES_DIR       — path to the gh-pages worktree (required)
#   DIST_DIR        — path to built packages (default: dist/)
#   SITE_URL        — canonical URL of the hosted repo (for index.html)
#

set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "${ROOT}"

: "${PAGES_DIR:?PAGES_DIR is required}"
DIST_DIR="${DIST_DIR:-${ROOT}/dist}"
GPG_KEY_ID="${GPG_KEY_ID:-webdir-chown-watcher}"
SITE_URL="${SITE_URL:-https://rdcstarr.github.io/webdir-chown-watcher}"

PAGES="$(cd "${PAGES_DIR}" && pwd)"

command -v apt-ftparchive >/dev/null || { echo "apt-ftparchive missing"; exit 1; }
command -v createrepo_c   >/dev/null || { echo "createrepo_c missing";   exit 1; }
command -v gpg            >/dev/null || { echo "gpg missing";             exit 1; }
command -v rpm            >/dev/null || { echo "rpm missing";             exit 1; }

echo "==> Publishing into ${PAGES}"

# ---------- APT repo ----------
APT_ROOT="${PAGES}/deb"
POOL="${APT_ROOT}/pool/main/w/webdir-chown-watcher"
DIST_STABLE="${APT_ROOT}/dists/stable"
BINARY_ALL="${DIST_STABLE}/main/binary-all"

mkdir -p "${POOL}" "${BINARY_ALL}"
cp -f "${DIST_DIR}"/*.deb "${POOL}/"

# Packages + Packages.gz
(cd "${APT_ROOT}" && apt-ftparchive packages pool/) > "${BINARY_ALL}/Packages"
gzip -9fk "${BINARY_ALL}/Packages"

# Release file (with sensible fields for apt clients)
cat > "${APT_ROOT}/apt-release.conf" <<EOF
APT::FTPArchive::Release::Origin "webdir-chown-watcher";
APT::FTPArchive::Release::Label "webdir-chown-watcher";
APT::FTPArchive::Release::Suite "stable";
APT::FTPArchive::Release::Codename "stable";
APT::FTPArchive::Release::Architectures "all";
APT::FTPArchive::Release::Components "main";
APT::FTPArchive::Release::Description "webdir-chown-watcher apt repository";
EOF

(cd "${APT_ROOT}" && apt-ftparchive -c apt-release.conf release dists/stable) > "${DIST_STABLE}/Release"
rm -f "${APT_ROOT}/apt-release.conf"

# Clearsigned InRelease + detached Release.gpg
rm -f "${DIST_STABLE}/InRelease" "${DIST_STABLE}/Release.gpg"
gpg --batch --yes --default-key "${GPG_KEY_ID}" \
    --clearsign -o "${DIST_STABLE}/InRelease" "${DIST_STABLE}/Release"
gpg --batch --yes --default-key "${GPG_KEY_ID}" \
    -abs -o "${DIST_STABLE}/Release.gpg" "${DIST_STABLE}/Release"

# ---------- YUM repo ----------
YUM_ROOT="${PAGES}/rpm"
YUM_PKGS="${YUM_ROOT}/Packages"

mkdir -p "${YUM_PKGS}"
cp -f "${DIST_DIR}"/*.rpm "${YUM_PKGS}/"

# Sign each RPM. Requires ~/.rpmmacros with %_gpg_name set.
for rpmfile in "${YUM_PKGS}"/*.rpm; do
    rpm --addsign "${rpmfile}"
done

createrepo_c --update "${YUM_ROOT}"

# Detached signature of repomd.xml
rm -f "${YUM_ROOT}/repodata/repomd.xml.asc"
gpg --batch --yes --default-key "${GPG_KEY_ID}" \
    --detach-sign --armor \
    -o "${YUM_ROOT}/repodata/repomd.xml.asc" \
    "${YUM_ROOT}/repodata/repomd.xml"

# ---------- Root landing files ----------
cp -f scripts/install.sh "${PAGES}/install.sh"
cp -f gpg/public.key     "${PAGES}/gpg"

cat > "${PAGES}/index.html" <<EOF
<!doctype html>
<html lang="en">
<meta charset="utf-8">
<title>webdir-chown-watcher</title>
<style>
body { font-family: system-ui, sans-serif; max-width: 720px; margin: 3em auto; padding: 0 1em; color: #222 }
code, pre { background: #f4f4f4; padding: 0.2em 0.4em; border-radius: 4px; font-size: 0.95em }
pre { padding: 1em; overflow-x: auto }
</style>
<h1>webdir-chown-watcher</h1>
<p>Auto-restore file ownership for cPanel/Plesk-style hosting layouts.</p>
<h2>Install</h2>
<pre>curl -fsSL ${SITE_URL}/install.sh | sudo bash</pre>
<p>Sources: <a href="https://github.com/rdcstarr/webdir-chown-watcher">github.com/rdcstarr/webdir-chown-watcher</a></p>
EOF

echo "==> Done."
