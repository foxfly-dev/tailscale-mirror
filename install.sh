#!/usr/bin/env bash
set -euo pipefail

REPO="${REPO:-foxfly-dev/tailscale-mirror}"
VERSION="${VERSION:-}"
GH_PROXY="${GH_PROXY:-}"

MODE="install"
DOWNLOAD_DIR=""

usage() {
  cat <<'EOF'
Usage:
  install.sh                    Install or upgrade Tailscale (x86_64/amd64, requires root)
  install.sh --uninstall        Stop tailscaled and remove installed binaries and unit
  install.sh --download-only DIR
                                Download and extract tarball into DIR without installing
  install.sh -h | --help        Show this help message

Environment variables:
  REPO      GitHub repo (default: foxfly-dev/tailscale-mirror)
  VERSION   Specific version to install, e.g. 1.104.7 (default: latest)
  GH_PROXY  Optional URL prefix for GitHub downloads, e.g. https://ghproxy.example/
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --uninstall)
      MODE="uninstall"
      shift
      ;;
    --download-only)
      if [ $# -lt 2 ] || [ -z "${2:-}" ]; then
        echo "Error: --download-only requires a target directory" >&2
        exit 1
      fi
      MODE="download"
      DOWNLOAD_DIR="$2"
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

download_file() {
  local url="$1"
  local dest="$2"
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL -o "$dest" "$url"
  elif command -v wget >/dev/null 2>&1; then
    wget -qO "$dest" "$url"
  else
    echo "Error: neither curl nor wget is available" >&2
    exit 1
  fi
}

if [ "$MODE" = "uninstall" ]; then
  if [ "$(id -u)" -ne 0 ]; then
    echo "Error: --uninstall must be run as root" >&2
    exit 1
  fi
  if command -v systemctl >/dev/null 2>&1; then
    systemctl disable --now tailscaled 2>/dev/null || true
    rm -f /etc/systemd/system/tailscaled.service
    systemctl daemon-reload 2>/dev/null || true
  fi
  rm -f /usr/bin/tailscale /usr/sbin/tailscaled
  echo "Tailscale uninstalled. State directory /var/lib/tailscale was preserved."
  exit 0
fi

if [ "$MODE" = "install" ]; then
  if [ "$(id -u)" -ne 0 ]; then
    echo "Error: installation must be run as root (use sudo)" >&2
    exit 1
  fi
  ARCH="$(uname -m)"
  case "$ARCH" in
    x86_64|amd64) ;;
    *)
      echo "Error: unsupported architecture '$ARCH' (this installer is for x86_64/amd64 only)" >&2
      exit 1
      ;;
  esac
fi

if [ -n "$GH_PROXY" ] && [[ "$GH_PROXY" != */ ]]; then
  GH_PROXY="${GH_PROXY}/"
fi

if [ -n "$VERSION" ]; then
  VERSION="${VERSION#v}"
  TARBALL_NAME="tailscale_${VERSION}_amd64.tgz"
  DOWNLOAD_URL="${GH_PROXY}https://github.com/${REPO}/releases/download/v${VERSION}/${TARBALL_NAME}"
else
  TARBALL_NAME="tailscale_amd64.tgz"
  DOWNLOAD_URL="${GH_PROXY}https://github.com/${REPO}/releases/latest/download/${TARBALL_NAME}"
fi

TMP_DIR="$(mktemp -d)"
cleanup() {
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT

echo "Downloading ${DOWNLOAD_URL} ..."
download_file "$DOWNLOAD_URL" "${TMP_DIR}/${TARBALL_NAME}"

if [ "$MODE" = "download" ]; then
  mkdir -p "$DOWNLOAD_DIR"
  tar -xzf "${TMP_DIR}/${TARBALL_NAME}" -C "$DOWNLOAD_DIR"
  echo "Extracted Tailscale package to ${DOWNLOAD_DIR}"
  exit 0
fi

tar -xzf "${TMP_DIR}/${TARBALL_NAME}" -C "$TMP_DIR"
SRC_DIR="$(find "$TMP_DIR" -maxdepth 1 -mindepth 1 -type d -name 'tailscale_*_amd64' | head -n 1)"
if [ -z "$SRC_DIR" ] || [ ! -x "${SRC_DIR}/tailscale" ] || [ ! -x "${SRC_DIR}/tailscaled" ]; then
  echo "Error: invalid Tailscale tarball contents" >&2
  exit 1
fi

install -d /usr/bin /usr/sbin /var/lib/tailscale /etc/default /etc/systemd/system
install -m 0755 "${SRC_DIR}/tailscale" /usr/bin/tailscale
install -m 0755 "${SRC_DIR}/tailscaled" /usr/sbin/tailscaled

if [ -f "${SRC_DIR}/systemd/tailscaled.service" ]; then
  install -m 0644 "${SRC_DIR}/systemd/tailscaled.service" /etc/systemd/system/tailscaled.service
fi
if [ ! -f /etc/default/tailscaled ] && [ -f "${SRC_DIR}/systemd/tailscaled.defaults" ]; then
  install -m 0644 "${SRC_DIR}/systemd/tailscaled.defaults" /etc/default/tailscaled
fi

if command -v systemctl >/dev/null 2>&1 && [ -d /run/systemd/system ]; then
  systemctl daemon-reload
  systemctl enable --now tailscaled
else
  echo "systemd not detected. You can start tailscaled manually with:"
  echo "  tailscaled --state=/var/lib/tailscale/tailscaled.state &"
fi

echo "Installed Tailscale version:"
/usr/bin/tailscale version
echo ""
echo "Next step: run 'tailscale up' to authenticate and join your tailnet."
