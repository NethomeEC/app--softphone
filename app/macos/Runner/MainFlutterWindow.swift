import Cocoa
import FlutterMacOS
import UserNotifications

class MainFlutterWindow: NSWindow {
  private var callAlerts: IncomingCallAlerts?

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    self.contentViewController = flutterViewController
    // Ventana estrecha: se suele dejar abierta junto al navegador mientras se trabaja.
    self.setContentSize(NSSize(width: 420, height: 680))
    self.contentMinSize = NSSize(width: 360, height: 520)
    self.center()

    RegisterGeneratedPlugins(registry: flutterViewController)
    callAlerts = IncomingCallAlerts(
      messenger: flutterViewController.engine.binaryMessenger, window: self)

    super.awakeFromNib()
  }
}

/// Canal `librevoice/system` en macOS: avisa de la llamada entrante aunque la ventana esté
/// minimizada, detrás de otra app o en otro escritorio (tarjeta con Contestar/Rechazar encima de
/// todo, ventana al frente, rebote en el Dock y notificación). El timbre lo pone el motor SIP. Los métodos de CallKit/ConnectionService
/// que no aplican aquí responden "no implementado" y Dart los ignora.
final class IncomingCallAlerts: NSObject, UNUserNotificationCenterDelegate {
  private static let category = "INCOMING_CALL"
  private static let answerAction = "ANSWER"
  private static let declineAction = "DECLINE"

  private let channel: FlutterMethodChannel
  private weak var window: NSWindow?
  private var attentionRequest: Int?
  private var shownCall: Int?
  /// Tarjeta de la llamada que suena. A la vista solo mientras la app no está en primer plano.
  private var panel: IncomingCallPanel?

  init(messenger: FlutterBinaryMessenger, window: NSWindow) {
    channel = FlutterMethodChannel(name: "librevoice/system", binaryMessenger: messenger)
    self.window = window
    super.init()
    UNUserNotificationCenter.current().delegate = self
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result) ?? result(nil)
    }
    for name in [NSApplication.didBecomeActiveNotification, NSApplication.didResignActiveNotification] {
      NotificationCenter.default.addObserver(
        self, selector: #selector(updatePanel), name: name, object: nil)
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

    let caller = name.flatMap { $0.isEmpty || $0 == number ? nil : $0 }
    panel = IncomingCallPanel(
      title: labels["title"] ?? "Incoming call", caller: caller ?? number,
      detail: caller == nil ? nil : number,
      answer: labels["answer"] ?? "Answer", decline: labels["decline"] ?? "Decline",
      onAnswer: { [weak self] in self?.answer(callId) },
      onDecline: { [weak self] in self?.decline(callId) })
    updatePanel()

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
    content.body = caller.map { "\($0) · \(number)" } ?? number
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
    panel?.orderOut(nil)
    panel = nil
    if let attentionRequest {
      NSApp.cancelUserAttentionRequest(attentionRequest)
      self.attentionRequest = nil
    }
  }

  private static func identifier(_ callId: Int) -> String { "call-\(callId)" }

  /// Con la app delante ya se ve la pantalla de llamada; si se cambia a otra app mientras suena,
  /// la tarjeta vuelve.
  @objc private func updatePanel() {
    if NSApp.isActive { panel?.orderOut(nil) } else { panel?.present() }
  }

  private func answer(_ callId: Int) {
    bringToFront()
    channel.invokeMethod("answer", arguments: ["callId": callId])
  }

  private func decline(_ callId: Int) {
    channel.invokeMethod("end", arguments: ["callId": callId])
  }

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
        answer(callId)
      case Self.declineAction:
        decline(callId)
      default:
        bringToFront()
      }
      completionHandler()
    }
  }
}

/// Tarjeta de llamada entrante, encima de todo y sin quitar el foco a la app en uso. Es un panel que
/// no activa la app porque es la única ventana que macOS deja aparecer sobre otra app a pantalla
/// completa; tampoco depende del permiso de notificaciones ni de los modos de concentración.
final class IncomingCallPanel: NSPanel {
  private let onAnswer: () -> Void
  private let onDecline: () -> Void

