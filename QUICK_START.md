# Quick Start Guide - Installing on Macs

## For the Person Installing (Simple Steps)

### 1. Get the Package

You should have received: **`mac-display-control-v1.0.0.tar.gz`** (46KB)

### 2. Extract It

**Option A: Double-click** the file (macOS will extract it automatically)

**Option B: Use Terminal:**
```bash
tar -xzf mac-display-control-v1.0.0.tar.gz
```

### 3. Install

Open Terminal and run:
```bash
cd mac-display-control-v1.0.0
./install.sh
```

Enter your password when prompted (for `sudo`).

### 4. Done! Try it:

```bash
mac-display-control list
```

## Basic Usage After Installation

### See your displays
```bash
mac-display-control list
```

### Disable a display
```bash
# Example: Disable display 5
mac-display-control disable 5

# To save this setting (auto-applies at login):
mac-display-control disable 5 --save
```

### Enable a display
```bash
mac-display-control enable 5
```

### Set main display
```bash
# Example: Make display 4 the main display
mac-display-control main 4
```

### Test monitoring manually (optional)
```bash
# Run the monitor in foreground to see how it works
# Press Ctrl+C to stop
mac-display-control monitor
```

### Auto-restore at login

**Recommended: Monitoring Mode (keeps displays disabled after unlock)**
```bash
mac-display-control install
```
This runs a background monitor that automatically re-disables displays if macOS re-enables them (e.g., after screen unlock). Uses minimal resources.

**Alternative: Restore-Only Mode (login only)**
```bash
mac-display-control install --restore-only
```
This only restores settings at login. Displays may come back after unlock/wake.

## Troubleshooting

### "Cannot be opened because the developer cannot be verified"

This is normal for unsigned binaries. Fix it:

**Method 1:** Right-click the file > Open > Confirm
**Method 2:** Run this command:
```bash
xattr -d com.apple.quarantine mac-display-control-v1.0.0/mac-display-control
```

Then run `./install.sh` again.

### "Permission denied"

Make sure the install script is executable:
```bash
chmod +x install.sh
./install.sh
```

## Uninstall

```bash
cd mac-display-control-v1.0.0
./uninstall.sh
```

## Need Help?

See the full documentation: `README.md` and `USAGE_EXAMPLES.md`
