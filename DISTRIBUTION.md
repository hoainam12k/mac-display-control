# Distribution Guide

## How to Package for Other Macs

### Quick Package Creation

```bash
./package.sh
```

This creates `mac-display-control-v1.0.0.tar.gz` ready for distribution.

## Distribution Methods

### Method 1: Direct File Transfer (Easiest)

**On your Mac:**
```bash
# Create package
./package.sh

# This creates: mac-display-control-v1.0.0.tar.gz (48KB)
```

**Transfer to other Mac via:**
- AirDrop
- USB drive
- Email
- Cloud storage (Dropbox, Google Drive, iCloud)
- `scp` if you have SSH access:
  ```bash
  scp mac-display-control-v1.0.0.tar.gz user@other-mac.local:~/Downloads/
  ```

**On the other Mac:**
```bash
# Extract
tar -xzf mac-display-control-v1.0.0.tar.gz

# Navigate to folder
cd mac-display-control-v1.0.0

# Make install script executable
chmod +x install.sh

# Install
./install.sh

# Done! Now you can use it:
mac-display-control list
```

### Method 2: GitHub Release (Best for Multiple Users)

1. Create a GitHub repository
2. Tag a release:
   ```bash
   git tag v1.0.0
   git push origin v1.0.0
   ```
3. Upload `mac-display-control-v1.0.0.tar.gz` to the release
4. Users can download and install

### Method 3: Homebrew Tap (Advanced)

Create a Homebrew formula for easy installation:

```ruby
class MacMonitorsControl < Formula
  desc "Control macOS displays from command line"
  homepage "https://github.com/hoainam12k/mac-display-control"
  url "https://github.com/hoainam12k/mac-display-control/releases/download/v1.0.0/mac-display-control-v1.0.0.tar.gz"
  sha256 "..." # Calculate with: shasum -a 256 mac-display-control-v1.0.0.tar.gz

  def install
    bin.install "mac-display-control"
  end
end
```

Then users can install with:
```bash
brew install hoainam12k/tap/mac-display-control
```

## What's Included in the Package

```
mac-display-control-v1.0.0/
├── mac-display-control      # Main binary
├── install.sh                # Installation script
├── uninstall.sh              # Uninstallation script
├── INSTALL.txt               # Installation instructions
├── README.md                 # Full documentation
└── USAGE_EXAMPLES.md         # Usage examples
```

## System Requirements

- **macOS**: 10.15 (Catalina) or later
- **Architecture**: Universal binary (works on Intel and Apple Silicon)
- **Dependencies**: None (uses only system frameworks)

## Installation Instructions for End Users

### Simple Installation

```bash
# 1. Download and extract
tar -xzf mac-display-control-v1.0.0.tar.gz
cd mac-display-control-v1.0.0

# 2. Run installer
./install.sh

# 3. Verify
mac-display-control list
```

### Manual Installation

```bash
# Copy binary to system path
sudo cp mac-display-control /usr/local/bin/
sudo chmod +x /usr/local/bin/mac-display-control

# Test
mac-display-control --help
```

## Uninstallation

```bash
# Run uninstaller
./uninstall.sh

# Or manually
sudo rm /usr/local/bin/mac-display-control
mac-display-control uninstall  # Remove LaunchAgent if installed
```

## Building from Source (Alternative)

If users want to build from source instead:

```bash
# Clone repository
git clone https://github.com/hoainam12k/mac-display-control.git
cd mac-display-control

# Build
./build.sh

# Install
./install.sh
```

## Security Notes

- The binary is **not signed** - users may see a Gatekeeper warning
- To allow unsigned binaries: System Preferences > Security & Privacy > Allow
- Alternatively, sign the binary with your Apple Developer certificate:
  ```bash
  codesign -s "Your Developer ID" mac-display-control
  ```

## Troubleshooting

**"Cannot be opened because the developer cannot be verified"**
- Right-click the binary > Open > confirm
- Or: `xattr -d com.apple.quarantine mac-display-control`

**"Permission denied"**
- Make sure binary is executable: `chmod +x mac-display-control`

**"Command not found"**
- Make sure `/usr/local/bin` is in PATH
- Or use full path: `/usr/local/bin/mac-display-control`

## Version Updates

To create a new version:

1. Update version in `package.sh`
2. Run `./package.sh`
3. Distribute the new `.tar.gz` file

## Support

For issues or questions, see the main README.md file.