  init(
    title: String, caller: String, detail: String?, answer: String, decline: String,
    onAnswer: @escaping () -> Void, onDecline: @escaping () -> Void
  ) {
    self.onAnswer = onAnswer
    self.onDecline = onDecline
    super.init(
      contentRect: .zero, styleMask: [.titled, .fullSizeContentView, .nonactivatingPanel],
      backing: .buffered, defer: false)
    self.title = title
    titleVisibility = .hidden
    titlebarAppearsTransparent = true
    isMovableByWindowBackground = true
    isReleasedWhenClosed = false
    level = .statusBar
    collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    hidesOnDeactivate = false
    canHide = false
    becomesKeyOnlyIfNeeded = true

    let texts = NSStackView(views: [
      Self.label(title, font: .systemFont(ofSize: 12), color: .secondaryLabelColor),
      Self.label(caller, font: .systemFont(ofSize: 17, weight: .semibold), color: .labelColor),
    ])
    if let detail {
      texts.addArrangedSubview(
        Self.label(detail, font: .systemFont(ofSize: 13), color: .secondaryLabelColor))
    }
    texts.orientation = .vertical
    texts.alignment = .leading
    texts.spacing = 2

    let buttons = NSStackView(views: [
      CallButton(
        decline, color: NSColor(srgbRed: 0.78, green: 0.16, blue: 0.16, alpha: 1), target: self,
        action: #selector(declineCall)),
      CallButton(
        answer, color: NSColor(srgbRed: 0.11, green: 0.49, blue: 0.22, alpha: 1), target: self,
        action: #selector(answerCall)),
    ])
    buttons.distribution = .fillEqually
    buttons.spacing = 10

    let content = NSStackView(views: [texts, buttons])
    content.orientation = .vertical
    content.alignment = .leading
    content.spacing = 14
    content.edgeInsets = NSEdgeInsets(top: 16, left: 18, bottom: 16, right: 18)
    content.translatesAutoresizingMaskIntoConstraints = false

    let background = NSVisualEffectView()
    background.material = .popover
    background.state = .active
    background.addSubview(content)
    NSLayoutConstraint.activate([
      content.topAnchor.constraint(equalTo: background.topAnchor),
      content.bottomAnchor.constraint(equalTo: background.bottomAnchor),
      content.leadingAnchor.constraint(equalTo: background.leadingAnchor),
      content.trailingAnchor.constraint(equalTo: background.trailingAnchor),
      content.widthAnchor.constraint(equalToConstant: 320),
      buttons.widthAnchor.constraint(equalTo: content.widthAnchor, constant: -36),
      texts.widthAnchor.constraint(equalTo: buttons.widthAnchor),
    ])
    contentView = background
    setContentSize(background.fittingSize)
  }

  /// Arriba y al centro de la pantalla en uso (a la derecha van las notificaciones).
  func present() {
    let mouse = NSEvent.mouseLocation
    let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
    if !isVisible, let area = screen?.visibleFrame {
      setFrameTopLeftPoint(NSPoint(x: area.midX - frame.width / 2, y: area.maxY - 16))
    }
    orderFrontRegardless()
  }

  @objc private func answerCall() { onAnswer() }
  @objc private func declineCall() { onDecline() }

  /// Botón con su color siempre: macOS deja en gris los suyos (`bezelColor`) en una ventana que no
  /// es la activa, y esta nunca lo es.
  private final class CallButton: NSButton {
    private var color = NSColor.clear

    convenience init(_ title: String, color: NSColor, target: AnyObject, action: Selector) {
      self.init(title: title, target: target, action: action)
      self.color = color
      isBordered = false
      attributedTitle = NSAttributedString(
        string: title,
        attributes: [
          .foregroundColor: NSColor.white, .font: NSFont.systemFont(ofSize: 14, weight: .medium),
        ])
      heightAnchor.constraint(equalToConstant: 32).isActive = true
    }

    /// El primer clic ya cuenta, aunque se esté usando otra app.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func draw(_ dirtyRect: NSRect) {
      let fill = isHighlighted ? color.blended(withFraction: 0.25, of: .black) ?? color : color
      fill.setFill()
      NSBezierPath(roundedRect: bounds, xRadius: 8, yRadius: 8).fill()
      super.draw(dirtyRect)
    }
  }

  private static func label(_ text: String, font: NSFont, color: NSColor) -> NSTextField {
    let label = NSTextField(labelWithString: text)
    label.font = font
    label.textColor = color
    label.lineBreakMode = .byTruncatingTail
    label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    return label
  }
}
