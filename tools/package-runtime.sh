#!/usr/bin/env bash
# Builds melon_data.zip (the runtime package the installer patches into games).
#
# usage: tools/package-runtime.sh <managed output dir> <native libs dir> <base runtime zip> <out zip>
#
#   managed output dir  Output/Release from building MelonLoader.sln (contains MelonLoader/)
#   native libs dir     jniLibs/arm64-v8a from `cargo ndk` (libBootstrap.so, libmain.so)
#   base runtime zip    melon_data.zip from LemonLoader 0.6.5.1, used for the prebuilt
#                       Android .NET runtime (dotnet/) and libdobby.so, which aren't built here
set -euo pipefail

MANAGED="$(cd "$1" && pwd)"
NATIVE="$(cd "$2" && pwd)"
BASE_ZIP="$3"
OUT_ZIP="$4"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

BASE_SHA256="1c8bab9b0bf7a462f5efe03e8dc253f0f520357915641669d0910f6a9800f3a6"

echo "$BASE_SHA256  $BASE_ZIP" | sha256sum -c -

STAGE="$(mktemp -d)"
BASE="$(mktemp -d)"
trap 'rm -rf "$STAGE" "$BASE"' EXIT

unzip -q "$BASE_ZIP" -d "$BASE"

# managed loader
cp -r "$MANAGED/MelonLoader" "$STAGE/MelonLoader"
cp "$ROOT"/BaseLibs/net6/* "$STAGE/MelonLoader/net8/"
find "$STAGE/MelonLoader" -name "*.xml" -delete

# .NET runtime for Android (with LemonLoader's patched libcoreclr)
cp -r "$BASE/dotnet" "$STAGE/dotnet"
cp "$ROOT/BaseLibs/dotnet_fixed_gc/libcoreclr.so" "$STAGE/dotnet/shared/Microsoft.NETCore.App/8.0.6/libcoreclr.so"

# native libs
mkdir -p "$STAGE/native"
for lib in libBootstrap.so libmain.so; do
    [ -f "$NATIVE/$lib" ] || { echo "missing $NATIVE/$lib" >&2; exit 1; }
    cp "$NATIVE/$lib" "$STAGE/native/"
done
cp "$ROOT"/BaseLibs/openssl/libssl.so "$ROOT"/BaseLibs/openssl/libcrypto.so "$STAGE/native/"
if [ -f "$NATIVE/libdobby.so" ]; then
    cp "$NATIVE/libdobby.so" "$STAGE/native/"
else
    cp "$BASE/native/libdobby.so" "$STAGE/native/"
fi

for required in MelonLoader/net8/MelonLoader.dll MelonLoader/net35/MelonLoader.dll \
    MelonLoader/Dependencies/Il2CppAssemblyGenerator/Il2CppAssemblyGenerator.dll \
    MelonLoader/Dependencies/SupportModules/Il2Cpp.dll \
    dotnet/host/fxr/8.0.6/libhostfxr.so native/libBootstrap.so native/libmain.so native/libdobby.so; do
    [ -f "$STAGE/$required" ] || { echo "package is missing $required" >&2; exit 1; }
done

rm -f "$OUT_ZIP"
OUT_ABS="$(cd "$(dirname "$OUT_ZIP")" && pwd)/$(basename "$OUT_ZIP")"
(cd "$STAGE" && zip -qr -X "$OUT_ABS" MelonLoader dotnet native)
echo "wrote $OUT_ZIP ($(find "$STAGE" -type f | wc -l) files)"
