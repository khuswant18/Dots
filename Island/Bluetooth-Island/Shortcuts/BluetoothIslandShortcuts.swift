//
//  BluetoothIslandShortcuts.swift
//  Bluetooth-Island
//
//  Shortcuts provider for App Intents
//

import AppIntents

/// Shortcuts provider that exposes app intents to the Shortcuts app
struct BluetoothIslandShortcuts: AppShortcutsProvider {
  static var appShortcuts: [AppShortcut] = [
    AppShortcut(
      intent: DisconnectMacIntent(),
      phrases: ["Disconnect my earbuds from Mac with \(.applicationName)"],
      shortTitle: "Disconnect from Mac",
      systemImageName: "minus.circle"
    ),
    AppShortcut(
      intent: AirdopesIntent(),
      phrases: [
        "Show \(.applicationName) notification",
        "Display in Dynamic Island with \(.applicationName)",
        "Trigger \(.applicationName) Live Activity",
      ],
      shortTitle: "Airdopes Island",
      systemImageName: "iphone.gen3.radiowaves.left.and.right"
    ),
  ]
}
