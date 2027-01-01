#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
xcrun swiftc -parse-as-library -import-objc-header Sources/Panel.h Sources/{State,LidGuard,Mirror,Window}.swift Tests/Preview.swift build/Panel.o -o build/preview
build/preview
