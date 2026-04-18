#!/usr/bin/env bash
#
# update.sh — Fully automated release.
#
# Just run it. No arguments needed.
#
#   ./update.sh
#
# What it does:
#   1. stages and commits every pending change (message = random hex, like `push`)
#   2. picks the next version using the 0..9 rollover rule from `release`:
#        patch 0..8  ->  bump patch
#        patch == 9  ->  bump minor, reset patch
#        minor == 9  ->  bump major, reset minor and patch
#      (first run with no tags uses the value already in VERSION)
#   3. writes VERSION, commits the bump, pushes main and the tag atomically
#   4. waits for the release workflow to succeed
#
# Optional overrides (rarely needed):
#   --major / --minor / --patch   force the bump kind
#   --version=X.Y.Z  --v=X.Y.Z    set an explicit version
#   --no-watch                    don't block on CI
#   -h / --help                   show this help
#

set -euo pipefail

cd "$(dirname "$0")"

# ---------- args ----------
INCREMENT="auto"
EXPLICIT=""
WATCH="yes"

for arg in "$@"; do
    case "$arg" in
        --major)            INCREMENT="major" ;;
        --minor)            INCREMENT="minor" ;;
        --patch)            INCREMENT="patch" ;;
        --version=*|--v=*)  EXPLICIT="${arg#*=}"; EXPLICIT="${EXPLICIT#v}" ;;
        --no-watch)         WATCH="no" ;;
        -h|--help)          sed -n '3,28p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *)                  echo "unknown arg: $arg" >&2; exit 1 ;;
    esac
done

die()  { echo "✗ $*" >&2; exit 1; }
info() { echo "▸ $*"; }
ok()   { echo "✓ $*"; }

# ---------- sanity ----------
command -v git >/dev/null || die "git not installed"
command -v gh  >/dev/null || die "gh cli not installed"
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || die "not a git repo"
[ -f VERSION ] || die "VERSION file missing"

BRANCH="$(git rev-parse --abbrev-ref HEAD)"
[ "$BRANCH" = "main" ] || die "must be on main (on: $BRANCH)"

info "fetching origin"
git fetch --tags --quiet origin

if git show-ref --verify --quiet refs/remotes/origin/main && \
   ! git merge-base --is-ancestor origin/main HEAD; then
    die "origin/main has commits you don't — run 'git pull --rebase' first"
fi

# ---------- commit pending changes ----------
if ! git diff --quiet || ! git diff --cached --quiet || \
   [ -n "$(git ls-files --others --exclude-standard)" ]; then
    info "staging changes"
    git add -A
    MSG="$(openssl rand -hex 2 2>/dev/null || printf '%04x' $((RANDOM % 65536)))"
    info "commit: $MSG"
    git commit -m "$MSG" >/dev/null
fi

# ---------- resolve next version ----------
LAST_TAG="$(git tag --list 'v[0-9]*.[0-9]*.[0-9]*' --merged HEAD | sort -V | tail -n1)"

if [ -n "$EXPLICIT" ]; then
    [[ "$EXPLICIT" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "bad --version: $EXPLICIT"
    NEXT="$EXPLICIT"
elif [ -z "$LAST_TAG" ]; then
    # first release ever — use VERSION file as-is
    NEXT="$(tr -d '[:space:]' < VERSION)"
    [[ "$NEXT" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "VERSION ($NEXT) is not semver"
else
    BASE="${LAST_TAG#v}"
    IFS='.' read -r MAJ MIN PAT <<< "$BASE"
    case "$INCREMENT" in
        major) NEXT="$((MAJ + 1)).0.0" ;;
        minor) NEXT="${MAJ}.$((MIN + 1)).0" ;;
        patch) NEXT="${MAJ}.${MIN}.$((PAT + 1))" ;;
        auto)
            if [ "$PAT" -ge 9 ]; then
                PAT=0
                if [ "$MIN" -ge 9 ]; then MIN=0; MAJ=$((MAJ + 1))
                else                       MIN=$((MIN + 1))
                fi
            else
                PAT=$((PAT + 1))
            fi
            NEXT="${MAJ}.${MIN}.${PAT}"
            ;;
    esac
fi

git rev-parse -q --verify "refs/tags/v$NEXT" >/dev/null && \
    die "tag v$NEXT already exists"

info "next version: ${LAST_TAG:-(none)} -> v$NEXT"

# ---------- bump VERSION if needed ----------
CURRENT="$(tr -d '[:space:]' < VERSION)"
if [ "$CURRENT" != "$NEXT" ]; then
    echo "$NEXT" > VERSION
    git add VERSION
    git commit -m "bump version to $NEXT" >/dev/null
fi

# ---------- push main + tag atomically ----------
info "tagging v$NEXT"
git tag -a "v$NEXT" -m "v$NEXT"

info "pushing main + tag"
if ! git push --atomic origin main "v$NEXT"; then
    git tag -d "v$NEXT" >/dev/null 2>&1 || true
    die "push failed — local tag removed"
fi

ok "v$NEXT pushed — CI triggered"

# ---------- watch CI ----------
if [ "$WATCH" = "no" ]; then
    REPO="$(gh repo view --json nameWithOwner -q .nameWithOwner)"
    echo "actions: https://github.com/$REPO/actions"
    exit 0
fi

info "waiting for workflow to start"
RUN_ID=""
for _ in $(seq 1 30); do
    RUN_ID="$(gh run list --limit 5 --json databaseId,displayTitle \
        --jq "[.[] | select(.displayTitle | test(\"v$NEXT\"))] | .[0].databaseId" 2>/dev/null || true)"
    [ -n "$RUN_ID" ] && [ "$RUN_ID" != "null" ] && break
    sleep 2
done

if [ -z "$RUN_ID" ] || [ "$RUN_ID" = "null" ]; then
    RUN_ID="$(gh run list --limit 1 --json databaseId --jq '.[0].databaseId')"
fi

info "watching run #$RUN_ID"
gh run watch "$RUN_ID" --exit-status

ok "release v$NEXT published"
echo
echo "Servers auto-update within 24h. Force update on a server:"
echo "  sudo systemctl start webdir-chown-watcher-update.service"
