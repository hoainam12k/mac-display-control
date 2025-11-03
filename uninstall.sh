#!/bin/bash
set -e

# Uninstallation script for mac-display-control

INSTALL_DIR="/usr/local/bin"
BINARY_NAME="mac-display-control"
LAUNCH_AGENT_PLIST="$HOME/Library/LaunchAgents/com.mac-display-control.plist"
CONFIG_DIR="$HOME/.config/mac-display-control"

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "  macOS Display Control Tool - Uninstaller"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

# Unload LaunchAgent if exists
if [ -f "$LAUNCH_AGENT_PLIST" ]; then
    echo "🔧 Unloading LaunchAgent..."
    launchctl bootout "gui/$(id -u)/com.mac-display-control" 2>/dev/null || true
    rm -f "$LAUNCH_AGENT_PLIST"
    echo "✓ LaunchAgent removed"
fi

# Remove binary
if [ -f "$INSTALL_DIR/$BINARY_NAME" ]; then
    echo "🗑️  Removing binary from $INSTALL_DIR..."
    sudo rm -f "$INSTALL_DIR/$BINARY_NAME"
    echo "✓ Binary removed"
else
    echo "⚠️  Binary not found at $INSTALL_DIR/$BINARY_NAME"
fi

# Ask about config
echo ""
read -p "Do you want to remove configuration files? (y/N): " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    if [ -d "$CONFIG_DIR" ]; then
        rm -rf "$CONFIG_DIR"
        echo "✓ Configuration removed"
    fi
fi

echo ""
echo "✅ Uninstallation complete!"
