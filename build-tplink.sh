#!/bin/sh
# Build UniProxy for TP-LINK routers (aarch64-musl, /Plugin/uniproxy, br-lan).
# Run on Ubuntu/Debian x86_64 with:
#   rustup target add aarch64-unknown-linux-musl
#   apt install gcc-aarch64-linux-gnu libc6-dev-arm64-cross binutils-aarch64-linux-gnu
set -e
cd "$(dirname "$0")"

export PATH="/root/.cargo/bin:$PATH"
export CC_aarch64_unknown_linux_musl=aarch64-linux-gnu-gcc
export AR_aarch64_unknown_linux_musl=aarch64-linux-gnu-ar
export RELEASE_VERSION="uniproxy-tplink"

echo "== cargo test =="
cargo test --locked

echo "== cargo build (aarch64-musl) =="
cargo build --release --locked --target aarch64-unknown-linux-musl

BIN="target/aarch64-unknown-linux-musl/release/uniproxy"
if [ ! -x "$BIN" ]; then
    echo "build artifact not found: $BIN" >&2
    exit 1
fi

echo "== package =="
rm -rf dist
mkdir -p dist/devices
cp "$BIN" dist/uniproxy
cp scripts/uniproxy.sh dist/uniproxy.sh
cp scripts/devices/tplink.sh dist/devices/tplink.sh
cp scripts/devices/openwrt.sh dist/devices/openwrt.sh
chmod +x dist/uniproxy dist/uniproxy.sh dist/devices/*.sh
(
    cd dist
    sha256sum uniproxy uniproxy.sh devices/tplink.sh devices/openwrt.sh > SHA256SUMS
    md5sum uniproxy uniproxy.sh devices/tplink.sh devices/openwrt.sh > MD5SUMS
    tar -czf uniproxy-tplink-aarch64.tar.gz uniproxy uniproxy.sh devices SHA256SUMS MD5SUMS
)
ls -lh dist
sha256sum dist/uniproxy-tplink-aarch64.tar.gz
