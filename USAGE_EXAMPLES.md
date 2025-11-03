# Usage Examples

## Quick Start

### 1. Build the tool

```bash
./build.sh
```

### 2. List your displays

```bash
./mac-display-control list
```

Output:
```
Connected Displays:
==================
Display 4: Built-in Retina Display [main, built-in]
  Status: enabled
Display 37038190: Dell U2720Q
  Status: enabled
```

The `list` command shows all displays with their current status and any saved configurations.

## Common Workflows

### Scenario 1: Disable MacBook built-in display when using external monitor

```bash
# Step 1: Find your built-in display ID
./mac-display-control list

# Step 2: Disable it and save the configuration
./mac-display-control disable 4 --save

# Step 3: Install LaunchAgent so it stays disabled at startup
./mac-display-control install

# Now every time you log in, your built-in display will be automatically disabled!
```

### Scenario 2: Temporarily disable a display

```bash
# Disable without saving (won't persist after restart)
./mac-display-control disable 37038190

# Re-enable it
./mac-display-control enable 37038190
```

### Scenario 3: Multiple displays to disable

```bash
# Disable first display and save
./mac-display-control disable 37038190 --save

# Disable second display and save
./mac-display-control disable 37038191 --save

# Check what will be disabled at startup (list shows saved config)
./mac-display-control list

# Install to make it automatic
./mac-display-control install
```

### Scenario 4: Change your mind

```bash
# Enable a previously disabled display
./mac-display-control enable 37038190

# This removes it from the saved config too
# Verify with:
./mac-display-control list
```

### Scenario 5: Test before installing LaunchAgent

```bash
# First, save your configuration
./mac-display-control disable 4 --save

# Test if restore works
./mac-display-control restore

# If it works as expected, install the LaunchAgent
./mac-display-control install
```

### Scenario 6: Remove automatic startup

```bash
# Uninstall LaunchAgent
./mac-display-control uninstall

# Your saved config still exists, but won't auto-apply

# To also clear the saved config, enable all displays:
./mac-display-control enable 4
./mac-display-control enable 37038190
```

## Installation for System-Wide Use

```bash
# Build with optimizations
./build.sh

# Install to system PATH
sudo cp mac-display-control /usr/local/bin/

# Now you can use it from anywhere
mac-display-control list
```

## Checking LaunchAgent Status

```bash
# Check if LaunchAgent is loaded
launchctl list | grep mac-display-control

# View LaunchAgent logs
cat /tmp/mac-display-control.log
cat /tmp/mac-display-control.error.log

# Manually run the restore command (same as LaunchAgent does)
mac-display-control restore
```

## Configuration File

Your configuration is stored at: `~/.config/mac-display-control/config.json`

```bash
# View your config
cat ~/.config/mac-display-control/config.json

# Example contents:
# {
#   "disabledDisplayIDs": [4, 37038190]
# }
```

## Troubleshooting

### Problem: "Cannot disable the last active display"

This is a safety feature. You need at least one active display. Make sure you have another display connected and enabled before disabling this one.

### Problem: LaunchAgent doesn't work after login

1. Check logs:
   ```bash
   cat /tmp/mac-display-control.log
   cat /tmp/mac-display-control.error.log
   ```

2. Make sure the executable path is correct:
   ```bash
   cat ~/Library/LaunchAgents/com.mac-display-control.plist | grep mac-display-control
   ```

3. Try running manually to see if it works:
   ```bash
   mac-display-control restore
   ```

### Problem: Display comes back on after sleep/wake

The LaunchAgent only runs at login. To handle sleep/wake, you'd need additional automation. Options:

1. Manually run `mac-display-control restore` after waking
2. Use tools like Hammerspoon to detect wake events and run the command
3. Create a custom LaunchDaemon (more complex)

### Problem: "Could not find CGSConfigureDisplayEnabled symbol"

This private API might not be available on your macOS version. This tool works on macOS 10.15 - 14.x. If you're on a newer version, Apple may have changed the API.

## Advanced Usage

### Scripting

```bash
#!/bin/bash
# Example: Automatically disable built-in display if external monitor detected

external_display_id=37038190

if mac-display-control list | grep -q "$external_display_id"; then
    echo "External monitor detected, disabling built-in display..."
    mac-display-control disable 4
else
    echo "No external monitor, keeping built-in display enabled"
fi
```

### Integration with Other Tools

```bash
# Use with Alfred workflow
/usr/local/bin/mac-display-control disable 4

# Use with BetterTouchTool keyboard shortcut
/usr/local/bin/mac-display-control restore

# Use with Hammerspoon
hs.execute("/usr/local/bin/mac-display-control list")
```

## Tips

1. Always use `./mac-display-control list` first to get the correct display IDs
2. Test with `restore` before installing the LaunchAgent
3. Keep the tool in a permanent location before running `install`
4. Check the config file to see what's saved: `~/.config/mac-display-control/config.json`
5. The LaunchAgent logs can help debug issues: `/tmp/mac-display-control.log`

## Questions?

Check the main README.md for more detailed information, or explore the source code in the Sources/ directory.
