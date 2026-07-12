#!/usr/bin/env bash
set -euo pipefail

runtime=/runtime
deps=/deps/prefix
artifacts=/artifacts/bootstrap/install
toolchain=/toolchain/qnx800
readelf="$toolchain/bin/arm-blackberry-qnx8eabi-readelf"
export LD_LIBRARY_PATH="$toolchain/x86_64-linux/arm-blackberry-qnx8eabi/lib64${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"

find "$runtime" -mindepth 1 -maxdepth 1 -exec rm -rf -- {} +
mkdir -p "$runtime/lib" "$runtime/libexec"

copy_soname() {
    local source=$1
    local soname
    soname=$("$readelf" -d "$source" | awk '/\(SONAME\)/ { gsub(/[][]/, "", $5); print $5; exit }')
    if [[ -z "$soname" ]]; then
        soname=$(basename "$source")
    fi
    cp -L "$source" "$runtime/lib/$soname"
}

for library in "$deps"/lib/*.so*; do
    if [[ -f "$library" && ! -L "$library" ]]; then
        copy_soname "$library"
    fi
done

copy_soname "$toolchain/arm-blackberry-qnx8eabi/usr/lib/libz.so.2"
copy_soname "$toolchain/x86_64-linux/arm-blackberry-qnx8eabi/lib64/gcc/arm-blackberry-qnx8eabi/9.3.0/libstdc++.so.6"
copy_soname "$toolchain/x86_64-linux/arm-blackberry-qnx8eabi/lib64/gcc/arm-blackberry-qnx8eabi/9.3.0/libgcc_s.so.1"
copy_soname "$artifacts/lib/libWPEWebKit-2.0.so.1.3.5"

cp -L "$artifacts/libexec/wpe-webkit-2.0/WPEWebProcess" "$runtime/libexec/WPEWebProcess"
cp -L "$artifacts/libexec/wpe-webkit-2.0/WPENetworkProcess" "$runtime/libexec/WPENetworkProcess"
cp -L "$artifacts/lib/wpe-webkit-2.0/injected-bundle/libWPEInjectedBundle.so" "$runtime/lib/libWPEInjectedBundle.so"
chmod 755 "$runtime/libexec/WPEWebProcess" "$runtime/libexec/WPENetworkProcess"

(
    cd "$runtime"
    find . -type f -print0 | sort -z | xargs -0 sha256sum > runtime-sha256.txt
)
