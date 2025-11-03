#!/bin/bash
set -e

# Package script for mac-display-control
# Creates a distributable .tar.gz file

VERSION="1.0.0"
PACKAGE_NAME="mac-display-control-v${VERSION}"
BUILD_DIR="build-package"

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "  Creating Distribution Package"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

# Clean previous builds
if [ -d "$BUILD_DIR" ]; then
    rm -rf "$BUILD_DIR"
fi

# Create build directory
mkdir -p "$BUILD_DIR/$PACKAGE_NAME"

# Build the binary
echo "🔨 Building optimized binary..."
./build.sh

# Copy files to package
echo "📦 Packaging files..."
cp mac-display-control "$BUILD_DIR/$PACKAGE_NAME/"
cp install.sh "$BUILD_DIR/$PACKAGE_NAME/"
cp uninstall.sh "$BUILD_DIR/$PACKAGE_NAME/"
cp README.md "$BUILD_DIR/$PACKAGE_NAME/"
cp USAGE_EXAMPLES.md "$BUILD_DIR/$PACKAGE_NAME/"

# Set executable permissions
echo "🔧 Setting executable permissions..."
chmod +x "$BUILD_DIR/$PACKAGE_NAME/mac-display-control"
chmod +x "$BUILD_DIR/$PACKAGE_NAME/install.sh"
chmod +x "$BUILD_DIR/$PACKAGE_NAME/uninstall.sh"

# Create INSTALL.txt
cat > "$BUILD_DIR/$PACKAGE_NAME/INSTALL.txt" << 'EOF'
macOS Display Control Tool - Installation Instructions
======================================================

QUICK INSTALL:
--------------
1. Extract this archive
2. Open Terminal and navigate to the extracted folder
3. Make install script executable: chmod +x install.sh
4. Run: ./install.sh
5. Follow the prompts

Note: If you get "Permission denied", run: chmod +x install.sh

MANUAL INSTALL:
---------------
1. Copy mac-display-control to /usr/local/bin/
   sudo cp mac-display-control /usr/local/bin/
   sudo chmod +x /usr/local/bin/mac-display-control

2. Verify installation:
   mac-display-control --help

USAGE:
------
List displays:
  mac-display-control list

Disable a display:
  mac-display-control disable <display-id> --save

Set main display:
  mac-display-control main <display-id>

Enable auto-restore at login:
  mac-display-control install

See USAGE_EXAMPLES.md for more examples.

UNINSTALL:
----------
Run: ./uninstall.sh

Or manually:
  sudo rm /usr/local/bin/mac-display-control
  mac-display-control uninstall  # Remove LaunchAgent

REQUIREMENTS:
-------------
- macOS 10.15 (Catalina) or later
- No additional dependencies required

SUPPORT:
--------
For issues or questions, see README.md
EOF

# Create archive
echo "📦 Creating archive..."
cd "$BUILD_DIR"
tar -czf "${PACKAGE_NAME}.tar.gz" "$PACKAGE_NAME"
cd ..

# Move to current directory
mv "$BUILD_DIR/${PACKAGE_NAME}.tar.gz" .

# Get file size
SIZE=$(du -h "${PACKAGE_NAME}.tar.gz" | cut -f1)

echo ""
echo "✅ Package created successfully!"
echo ""
echo "📦 Package: ${PACKAGE_NAME}.tar.gz ($SIZE)"
echo ""
echo "To distribute:"
echo "  1. Copy ${PACKAGE_NAME}.tar.gz to the other Mac"
echo "  2. Extract: tar -xzf ${PACKAGE_NAME}.tar.gz"
echo "  3. Run: cd ${PACKAGE_NAME} && chmod +x install.sh && ./install.sh"
echo ""

# Cleanup
rm -rf "$BUILD_DIR"
