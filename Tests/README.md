# Dots control checks

With Dots running on the Mac, from the Dots directory use

```sh
swiftc Tests/main.swift Island/Bluetooth-Island/Views/{Link,LocalKey}.swift -o "$TMPDIR/DotsProbe"
"$TMPDIR/DotsProbe" '?'
```

The probe first checks packet size, authentication failure after a byte change, replay rejection, and malformed input. Without an argument it stops there. The ? argument reads the Mac status over Bonjour TCP. M asks for a Mac connection and F releases it, both affecting the actual selected accessory. R indicates a pending connection. Keep the generated probe private because it contains the personal pairing secret.

For hardware tests check `Dots.app/Contents/MacOS/Dots --check` against the actual audio output list before and after each transition. Test the iPhone with Dots in front and each automatic option disabled. Verify the displayed transport and confirm the connection in Bluetooth settings on the receiving device. A Mac release by itself is insufficient evidence of an iPhone connection.

The optional MenuTest.swift helper runs only when built with -D DOTS_HARDWARE_TEST and included as a source. It sends a real NSMenuItem action using its registered target when the current user's temporary DotsMenuTest/request file contains Connect to Mac or Disconnect from Mac with no newline. Inspect the status file in the same folder. The --ble-only launch argument in this test build disables the TCP listener. The installed regular build excludes the helper and the test flag.
