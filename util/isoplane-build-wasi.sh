#!/usr/bin/env bash
# Build and install static WASI libraries: isoplane-build-wasi.sh BUILD_DIR PREFIX [JOBS]
set -euo pipefail

if [ "$#" -lt 2 ] || [ "$#" -gt 3 ]; then
  echo "Usage: $0 BUILD_DIR PREFIX [JOBS] (requires WASI_SDK_PATH)" >&2
  exit 2
fi
: "${WASI_SDK_PATH:?Set WASI_SDK_PATH to the pinned WASI SDK}"
source_directory="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
mkdir -p "$1" "$2"
build_directory="$(realpath "$1")"
prefix="$(realpath "$2")"
wasi_sdk="$(realpath "$WASI_SDK_PATH")"
jobs="${3:-2}"

cd "$build_directory"
CC="$wasi_sdk/bin/clang" AR="$wasi_sdk/bin/llvm-ar" RANLIB="$wasi_sdk/bin/llvm-ranlib" \
  perl "$source_directory/Configure" linux-generic32 no-shared no-threads no-asm -DOPENSSL_AES_CONST_TIME -DOPENSSL_GHASH_CONST_TIME no-dso no-module no-engine \
    no-sock no-async no-apps no-tests no-secure-memory no-ui-console \
    --with-rand-seed=getrandom --prefix="$prefix" --openssldir=/etc/ssl
make -j"$jobs" build_libs
make install_dev
source "$source_directory/VERSION.dat"
upstream_tag="openssl-$MAJOR.$MINOR.$PATCH${PRE_RELEASE_TAG:+-$PRE_RELEASE_TAG}${BUILD_METADATA:++$BUILD_METADATA}"
# Upstream signs release tags. Resolve the peeled commit even in shallow fork checkouts.
upstream_ref="refs/tags/$upstream_tag^{}"
upstream_revision=$(git ls-remote --exit-code https://github.com/openssl/openssl.git "$upstream_ref" | cut -f1)
jq --arg revision "$(git -C "$source_directory" rev-parse HEAD)" --arg tag "$upstream_tag" --arg base "$upstream_revision" \
  '. + {revision: $revision, upstream: {repository: "openssl/openssl", tag: $tag, revision: $base}}' \
  "$source_directory/isoplane-release.json" > "$prefix/component.json"
