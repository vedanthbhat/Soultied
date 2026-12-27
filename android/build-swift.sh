#!/bin/bash
# Swift, for the phone: libsoultied.so for each kind of phone, into app/src/main/jniLibs.
#   build-swift.sh [arm64-v8a] [x86_64]      (needs a Swift 6.4 toolchain, its Android SDK and an NDK)
set -e
cd "$(dirname "$0")"; bash ./prepare.sh
export ANDROID_NDK_ROOT=$ANDROID_NDK_HOME ANDROID_NDK=$ANDROID_NDK_HOME     # (one toolkit, whichever of the names is asked for)
BUILD=${SOULTIED_BUILD:-$PWD/build/swift}; API=28
for abi in ${@:-arm64-v8a x86_64}; do
    case $abi in arm64-v8a) t=aarch64;; x86_64) t=x86_64;; esac
    swift build --package-path swift --build-path "$BUILD/$t" -c release --swift-sdk $t-unknown-linux-android$API --static-swift-stdlib --product soultied -Xlinker -z -Xlinker max-page-size=16384 -Xlinker -s \
        -Xswiftc -enforce-exclusivity=unchecked -Xlinker -lssl -Xlinker -lcrypto -Xlinker -lz -Xlinker --no-undefined
    # (the last line: what secure connections need, and a refusal here rather than a crash on a phone if anything's still missing)
    o=app/src/main/jniLibs/$abi; mkdir -p $o; f=$(find "$BUILD/$t" -name libsoultied.so -not -path "*/Intermediates*" | head -1); cp "$f" $o/
    # (C++'s own library, which Android leaves to each app to bring)
    cp "$(find "$ANDROID_NDK_HOME"/toolchains/llvm/prebuilt/*/sysroot/usr/lib/$t-linux-android -maxdepth 1 -name libc++_shared.so)" $o/
    ls -la $o
done
