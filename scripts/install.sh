#!/bin/sh
# SPDX-License-Identifier: BSD-3-Clause
# Copyright (c) 2026 The H Project Contributors
#
# Install hlnnt on Linux, FreeBSD, and macOS.
#
# Remote usage:
#   curl -fsSL https://raw.githubusercontent.com/hlangdev/hlnnt/main/scripts/install.sh | sh
# Local checkout usage:
#   ./scripts/install.sh --local [--system] [--prefix DIR]

set -eu

REPO="${HLNNT_REPO:-hlangdev/hlnnt}"
VERSION="${HLNNT_VERSION:-latest}"
USER_MODE=1
LOCAL_MODE=0
FROM_SOURCE=0
PREFIX_SET=0
PREFIX="${HOME}/.local"

UNAME_S="$(uname -s | tr '[:upper:]' '[:lower:]')"
case "$UNAME_S" in
  linux) OS="linux" ;;
  freebsd) OS="freebsd" ;;
  darwin) OS="macos" ;;
  *)
    echo "hlnnt install: unsupported operating system '$UNAME_S'" >&2
    exit 1
    ;;
esac

UNAME_M="$(uname -m)"
case "$UNAME_M" in
  x86_64|amd64) ARCH="x86_64" ;;
  aarch64|arm64) ARCH="aarch64" ;;
  *)
    echo "hlnnt install: unsupported architecture '$UNAME_M'" >&2
    exit 1
    ;;
esac

if [ "$OS" = "macos" ] && [ "$ARCH" = "aarch64" ]; then
  TARGET="macos-arm64"
else
  TARGET="${OS}-${ARCH}"
fi

while [ $# -gt 0 ]; do
  case "$1" in
    --user)
      USER_MODE=1
      if [ "$PREFIX_SET" -eq 0 ]; then
        PREFIX="${HOME}/.local"
      fi
      ;;
    --system)
      USER_MODE=0
      if [ "$PREFIX_SET" -eq 0 ]; then
        PREFIX="/usr/local"
      fi
      ;;
    --prefix)
      shift
      PREFIX="$1"
      PREFIX_SET=1
      ;;
    --prefix=*)
      PREFIX="${1#--prefix=}"
      PREFIX_SET=1
      ;;
    --version)
      shift
      VERSION="$1"
      ;;
    --version=*)
      VERSION="${1#--version=}"
      ;;
    --local)
      LOCAL_MODE=1
      FROM_SOURCE=1
      ;;
    --from-source)
      FROM_SOURCE=1
      ;;
    -h|--help)
      echo "Usage: install.sh [--user | --system] [--prefix DIR] [--version TAG] [--from-source] [--local]"
      exit 0
      ;;
    *)
      echo "hlnnt install: unknown option '$1'" >&2
      exit 1
      ;;
  esac
  shift
done

BIN_DIR="${PREFIX}/bin"
SUDO=""
if [ "$USER_MODE" -eq 0 ] && [ "$(id -u)" -ne 0 ]; then
  if command -v sudo >/dev/null 2>&1; then
    SUDO="sudo"
  elif command -v doas >/dev/null 2>&1; then
    SUDO="doas"
  else
    echo "hlnnt install: system install requires root, sudo, or doas; use --user or --prefix" >&2
    exit 1
  fi
fi

TMPDIR_WORK="$(mktemp -d 2>/dev/null || mktemp -d -t hlnnt-install)"
cleanup() {
  rm -rf "$TMPDIR_WORK"
}
trap cleanup EXIT INT TERM

sha256_file() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{print $1}'
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$1" | awk '{print $1}'
  elif command -v sha256 >/dev/null 2>&1; then
    sha256 -q "$1"
  else
    echo ""
  fi
}

download_file() {
  url="$1"
  out="$2"
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL "$url" -o "$out"
  elif command -v fetch >/dev/null 2>&1; then
    fetch -q -o "$out" "$url"
  elif command -v wget >/dev/null 2>&1; then
    wget -q -O "$out" "$url"
  else
    echo "hlnnt install: curl, fetch, or wget is required" >&2
    return 1
  fi
}

install_binary() {
  src_bin="$1"
  $SUDO mkdir -p "$BIN_DIR"
  $SUDO cp "$src_bin" "${BIN_DIR}/hlnnt.new"
  $SUDO chmod 755 "${BIN_DIR}/hlnnt.new"
  $SUDO mv -f "${BIN_DIR}/hlnnt.new" "${BIN_DIR}/hlnnt"
}

