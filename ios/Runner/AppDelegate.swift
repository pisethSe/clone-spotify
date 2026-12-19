import Flutter
import UIKit
import UserNotifications

private final class DownloadAlertDelegate: NSObject, UNUserNotificationCenterDelegate {
  var openActivity: (() -> Void)?

  func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    if response.actionIdentifier == UNNotificationDefaultActionIdentifier,
       response.notification.request.content.userInfo["destination"] as? String == "activity" {
      DispatchQueue.main.async { [weak self] in self?.openActivity?() }
    }
    completionHandler()
  }

  func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    completionHandler([.banner, .list])
  }
}

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var store: SidewaveStore?
  private var mixer: SidewaveMixer?
  private let downloadAlerts = DownloadAlertDelegate()
  private var pushChannel: FlutterMethodChannel?
  private var pendingToken: FlutterResult?
  private var registrationID = UUID()
  private var pendingOpen = false
  private var listening = false

  override func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
    super.application(application, didRegisterForRemoteNotificationsWithDeviceToken: deviceToken)
    let result = pendingToken
    pendingToken = nil
    result?(deviceToken.map { String(format: "%02x", $0) }.joined())
  }

  override func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
    super.application(application, didFailToRegisterForRemoteNotificationsWithError: error)
    let result = pendingToken
    pendingToken = nil
    result?(FlutterError(code: "registration", message: "Unable to register this iPhone.", details: nil))
  }

  private func registerPush(request: Bool, result: @escaping FlutterResult) {
    guard pendingToken == nil else {
      result(FlutterError(code: "busy", message: "Registration already in progress.", details: nil))
      return
    }
    let center = UNUserNotificationCenter.current()
    let next: (Bool) -> Void = { [weak self] granted in
      DispatchQueue.main.async {
        guard let self = self, granted, self.pendingToken == nil else { result(nil); return }
        let registration = UUID()
        self.registrationID = registration
        self.pendingToken = result
        UIApplication.shared.registerForRemoteNotifications()
        DispatchQueue.main.asyncAfter(deadline: .now() + 12) { [weak self] in
          guard let self = self, self.registrationID == registration, let callback = self.pendingToken else { return }
          self.pendingToken = nil
          callback(FlutterError(code: "timeout", message: "Registration timed out.", details: nil))
        }
      }
    }
    if request {
      center.requestAuthorization(options: [.alert, .sound]) { allowed, _ in next(allowed) }
    } else {
      center.getNotificationSettings { settings in next(settings.authorizationStatus == .authorized) }
    }
  }

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    downloadAlerts.openActivity = { [weak self] in
      guard let self = self else { return }
      if self.listening { self.pushChannel?.invokeMethod("activity", arguments: nil) }
      else { self.pendingOpen = true }
    }
    UNUserNotificationCenter.current().delegate = downloadAlerts
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let routes = engineBridge.pluginRegistry.registrar(forPlugin: "SidewaveAudioRoute") {
      routes.register(AudioRouteFactory(), withId: AudioRouteFactory.identifier)
      // Resolve bundled covers once. The lock screen never needs a network request.
      var paths = [String: String]()
      for n in 0..<16 {
        let key = routes.lookupKey(forAsset: "assets/art/cover\(n).jpg")
        paths[String(n)] = Bundle.main.path(forResource: key, ofType: nil)
      }
      let artwork = FlutterMethodChannel(name: "app.sidewave/artwork", binaryMessenger: routes.messenger())
      artwork.setMethodCallHandler { [paths] call, result in
        if call.method == "coverFiles" {
          result(paths)
        } else {
          result(FlutterMethodNotImplemented)
        }
      }
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "SidewaveStore") {
      let messenger = registrar.messenger()
      let music = FlutterMethodChannel(name: "app.sidewave/music", binaryMessenger: messenger)
      music.setMethodCallHandler { call, result in
        guard call.method == "open" else {
          result(FlutterMethodNotImplemented)
          return
        }
        guard let raw = call.arguments as? String,
              let url = URL(string: raw), url.scheme == "https",
              url.host == "music.apple.com", url.user == nil, url.port == nil else {
          result(false)
          return
        }
        UIApplication.shared.open(url, options: [:]) { success in result(success) }
      }
      mixer = SidewaveMixer(messenger: messenger)
      pushChannel = FlutterMethodChannel(name: "app.sidewave/push", binaryMessenger: messenger)
      pushChannel?.setMethodCallHandler { [weak self] call, result in
        guard let self = self else { result(nil); return }
        switch call.method {
        case "ready":
          self.listening = true
          result(self.pendingOpen)
          self.pendingOpen = false
        case "register", "refresh": self.registerPush(request: call.method == "register", result: result)
        default: result(FlutterMethodNotImplemented)
        }
      }
      let files = FlutterMethodChannel(name: "app.sidewave/files", binaryMessenger: messenger)
      files.setMethodCallHandler { call, result in
        guard call.method == "share", let path = call.arguments as? String else {
          result(FlutterMethodNotImplemented)
          return
        }
        DispatchQueue.main.async {
          let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
          guard var presenter = scene?.windows.first(where: { $0.isKeyWindow })?.rootViewController else {
            result(FlutterError(code: "window", message: "Unable to present share sheet", details: nil))
            return
          }
          while let presented = presenter.presentedViewController { presenter = presented }
          let url = URL(fileURLWithPath: path)
          let sheet = UIActivityViewController(activityItems: [url], applicationActivities: nil)
          if let popover = sheet.popoverPresentationController {
            popover.sourceView = presenter.view
            popover.sourceRect = CGRect(x: presenter.view.bounds.midX, y: presenter.view.bounds.midY, width: 1, height: 1)
          }
          sheet.completionWithItemsHandler = { _, completed, _, error in
            result(completed && error == nil)
          }
          presenter.present(sheet, animated: true)
        }
      }
      let alerts = FlutterMethodChannel(name: "app.sidewave/download-alerts", binaryMessenger: messenger)
      alerts.setMethodCallHandler { call, result in
        let center = UNUserNotificationCenter.current()
        switch call.method {
        case "request":
          center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            DispatchQueue.main.async { result(granted) }
          }
        case "saved":
          guard let title = call.arguments as? String else { result(nil); return }
          let content = UNMutableNotificationContent()
          content.title = "Download complete"
          content.body = "\(title) is available offline."
          let alert = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
          center.add(alert) { _ in DispatchQueue.main.async { result(nil) } }
        default: result(FlutterMethodNotImplemented)
        }
      }
      Task { @MainActor [weak self] in
        self?.store = SidewaveStore(messenger: messenger)
      }
    }
  }
}
