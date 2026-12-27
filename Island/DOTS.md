# Dots for Airdopes 311 Pro

Modified 2026-12-26 from [Bluetooth Island](https://github.com/Lazco-Corporation/Bluetooth-Island), licensed under AGPL-3.0. See LICENSE. This adaptation adds the Airdopes Island intent, a control screen, an eight-second Live Activity, and custom inward-facing artwork.

Build Bluetooth-Island.xcodeproj directly in Xcode. Select the same signing team on both targets. The upstream project.yml is historical and does not include these changes. No shared app group is needed. Pair.png is bundled with the application and widget. To regenerate it on macOS, run `swiftc ../Airdopes.swift Artwork.swift -o /tmp/dots-render-pair && /tmp/dots-render-pair` here.

The personal Bluetooth trigger lives on iPhone. Choose the Airdopes 311 Pro connection event, disable confirmation, and run the Airdopes Island action from Dots. This action takes no input. The phone's Bluetooth trigger supplies the connection event. On iOS 18 or later Dots requests transient presentation so the Island starts expanded. Locking the phone or changing tasks can dismiss this early. If unavailable, the standard activity can be expanded by holding the Island. The ring is elapsed time, not battery charge.

## Switching earbuds

Build both apps from the same checkout. Run `bash prepare-local.sh` before the first Xcode build. The Mac build also runs this step. A personal secret in the ignored LocalKey.swift pairs the builds. Keep the source file and both binaries private. For distribution replace this with per-user onboarding and Keychain storage. To revoke a device, regenerate the key and reinstall both apps including the renewal source.

Open Dots on Mac and iPhone. Allow Bluetooth and Local Network. The Mac menu selects one paired audio device. The iPhone searches via Bonjour and uses a Core Bluetooth GATT service when the local connection is unavailable. Both transports carry authenticated, encrypted messages with a 30 second clock tolerance and in-memory replay filtering. Neither requires a cloud account. The Mac must be awake with Dots running.


### Airdopes 311 Pro

Both apps have two manual controls. Disconnect from Mac closes only the selected Mac Bluetooth connection. No picker or shortcut runs. To listen on iPhone, select the earbuds manually in Settings → Bluetooth. The standalone Disconnect from Mac App Shortcut also issues only this command. The old Airdopes to iPhone shortcut is independent and is no longer launched by Dots.

Connect to Mac requests a Mac connection. When the iPhone audio route is Airdopes 311 Pro, Dots uses the existing Airdopes to Mac shortcut. This briefly turns iPhone Bluetooth off and back on, affecting all iPhone Bluetooth accessories. Keep that shortcut installed. When using the Mac menu, open iPhone Dots within 25 seconds if the phone holds the earbuds. If the phone is unavailable the Mac tries a direct connection.

Dots prefers the local network with Bluetooth LE fallback while in use. Background switch alerts are optional and maintain a Bluetooth LE connection. There are no automatic audio-start triggers. The existing Dynamic Island automation remains separate.
