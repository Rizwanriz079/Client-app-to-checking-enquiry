import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self as? UNUserNotificationCenterDelegate
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "RidgeIcon") else { return }
    let channel = FlutterMethodChannel(name: "ridge/icon", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { call, result in
      guard call.method == "set", let name = call.arguments as? String,
            ["Teal", "Black", "White", "Atlantic", "Terracotta"].contains(name) else {
        result(FlutterMethodNotImplemented)
        return
      }
      DispatchQueue.main.async {
        let app = UIApplication.shared
        let alternate = name == "Teal" ? nil : "Ridge" + name
        guard app.supportsAlternateIcons else {
          result(FlutterError(code: "unsupported", message: "Alternate icons unavailable", details: nil))
          return
        }
        if app.alternateIconName == alternate { result(nil); return }
        app.setAlternateIconName(alternate) { error in
          DispatchQueue.main.async {
            if let error = error {
              result(FlutterError(code: "icon", message: error.localizedDescription, details: nil))
            } else { result(nil) }
          }
        }
      }
    }
  }
}
