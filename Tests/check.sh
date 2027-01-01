#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
mkdir -p build
xcrun clang -fobjc-arc -O2 -c Sources/Panel.m -o build/Panel.o
for test in Layout Recovery; do
    xcrun swiftc -parse-as-library -import-objc-header Sources/Panel.h Sources/{State,FloatingPanel,Window,LidGuard,Mirror}.swift "Tests/$test.swift" build/Panel.o -o "build/$test"
    "build/$test"
done
