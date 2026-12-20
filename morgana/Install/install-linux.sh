#!/usr/bin/env bash
# Morgana Server for Ubuntu - latest release.
#   curl -fsSL <this file> | sudo bash
set -euo pipefail
BASE="https://raw.githubusercontent.com/x3m-ai/Camelot/main/morgana/Install"
PORT_ARG=""
BUNDLE=""
while [ $# -gt 0 ]; do
    case "$1" in
        --from)   BASE=${2:?}; shift 2 ;;
        --port)   PORT_ARG="--port ${2:?}"; shift 2 ;;
        --bundle) BUNDLE=${2:?}; shift 2 ;;
        *) echo "[ERROR] Unknown argument: $1" >&2; exit 1 ;;
    esac
done
[ "$(id -u)" -eq 0 ] || { echo "[ERROR] Run as root: ... | sudo bash" >&2; exit 1; }
[ -d /run/systemd/system ] || { echo "[ERROR] systemd required." >&2; exit 1; }
for cmd in curl sha256sum tar; do
    command -v "$cmd" >/dev/null 2>&1 || {
        echo "[ERROR] Missing prerequisite: $cmd (apt-get install -y curl coreutils tar)" >&2
        exit 1
    }
done
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
if [ -n "$BUNDLE" ]; then
    [ -f "$BUNDLE" ] || { echo "[ERROR] Bundle not found: $BUNDLE" >&2; exit 1; }
    [ -f "$BUNDLE.sha256" ] || { echo "[ERROR] Missing $BUNDLE.sha256" >&2; exit 1; }
    NAME=$(basename "$BUNDLE")
    cp -f "$BUNDLE" "$TMP/$NAME"; cp -f "$BUNDLE.sha256" "$TMP/$NAME.sha256"
else
    NAME=$(curl -fsSL "$BASE/linux-latest?t=$(date +%s)")
    case "$NAME" in morgana-linux-*.tar.gz) ;; *) echo "[ERROR] Bad release pointer: $NAME" >&2; exit 1 ;; esac
    echo "[INFO] Downloading $NAME ..."
    curl -fsSL "$BASE/$NAME" -o "$TMP/$NAME"
    curl -fsSL "$BASE/$NAME.sha256" -o "$TMP/$NAME.sha256"
fi
(cd "$TMP" && sha256sum -c "$NAME.sha256")
# The name carries the digest prefix; a stale pointer must not slip through
# with a rewrite of its own sha file.
ACTUAL=$(sha256sum "$TMP/$NAME" | cut -d' ' -f1)
case "$NAME" in
    *-*[0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f][0-9a-f].tar.gz)
        SUFFIX=$(echo "$NAME" | sed -E 's/.*-([0-9a-f]{8})\.tar\.gz$/\1/')
        [ "${ACTUAL:0:8}" = "$SUFFIX" ] || {
            echo "[ERROR] Digests disagree: name says $SUFFIX, file is ${ACTUAL:0:8}" >&2
            exit 1
        } ;;
esac
tar -xzf "$TMP/$NAME" -C "$TMP"
chmod 0755 "$TMP/morgana-server" 2>/dev/null || true
for f in "$TMP"/morgana-agent "$TMP"/morgana-worker "$TMP"/morgana-seed; do
    if [ -f "$f" ]; then chmod 0755 "$f"; fi
done
find "$TMP/deploy" -name '*.sh' -exec chmod 0755 {} + 2>/dev/null || true
bash "$TMP/deploy/linux/install.sh" --source "$TMP" $PORT_ARG
echo "[SUCCESS] Open https://<host>:8888/ui/ and change admin/admin."
