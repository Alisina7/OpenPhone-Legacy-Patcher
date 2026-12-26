#!/bin/zsh
# build.sh: build audiofix.dylib (arm64) into ../../artifacts/audiofix.dylib (and a copy here), ad hoc signed.
cd ${0:A:h}
out=${OUT:-../../artifacts/audiofix.dylib}
sdk=$(xcrun --sdk macosx --show-sdk-path)
clang -target arm64-apple-ios15.0 -isysroot "$sdk" -Wno-incompatible-sysroot \
	-dynamiclib -O1 -fno-stack-protector -Wl,-no_warn_inits \
	-framework CoreFoundation \
	-install_name /usr/lib/audiofix.dylib -o "$out" audiofix.c \
	&& codesign -f -s - "$out" && cp "$out" audiofix.dylib && echo "built $out"
