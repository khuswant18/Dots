#!/bin/bash
set -eu
cd "$(dirname "$0")"
bash Island/prepare-local.sh
app=Dots.app/Contents
mkdir -p "$app/MacOS"
cp Info.plist "$app/"
swiftc -swift-version 5 -target "$(uname -m)-apple-macosx14.0" -module-cache-path "${TMPDIR:-/tmp}/dots-swift-cache" main.swift Airdopes.swift BudLink.swift Island/Bluetooth-Island/Views/{Link,LocalKey}.swift -o "$app/MacOS/Dots"
codesign --force --sign - Dots.app
