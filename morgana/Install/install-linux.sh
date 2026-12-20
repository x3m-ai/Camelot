#!/usr/bin/env bash
# Morgana Server for Ubuntu - one-line installer (morgana-server_1.1.10+build4-74b06a9a_amd64.deb).
#   curl -fsSL https://raw.githubusercontent.com/x3m-ai/Camelot/main/morgana/Install/install-linux-1.1.10+build4-74b06a9a.sh | sudo bash
# Local package instead of the download: add --bundle /path/to/morgana-server_1.1.10+build4-74b06a9a_amd64.deb
set -euo pipefail
NAME="morgana-server_1.1.10+build4-74b06a9a_amd64.deb"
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
    BUNDLE="$TMP/$NAME"
else
    [ -f "$BUNDLE" ] || { echo "[ERROR] Package not found: $BUNDLE" >&2; exit 1; }
fi
EXPECTED=74b06a9a0a5fd1f206e7b85af0564aa7e375c0067359a2d022ca9349cc38ecfc
ACTUAL=$(sha256sum "$BUNDLE" | cut -d' ' -f1)
[ "$ACTUAL" = "$EXPECTED" ] || { echo "[ERROR] Bundle digest mismatch: $ACTUAL" >&2; exit 1; }
echo "[OK] Bundle digest verified."
apt-get install -y "$BUNDLE"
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
