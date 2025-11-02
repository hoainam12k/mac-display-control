#!/bin/bash
set -e

echo "Building mac-monitors-control..."

swiftc -o mac-monitors-control \
  Sources/SimpleMain.swift \
  Sources/DisplayControl/DisplayManager.swift \
  Sources/Config/ConfigManager.swift \
  -framework CoreGraphics \
  -framework IOKit \
  -framework Foundation \
  -parse-as-library \
  -O

echo "✓ Build successful: ./mac-monitors-control"
echo ""
echo "To install system-wide:"
echo "  sudo cp mac-monitors-control /usr/local/bin/"
echo ""
echo "To test:"
echo "  ./mac-monitors-control list"