resolve_release_tag() {
  if [ "$VERSION" != "latest" ]; then
    case "$VERSION" in
      v*) echo "$VERSION" ;;
      *) echo "v${VERSION}" ;;
    esac
    return 0
  fi
  api_json="${TMPDIR_WORK}/release.json"
  if download_file "https://api.github.com/repos/${REPO}/releases/latest" "$api_json" 2>/dev/null; then
    tag="$(sed -n 's/.*"tag_name"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$api_json" | head -n 1)"
    if [ -n "$tag" ]; then
      echo "$tag"
      return 0
    fi
  fi
  echo ""
}

try_prebuilt() {
  tag="$(resolve_release_tag)"
  if [ -z "$tag" ]; then
    return 1
  fi
  ver="${tag#v}"
  archive="hlnnt-${ver}-${TARGET}.tar.gz"
  base_url="https://github.com/${REPO}/releases/download/${tag}"
  tar_path="${TMPDIR_WORK}/${archive}"
  sums_path="${TMPDIR_WORK}/SHA256SUMS.txt"

  echo "Downloading ${archive} (${tag})..."
  if ! download_file "${base_url}/${archive}" "$tar_path" 2>/dev/null; then
    return 1
  fi

  if download_file "${base_url}/SHA256SUMS.txt" "$sums_path" 2>/dev/null; then
    expected="$(awk -v f="$archive" '$2 == f || $2 == ("*" f) {print $1; exit}' "$sums_path")"
    actual="$(sha256_file "$tar_path")"
    if [ -n "$expected" ] && [ -n "$actual" ]; then
      if [ "$expected" != "$actual" ]; then
        echo "hlnnt install: SHA-256 mismatch for ${archive}" >&2
        echo "  expected: $expected" >&2
        echo "  actual:   $actual" >&2
        exit 1
      fi
      echo "Verified SHA-256 for ${archive}."
    fi
  fi

  extract_dir="${TMPDIR_WORK}/extract"
  mkdir -p "$extract_dir"
  tar -xzf "$tar_path" -C "$extract_dir"
  bin_found="$(find "$extract_dir" -type f -name hlnnt | head -n 1)"
  if [ -z "$bin_found" ]; then
    return 1
  fi

  install_binary "$bin_found"
  return 0
}

build_from_source() {
  if ! command -v hlc >/dev/null 2>&1; then
    echo "hlnnt install: no prebuilt archive for ${TARGET} and 'hlc' was not found in PATH." >&2
    echo "Install the H toolchain first from https://h-lang.dev then re-run this script." >&2
    exit 1
  fi

  src_dir=""
  if [ "$LOCAL_MODE" -eq 1 ]; then
    if [ -f "./h.toml" ] && [ -f "./src/main.hln" ]; then
      src_dir="$(pwd)"
    else
      echo "hlnnt install: --local must be run from the hlnnt repository root" >&2
      exit 1
    fi
  else
    src_dir="${TMPDIR_WORK}/src"
    if command -v git >/dev/null 2>&1; then
      echo "Cloning https://github.com/${REPO}.git..."
      git clone --depth 1 "https://github.com/${REPO}.git" "$src_dir"
    else
      src_tar="${TMPDIR_WORK}/source.tar.gz"
      echo "Downloading source archive for ${REPO}..."
      download_file "https://github.com/${REPO}/archive/refs/heads/main.tar.gz" "$src_tar"
      mkdir -p "$src_dir"
      tar -xzf "$src_tar" -C "$src_dir" --strip-components=1
    fi
  fi

  echo "Building hlnnt from source with $(hlc --version)..."
  (
    cd "$src_dir"
    if command -v hlpkg >/dev/null 2>&1; then
      hlpkg sync
    fi
    mkdir -p build
    hlc build -O3 -o build/hlnnt
  )
  install_binary "${src_dir}/build/hlnnt"
}

if [ "$FROM_SOURCE" -eq 0 ] && try_prebuilt; then
  :
else
  if [ "$FROM_SOURCE" -eq 0 ]; then
    echo "No prebuilt archive available for ${TARGET}; building from source..."
  fi
  build_from_source
fi

echo "Installed hlnnt to ${BIN_DIR}/hlnnt"
case ":${PATH}:" in
  *":${BIN_DIR}:"*) ;;
  *)
    echo "Add ${BIN_DIR} to your PATH:"
    echo "  export PATH=\"${BIN_DIR}:\$PATH\""
    ;;
esac
echo "Quick start:"
echo "  hlnnt gpu"
echo "  hlnnt info --task sorting"
echo "  hlnnt compare --task sorting --device auto --steps 1000 --svg sorting.svg"
