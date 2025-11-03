# Building from Source

This guide is for developers who want to build `mac-display-control` from source.

## Prerequisites

- macOS 10.15 (Catalina) or later
- Xcode Command Line Tools

Install Command Line Tools:
```bash
xcode-select --install
```

## Building

### Quick Build

```bash
./build.sh
```

This creates the `mac-display-control` binary in the current directory.

### Manual Build

```bash
swiftc -o mac-display-control \
  Sources/SimpleMain.swift \
  Sources/DisplayControl/DisplayManager.swift \
  Sources/Config/ConfigManager.swift \
  -framework CoreGraphics \
  -framework IOKit \
  -framework Foundation \
  -parse-as-library \
  -O
```

## Testing

```bash
# List displays
./mac-display-control list

# Show help
./mac-display-control help
```

## Installation for Development

### System-wide Installation
```bash
sudo cp mac-display-control /usr/local/bin/
sudo chmod +x /usr/local/bin/mac-display-control
```

### Verify Installation
```bash
which mac-display-control
mac-display-control --help
```

## Creating a Distribution Package

```bash
./package.sh
```

This creates `mac-display-control-v1.0.0.tar.gz` containing:
- Compiled binary
- Installation scripts (install.sh, uninstall.sh)
- Documentation (README.md, QUICK_START.md)

## Project Structure

```
mac-display-control/
├── Sources/
│   ├── SimpleMain.swift              # CLI interface
│   ├── DisplayControl/
│   │   └── DisplayManager.swift      # Core display control logic
│   └── Config/
│       └── ConfigManager.swift       # Configuration persistence
├── build.sh                          # Build script
├── install.sh                        # Installation script
├── uninstall.sh                      # Uninstallation script
├── package.sh                        # Distribution packaging script
└── README.md                         # User documentation
```

## Troubleshooting Build Issues

### "xcrun: error" or SDK Issues

If you encounter xcrun errors, make sure Command Line Tools are properly installed:

```bash
# Check current Xcode path
xcode-select -p

# Reset to default if needed
sudo xcode-select --reset

# Verify swift compiler
swift --version
```

### Permission Denied

```bash
chmod +x build.sh package.sh
```

## Development Tips

### Debugging

Build without optimization for better debugging:
```bash
swiftc -o mac-display-control \
  Sources/SimpleMain.swift \
  Sources/DisplayControl/DisplayManager.swift \
  Sources/Config/ConfigManager.swift \
  -framework CoreGraphics \
  -framework IOKit \
  -framework Foundation \
  -parse-as-library \
  -g
```

### Running Tests

```bash
# Test monitoring manually
./mac-display-control monitor

# Test configuration
./mac-display-control list
./mac-display-control disable 1 --save
./mac-display-control restore
```

## Contributing

When contributing code:

1. Test your changes with `./build.sh`
2. Verify help text and commands work correctly
3. Update documentation if adding new features
4. Test the LaunchAgent installation/uninstallation

## Code Style

- Use 4 spaces for indentation
- Follow Swift naming conventions
- Add comments for complex logic
- Keep functions focused and concise
