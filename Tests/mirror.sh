#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
mkdir -p build
xcrun clang -O2 -Wall -Wextra -fobjc-arc -c Sources/Panel.m -o build/Panel.o
xcrun swiftc -parse-as-library -import-objc-header Sources/Panel.h Sources/Mirror.swift Tests/CheckMirror.swift build/Panel.o -o build/check-mirror
build/check-mirror
