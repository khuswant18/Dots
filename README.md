# Dots for Airdopes 311 Pro

Release your earbuds from the Mac menu bar or iPhone Control Center, then connect them manually on iPhone. Request a Mac connection in the other direction. Dots also shows a connection card on macOS and a Live Activity on iPhone.

<img src="Live.png" width="406" alt="Dots connection card for black Airdopes 311 Pro">

## Requirements

This is a personal source build. Use a Mac running macOS 14 or later with full Xcode and an iPhone supported by your Xcode version. Use iOS 18 or newer for the two Control Center controls. The Island animation needs a Dynamic Island iPhone. The automatic release and switching logic is customized for the Bluetooth name Airdopes 311 Pro.

## Install

1. Clone this repository or extract the source ZIP. Pair the Airdopes separately with the Mac and iPhone. Keep the earbuds connected to only one at a time.
2. Open Terminal in the repository root. Run the following commands in order.

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
bash build.sh
open Dots.app
open Island/Bluetooth-Island.xcodeproj
```

3. The first build creates a private key in Island/Bluetooth-Island/Views/LocalKey.swift. Build both apps from this same folder. Keep the generated file and both apps private. Share the public repository link.
4. In Xcode, sign in with your Apple account. Select your team and automatic signing for both the app and widget targets. Replace the app identifier with a unique value such as com.yourname.Dots311 and set the widget identifier to that same value followed by .BluetoothIslandWidget.
5. Connect and unlock the iPhone by USB. Trust your own Mac and enable Developer Mode if prompted. Select the Bluetooth-Island scheme and your iPhone, then press Run. Allow Dots Bluetooth and Local Network access on both devices. Open Dots on both devices on the same Wi-Fi for the first test.
6. Keep Dots running in the Mac menu bar. Select the Airdopes under Paired audio devices. To start at login, add Dots.app to Login Items. If using personal signing, rebuild in Xcode when signing expires. See [optional wireless renewal](Renewal/README.md) for a local alternative.

## Set up iPhone controls

In Shortcuts create a shortcut named exactly **Airdopes to Mac**. Add these actions in order.

1. Set Bluetooth Off
2. Wait 1 second
3. Set Bluetooth On
4. Switch Dots Earbuds from Dots, with Connect to Mac on and Show When Run off

This briefly disconnects every Bluetooth accessory on the iPhone. If the phone reclaims the earbuds first, manually disconnect them in Settings and retry.

In Control Center tap +, then Add a Control. Add Run Shortcut twice. Choose Airdopes to Mac for one and the Dots app shortcut Disconnect from Mac for the other. Disconnect releases the earbuds on Mac. Select them manually on iPhone in Bluetooth settings.

For the animation, create a personal Bluetooth automation in Shortcuts for when Airdopes 311 Pro connects. Choose Run Immediately and add the Dots action Airdopes Island. Allow Live Activities.

## Verify

With audio paused and the Mac awake, try Disconnect from Mac. Check Mac Bluetooth, then connect manually on iPhone and try Airdopes to Mac. Dots prefers local Wi-Fi and tries Bluetooth LE nearby. The Mac sleep setting requests release before sleep. A sleeping Mac cannot reliably receive commands.

## Project layout

- The root Swift files build the macOS menu bar app.
- [Island](Island/DOTS.md) contains the active iPhone app and widget. Use the Xcode project directly. The upstream project.yml is historical.
- [Tests](Tests/README.md) contains development checks for the Mac controls and communication.
- Shortcut contains the legacy GIF renderer and packaging scripts. The iPhone directory contains an early prototype. Neither is needed for installation.

## Source

The modified iPhone app is based on [Bluetooth Island](https://github.com/Lazco-Corporation/Bluetooth-Island) from Lazco Corporation. See Island/DOTS.md and Island/LICENSE for changes and the AGPLv3 license. The active project is the included Xcode project.
