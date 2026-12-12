import Flutter
import GameController
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    registerAppIconChannel(messenger: engineBridge.applicationRegistrar.messenger())
    registerStorageChannel(messenger: engineBridge.applicationRegistrar.messenger())
    observeGameControllers()
  }

  /// Downloaded cities (specs/cities.md v5 "Místo") can be fetched again, so their folder stays out
  /// of iCloud and Finder backups.
  private func registerStorageChannel(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "metropole/storage", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard call.method == "excludeFromBackup", let path = call.arguments as? String else {
        result(FlutterMethodNotImplemented)
        return
      }
      var url = URL(fileURLWithPath: path, isDirectory: true)
      var values = URLResourceValues()
      values.isExcludedFromBackup = true
      do {
        try url.setResourceValues(values)
        result(nil)
      } catch {
        result(FlutterError(code: "failed", message: error.localizedDescription, details: nil))
      }
    }
  }

  /// Game controllers (specs/gamepad.md, plans/M12_GAMEPAD.md "Systémová gesta"): Menu and Options
  /// always reach the app (the system may still run its gesture). Home and Capture are never
  /// touched: they belong to the system and the controller maker's app.
  private func observeGameControllers() {
    NotificationCenter.default.addObserver(
      forName: .GCControllerDidConnect, object: nil, queue: .main
    ) { note in
      if let controller = note.object as? GCController {
        AppDelegate.receiveMenuButtons(controller)
      }
    }
    // Controllers connected before launch send no notification.
    for controller in GCController.controllers() {
      AppDelegate.receiveMenuButtons(controller)
    }
  }

  private static func receiveMenuButtons(_ controller: GCController) {
    guard #available(iOS 14.0, *), let pad = controller.extendedGamepad else { return }
    pad.buttonMenu.preferredSystemGestureState = .alwaysReceive
    pad.buttonOptions?.preferredSystemGestureState = .alwaysReceive
  }

  /// App icon colour mode (specs/appicon.md "F na iOS"): `sunset` is the primary icon, the other
  /// modes are the alternate icons `AppIcon-<mode>` of the asset catalog. iOS shows its own alert
  /// after a change.
  private static let iconModes = ["day", "night", "sunset", "teal", "japan"]
  private static let iconDefault = "sunset"

  private func registerAppIconChannel(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "metropole/app_icon", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard call.method == "set" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let mode = call.arguments as? String, AppDelegate.iconModes.contains(mode) else {
        result(FlutterError(code: "unknown_mode", message: "Unknown app icon mode", details: nil))
        return
      }
      let name: String? = mode == AppDelegate.iconDefault ? nil : "AppIcon-\(mode)"
      let app = UIApplication.shared
      if app.alternateIconName == name {
        result(true)
        return
      }
      guard app.supportsAlternateIcons else {
        result(FlutterError(code: "unsupported", message: "Alternate icons are not supported", details: nil))
        return
      }
      app.setAlternateIconName(name) { error in
        // The completion handler may run off the main queue; Flutter results must not.
        DispatchQueue.main.async {
          if let error = error {
            result(FlutterError(code: "rejected", message: error.localizedDescription, details: nil))
          } else {
            result(true)
          }
        }
      }
    }
  }
}
