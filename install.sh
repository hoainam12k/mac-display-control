#!/bin/bash
set -e

# Installation script for mac-display-control
# This script installs the tool to /usr/local/bin

INSTALL_DIR="/usr/local/bin"
BINARY_NAME="mac-display-control"
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "  macOS Display Control Tool - Installer"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

# Check if binary exists
if [ ! -f "$SCRIPT_DIR/$BINARY_NAME" ]; then
    echo "❌ Error: Binary not found at $SCRIPT_DIR/$BINARY_NAME"
    echo ""
    echo "Please build the tool first:"
    echo "  ./build.sh"
    exit 1
fi

# Check if /usr/local/bin exists, create if not
if [ ! -d "$INSTALL_DIR" ]; then
    echo "📁 Creating $INSTALL_DIR directory..."
    sudo mkdir -p "$INSTALL_DIR"
fi

# Copy binary
echo "📦 Installing $BINARY_NAME to $INSTALL_DIR..."
sudo cp "$SCRIPT_DIR/$BINARY_NAME" "$INSTALL_DIR/$BINARY_NAME"
sudo chmod +x "$INSTALL_DIR/$BINARY_NAME"

# Verify installation
if [ -x "$INSTALL_DIR/$BINARY_NAME" ]; then
    echo ""
    echo "✅ Installation successful!"
    echo ""
    echo "You can now use the tool from anywhere:"
    echo "  $BINARY_NAME list"
    echo "  $BINARY_NAME disable <id> --save"
    echo "  $BINARY_NAME main <id>"
    echo "  $BINARY_NAME help"
    echo ""
    echo "To set up automatic display configuration at login:"
    echo "  $BINARY_NAME install"
    echo ""
else
    echo "❌ Installation failed"
    exit 1
fi
