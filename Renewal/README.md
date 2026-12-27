# Dots wireless renewal

The Mac runs local.dots.renewal at login and every two days while logged in and awake. It checks the earliest installed expiry of Dots and its Live Activity extension, starting renewal within 48 hours of expiry. Keep Xcode signed in and your paired iPhone reachable on the same Wi-Fi, with Developer Mode enabled. USB also works. Unlock the phone if iOS blocks installation.

The agent uses a fixed copy of the Island project under ~/Library/Application Support/DotsRenewal/Source. It does not pick up later workspace edits. Update this copy when shipping a new build to avoid reverting changes. No passwords are stored. The job temporarily moves only the matching device's local Dots profiles to held while asking Xcode for fresh profiles. It restores them after the build or at the next startup after interruption. A signed build can be reused if installation failed. It skips installation if Dots is absent.

Check status in Terminal with

    tail -10 "$HOME/Library/Application Support/DotsRenewal/renew.log"

Run a due check now with

    launchctl kickstart "gui/$(id -u)/local.dots.renewal"

To disable after the current job completes

    launchctl bootout "gui/$(id -u)/local.dots.renewal"
    mv "$HOME/Library/LaunchAgents/local.dots.renewal.plist" "$HOME/Library/Application Support/DotsRenewal/disabled.plist"

If Xcode requires sign-in or updated terms, resolve it in Xcode and run a due check. A missed renewal may leave Dots unavailable until the next successful check.

## Optional setup

After a successful manual build and install with your own signing settings, create a private file named `Renewal/config.json` using the field names below. Use the app identifier without the widget suffix and the iPhone UDID from Xcode. Keep these values local.

```json
{"team":"","app":"","device":""}
```

From the repository root run the commands below once. This installs a per-user LaunchAgent that can build and reinstall Dots on the selected device. Review both scripts before enabling it. If you already have a Dots renewal job, check the pinned source and configuration before changing them.

```sh
python3 Renewal/setup.py
launchctl bootstrap "gui/$(id -u)" "$HOME/Library/LaunchAgents/local.dots.renewal.plist"
```
