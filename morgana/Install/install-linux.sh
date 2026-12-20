#!/usr/bin/env bash
# Morgana Server for Ubuntu - one-line installer (morgana-linux-1.1.10.tar.gz).
#   curl -fsSL https://raw.githubusercontent.com/x3m-ai/Camelot/main/morgana/Install/install-linux.sh | sudo bash
# Local bundle instead of the download: add --bundle /path/to/morgana-linux-1.1.10.tar.gz
set -euo pipefail
NAME="morgana-linux-1.1.10.tar.gz"
BASE="https://raw.githubusercontent.com/x3m-ai/Camelot/main/morgana/Install"
BUNDLE=""
while [ $# -gt 0 ]; do
    case "$1" in
        --bundle) BUNDLE=${2:?}; shift 2 ;;
        --port)   PORT=${2:?}; shift 2 ;;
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
if [ -z "$BUNDLE" ]; then
    echo "[INFO] Downloading $NAME ..."
    curl -fsSL "$BASE/$NAME" -o "$TMP/$NAME"
    curl -fsSL "$BASE/$NAME.sha256" -o "$TMP/$NAME.sha256"
    BUNDLE="$TMP/$NAME"
else
    [ -f "$BUNDLE" ] || { echo "[ERROR] Bundle not found: $BUNDLE" >&2; exit 1; }
    echo "75e87f9774821c78cd9fd61630e71da5121267c3c95cca3e68efac1d3ee1fb94  $BUNDLE" > "$TMP/check.sha256"
fi
EXPECTED=75e87f9774821c78cd9fd61630e71da5121267c3c95cca3e68efac1d3ee1fb94
ACTUAL=$(sha256sum "$BUNDLE" | cut -d' ' -f1)
[ "$ACTUAL" = "$EXPECTED" ] || { echo "[ERROR] Bundle digest mismatch: $ACTUAL" >&2; exit 1; }
echo "[OK] Bundle digest verified."
tar -xzf "$BUNDLE" -C "$TMP"
chmod 0755 "$TMP/morgana-server" 2>/dev/null || true
for f in "$TMP"/morgana-agent "$TMP"/morgana-worker "$TMP"/morgana-seed; do
    if [ -f "$f" ]; then chmod 0755 "$f"; fi
done
find "$TMP/deploy" -name '*.sh' -exec chmod 0755 {} + 2>/dev/null || true
PORT_ARG=""
[ -n "${PORT:-}" ] && PORT_ARG="--port $PORT"
bash "$TMP/deploy/linux/install.sh" --source "$TMP" $PORT_ARG
# Updates come from the same public folder, not from a local server.
cat > /usr/local/bin/morgana-update <<'UPD'
#!/usr/bin/env bash
set -euo pipefail
BASE="https://raw.githubusercontent.com/x3m-ai/Camelot/main/morgana/Install"
[ "$(id -u)" -eq 0 ] || { echo "[ERROR] Run as root." >&2; exit 1; }
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
curl -fsSL "$BASE/install-linux.sh?t=$(date +%s)" -o "$TMP/install-linux.sh"
bash "$TMP/install-linux.sh" "$@"
UPD
chmod 0755 /usr/local/bin/morgana-update
echo "[SUCCESS] Open https://<host>:8888/ui/ and change admin/admin."
