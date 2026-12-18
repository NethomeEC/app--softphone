import Cocoa
import FlutterMacOS
import UserNotifications

class MainFlutterWindow: NSWindow {
  private var callAlerts: IncomingCallAlerts?

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    self.contentViewController = flutterViewController
    // Ancho suficiente para los dos paneles (lista + marcador) y alto para el teclado completo.
    self.setContentSize(NSSize(width: 960, height: 680))
    self.contentMinSize = NSSize(width: 360, height: 520)
    self.center()

    RegisterGeneratedPlugins(registry: flutterViewController)
    callAlerts = IncomingCallAlerts(
      messenger: flutterViewController.engine.binaryMessenger, window: self)

    super.awakeFromNib()
  }
}

/// Canal `librevoice/system` en macOS: avisa de la llamada entrante aunque la ventana esté
/// minimizada o detrás de otra app (ventana al frente, rebote en el Dock y notificación con
/// Contestar/Rechazar). El timbre lo pone el motor SIP. Los métodos de CallKit/ConnectionService
/// que no aplican aquí responden "no implementado" y Dart los ignora.
final class IncomingCallAlerts: NSObject, UNUserNotificationCenterDelegate {
  private static let category = "INCOMING_CALL"
  private static let answerAction = "ANSWER"
  private static let declineAction = "DECLINE"

  private let channel: FlutterMethodChannel
  private weak var window: NSWindow?
  private var attentionRequest: Int?
  private var shownCall: Int?

  init(messenger: FlutterBinaryMessenger, window: NSWindow) {
    channel = FlutterMethodChannel(name: "librevoice/system", binaryMessenger: messenger)
    self.window = window
    super.init()
    UNUserNotificationCenter.current().delegate = self
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result) ?? result(nil)
    }
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    let callId = (args["callId"] as? NSNumber)?.intValue ?? -1
    switch call.method {
    case "init":
      UNUserNotificationCenter.current().requestAuthorization(options: [.alert]) { _, _ in }
      result(["dnsServers": [String]()])
    case "reportIncoming":
      showIncoming(
        callId: callId,
        number: args["number"] as? String ?? "",
        name: args["name"] as? String,
        labels: args["labels"] as? [String: String] ?? [:])
      result(nil)
    case "reportConnected", "reportEnded":
      dismiss(callId: callId)
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func showIncoming(callId: Int, number: String, name: String?, labels: [String: String]) {
    dismiss(callId: shownCall ?? callId)
    shownCall = callId

    // La ventana aparece delante sin quitar el foco a la app en uso; el Dock rebota hasta que
    // el usuario vuelva a LibreVoice.
    if let window {
      if window.isMiniaturized { window.deminiaturize(nil) }
      window.orderFrontRegardless()
    }
    attentionRequest = NSApp.requestUserAttention(.criticalRequest)

    let center = UNUserNotificationCenter.current()
    let answer = UNNotificationAction(
      identifier: Self.answerAction, title: labels["answer"] ?? "Answer", options: [.foreground])
    let decline = UNNotificationAction(
      identifier: Self.declineAction, title: labels["decline"] ?? "Decline",
      options: [.destructive])
    center.setNotificationCategories([
      UNNotificationCategory(
        identifier: Self.category, actions: [answer, decline], intentIdentifiers: [], options: [])
    ])

    let content = UNMutableNotificationContent()
    content.title = labels["title"] ?? "Incoming call"
    if let name, !name.isEmpty, name != number {
      content.body = "\(name) · \(number)"
    } else {
      content.body = number
    }
    content.categoryIdentifier = Self.category
    content.userInfo = ["callId": callId]
    center.add(
      UNNotificationRequest(identifier: Self.identifier(callId), content: content, trigger: nil))
  }

  private func dismiss(callId: Int) {
    let id = Self.identifier(callId)
    let center = UNUserNotificationCenter.current()
    center.removePendingNotificationRequests(withIdentifiers: [id])
    center.removeDeliveredNotifications(withIdentifiers: [id])
    if shownCall == callId { shownCall = nil }
    if let attentionRequest {
      NSApp.cancelUserAttentionRequest(attentionRequest)
      self.attentionRequest = nil
    }
  }

  private static func identifier(_ callId: Int) -> String { "call-\(callId)" }

  private func bringToFront() {
    NSApp.activate(ignoringOtherApps: true)
    if let window {
      if window.isMiniaturized { window.deminiaturize(nil) }
      window.makeKeyAndOrderFront(nil)
    }
  }

  // MARK: UNUserNotificationCenterDelegate

  func userNotificationCenter(
    _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    // Con LibreVoice delante ya se ve la pantalla de llamada.
    DispatchQueue.main.async {
      completionHandler(NSApp.isActive ? [] : [.banner, .list])
    }
  }

  func userNotificationCenter(
    _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
    withCompletionHandler completionHandler: @escaping () -> Void
  ) {
    let info = response.notification.request.content.userInfo
    let callId = (info["callId"] as? NSNumber)?.intValue ?? -1
    let action = response.actionIdentifier
    DispatchQueue.main.async { [self] in
      switch action {
      case Self.answerAction:
        bringToFront()
        channel.invokeMethod("answer", arguments: ["callId": callId])
      case Self.declineAction:
        channel.invokeMethod("end", arguments: ["callId": callId])
      default:
        bringToFront()
      }
      completionHandler()
    }
  }
}
