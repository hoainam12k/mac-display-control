#!/bin/bash
set -e

echo "Building mac-display-control..."

swiftc -o mac-display-control \
  Sources/SimpleMain.swift \
  Sources/DisplayControl/DisplayManager.swift \
  Sources/Config/ConfigManager.swift \
  -framework CoreGraphics \
  -framework IOKit \
  -framework Foundation \
  -parse-as-library \
  -O

echo "✓ Build successful: ./mac-display-control"
echo ""
echo "To install system-wide:"
echo "  sudo cp mac-display-control /usr/local/bin/"
echo ""
echo "To test:"
echo "  ./mac-display-control list"
