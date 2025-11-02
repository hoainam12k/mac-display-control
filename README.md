# macOS Display Control

A native Swift command-line tool to programmatically enable/disable macOS displays and persist display configurations across system restarts.

## Features

- List all connected displays with their IDs and status
- Enable/disable specific displays by ID
- Save display configurations to auto-apply at system startup
- Built-in LaunchAgent installer for automatic configuration restoration
- Safety checks to prevent disabling the last active display
- Configuration persistence via JSON config file

## Why This Tool?

macOS doesn't provide a native way to disable external displays without physically disconnecting them. This tool solves that problem by using Core Graphics Display Configuration APIs to programmatically control display states.

## Building

### Requirements

- macOS 10.15 or later
- Swift 5.8 or later
- Xcode Command Line Tools

### Compile

```bash
swiftc -o mac-monitors-control \
  Sources/SimpleMain.swift \
  Sources/DisplayControl/DisplayManager.swift \
  Sources/Config/ConfigManager.swift \
  -framework CoreGraphics \
  -framework IOKit \
  -framework Foundation \
  -parse-as-library
```

Or use the provided build directory:

```bash
# The compiled binary is in .build/mac-monitors-control
.build/mac-monitors-control help
```

## Usage

### List Displays

```bash
./mac-monitors-control list
```

Output example:
```
Connected Displays:
==================
Display 4: Built-in Display [main, built-in]
Display 37038190: Dell U2720Q
```

### Disable a Display

```bash
# Temporarily disable display 37038190
./mac-monitors-control disable 37038190

# Disable and save configuration (will re-apply at startup)
./mac-monitors-control disable 37038190 --save
```

### Enable a Display

```bash
./mac-monitors-control enable 37038190
```

### Check Status

```bash
./mac-monitors-control status
```

Output shows:
- Current display states (enabled/disabled)
- Saved configurations that will apply at startup
- Config file location

### Restore Saved Configuration

```bash
./mac-monitors-control restore
```

This applies all saved display configurations (useful for testing before installing the LaunchAgent).

### Install LaunchAgent

```bash
./mac-monitors-control install
```

This will:
1. Create a LaunchAgent plist at `~/Library/LaunchAgents/com.mac-monitors-control.plist`
2. Load the LaunchAgent using `launchctl`
3. Configure it to run at login

After installation, your display configuration will automatically restore every time you log in.

### Uninstall LaunchAgent

```bash
./mac-monitors-control uninstall
```

This removes the LaunchAgent and stops automatic configuration restoration.

## How It Works

### Display Control

The tool uses private Core Graphics APIs (`CGSConfigureDisplayEnabled`) to enable/disable displays. The API is loaded dynamically using `dlsym` to avoid compile-time linking issues.

Key safety features:
- Prevents disabling the last active display
- Uses atomic display configuration transactions
- Validates display IDs before operations

### Configuration Persistence

Display configurations are saved to `~/.config/mac-monitors-control/config.json`:

```json
{
  "disabledDisplayIDs": [37038190, 37038191]
}
```

### LaunchAgent

The LaunchAgent runs `mac-monitors-control restore` at login, automatically applying your saved display configuration.

Plist location: `~/Library/LaunchAgents/com.mac-monitors-control.plist`
Log files:
- stdout: `/tmp/mac-monitors-control.log`
- stderr: `/tmp/mac-monitors-control.error.log`

## Installation for Daily Use

1. Build the tool:
   ```bash
   swiftc -o mac-monitors-control \
     Sources/SimpleMain.swift \
     Sources/DisplayControl/DisplayManager.swift \
     Sources/Config/ConfigManager.swift \
     -framework CoreGraphics \
     -framework IOKit \
     -framework Foundation \
     -parse-as-library
   ```

2. Move to a permanent location:
   ```bash
   sudo cp mac-monitors-control /usr/local/bin/
   ```

3. Configure your displays:
   ```bash
   # List displays to get IDs
   mac-monitors-control list

   # Disable the displays you want (use --save to persist)
   mac-monitors-control disable <DISPLAY_ID> --save
   ```

4. Install the LaunchAgent:
   ```bash
   mac-monitors-control install
   ```

Now your display configuration will automatically apply at every login!

## Use Cases

1. **Disable MacBook built-in display** when using external monitors
2. **Automatically disable specific displays** at startup
3. **Create display profiles** for different work setups
4. **Script display management** for automation workflows

## Troubleshooting

### "Could not find CGSConfigureDisplayEnabled symbol"

This means the private API is not available on your macOS version. The API is available on macOS 10.6+ but may have changed in recent versions.

### LaunchAgent not working

Check the log files:
```bash
cat /tmp/mac-monitors-control.log
cat /tmp/mac-monitors-control.error.log
```

Verify the LaunchAgent is loaded:
```bash
launchctl list | grep mac-monitors-control
```

### Display comes back on after sleep

This is a macOS behavior. The LaunchAgent only runs at login. You may need to manually run `mac-monitors-control restore` after waking from sleep, or create an additional automation using tools like Hammerspoon or BetterTouchTool.

## Technical Details

### APIs Used

- **Core Graphics**: Display configuration and enumeration
  - `CGGetActiveDisplayList`: List all active displays
  - `CGBeginDisplayConfiguration`/`CGCompleteDisplayConfiguration`: Atomic config changes
  - `CGSConfigureDisplayEnabled`: Private API to enable/disable displays
  - `CGDisplayIsBuiltin`, `CGDisplayIsActive`, etc.: Display state queries

- **IOKit**: Display hardware information
  - `IOServiceMatching`: Match display services
  - `IODisplayCreateInfoDictionary`: Get display metadata
  - Display name extraction from IORegistry

### Project Structure

```
Sources/
├── SimpleMain.swift              # CLI interface and commands
├── DisplayControl/
│   └── DisplayManager.swift      # Core display control logic
└── Config/
    └── ConfigManager.swift       # Configuration persistence
```

## Limitations

- Uses private APIs (may break in future macOS versions)
- Cannot physically power off displays (only tells macOS to not use them)
- Requires user to be logged in (LaunchAgent runs at login, not boot)
- Display configuration doesn't survive sleep/wake cycles automatically

## License

This is a utility tool for personal use. Use at your own risk.

## Contributing

Feel free to submit issues or pull requests if you find bugs or have improvements!

## Acknowledgments

Based on research from:
- [DisableMonitor by Eun](https://github.com/Eun/DisableMonitor)
- [disable-monitor by janten](https://github.com/janten/disable-monitor)
- Various Stack Overflow discussions on macOS display control
