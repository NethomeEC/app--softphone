import AVFoundation
import CallKit
import Flutter
import Network
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var callKit: CallKitBridge?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "LibreVoiceCallKit") {
      callKit = CallKitBridge(messenger: registrar.messenger())
    }
  }
}

/// Puente entre Dart (canal `librevoice/system`) y CallKit: pantalla de llamada del sistema,
/// sesión de audio (altavoz, Bluetooth) y cambios de red. En iOS sólo se reciben llamadas con
/// la app abierta (no hay PushKit).
final class CallKitBridge: NSObject, CXProviderDelegate {
  private let channel: FlutterMethodChannel
  private let provider: CXProvider
  private let callController = CXCallController()
  private var uuids: [Int: UUID] = [:]
  private var callIds: [UUID: Int] = [:]
  private var outgoing: Set<Int> = []
  private let pathMonitor = NWPathMonitor()
  private var lastInterfaces: [String] = []

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "librevoice/system", binaryMessenger: messenger)
    let config = CXProviderConfiguration()
    config.supportsVideo = false
    config.maximumCallGroups = 1
    config.maximumCallsPerCallGroup = 1
    config.supportedHandleTypes = [.generic, .phoneNumber]
    config.includesCallsInRecents = true
    provider = CXProvider(configuration: config)
    super.init()
    provider.setDelegate(self, queue: nil)
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result)
    }
    NotificationCenter.default.addObserver(
      self, selector: #selector(routeChanged),
      name: AVAudioSession.routeChangeNotification, object: nil)
    pathMonitor.pathUpdateHandler = { [weak self] path in
      let names = path.availableInterfaces.map(\.name)
      DispatchQueue.main.async { self?.networkUpdated(names, satisfied: path.status == .satisfied) }
    }
    pathMonitor.start(queue: DispatchQueue(label: "librevoice.network"))
  }

  // MARK: Dart -> sistema

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    let callId = (args["callId"] as? NSNumber)?.intValue ?? -1
    switch call.method {
    case "init":
      configureAudioSession()
      result(nil)
    case "reportIncoming":
      reportIncoming(callId, number: args["number"] as? String ?? "", name: args["name"] as? String)
      result(nil)
    case "reportOutgoing":
      reportOutgoing(callId, number: args["number"] as? String ?? "")
      result(nil)
    case "reportConnected":
      if let uuid = uuids[callId], outgoing.contains(callId) {
        provider.reportOutgoingCall(with: uuid, connectedAt: Date())
      }
      result(nil)
    case "reportEnded":
      reportEnded(callId, reason: args["reason"] as? String ?? "remote")
      result(nil)
    case "reportHold":
      if let uuid = uuids[callId] {
        request(CXSetHeldCallAction(call: uuid, onHold: args["hold"] as? Bool ?? false))
      }
      result(nil)
    case "reportMuted":
      if let uuid = uuids[callId] {
        request(CXSetMutedCallAction(call: uuid, muted: args["mute"] as? Bool ?? false))
      }
      result(nil)
    case "setAudioRoute":
      setRoute(args["route"] as? String ?? "")
      result(nil)
    case "setBackgroundMode", "takePendingAnswer":
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func reportIncoming(_ callId: Int, number: String, name: String?) {
    let uuid = UUID()
    uuids[callId] = uuid
    callIds[uuid] = callId
    let update = CXCallUpdate()
    update.remoteHandle = CXHandle(type: .generic, value: number)
    update.localizedCallerName = (name?.isEmpty == false) ? name : number
    update.hasVideo = false
    update.supportsHolding = true
    update.supportsDTMF = true
    update.supportsGrouping = false
    update.supportsUngrouping = false
    provider.reportNewIncomingCall(with: uuid, update: update) { [weak self] error in
      guard let error else { return }
      // No permitido (No molestar, bloqueado…): la llamada SIP se rechaza.
      NSLog("LibreVoice reportNewIncomingCall: \(error)")
      self?.forget(uuid)
      self?.send("end", ["callId": callId])
    }
  }

  private func reportOutgoing(_ callId: Int, number: String) {
    let uuid = UUID()
    uuids[callId] = uuid
    callIds[uuid] = callId
    outgoing.insert(callId)
    let action = CXStartCallAction(call: uuid, handle: CXHandle(type: .generic, value: number))
    request(action)
  }

  private func reportEnded(_ callId: Int, reason: String) {
    guard let uuid = uuids[callId] else { return }
    switch reason {
    case "local", "rejected":
      // Colgada desde la app: se pide a CallKit para que cierre su interfaz.
      request(CXEndCallAction(call: uuid))
    default:
      let cause: CXCallEndedReason =
        switch reason {
        case "missed": .unanswered
        case "failed": .failed
        default: .remoteEnded
        }
      provider.reportCall(with: uuid, endedAt: Date(), reason: cause)
    }
    forget(uuid)
  }

  private func forget(_ uuid: UUID) {
    if let id = callIds.removeValue(forKey: uuid) {
      uuids.removeValue(forKey: id)
      outgoing.remove(id)
    }
  }

  private func request(_ action: CXCallAction) {
    callController.request(CXTransaction(action: action)) { error in
      if let error { NSLog("LibreVoice CallKit \(type(of: action)): \(error)") }
    }
  }

  private func send(_ method: String, _ args: [String: Any?]) {
    DispatchQueue.main.async { self.channel.invokeMethod(method, arguments: args) }
  }

  // MARK: CXProviderDelegate

  func providerDidReset(_ provider: CXProvider) {
    for (_, id) in callIds { send("end", ["callId": id]) }
    uuids.removeAll()
    callIds.removeAll()
    outgoing.removeAll()
  }

  func provider(_ provider: CXProvider, perform action: CXStartCallAction) {
    configureAudioSession()
    provider.reportOutgoingCall(with: action.callUUID, startedConnectingAt: Date())
    action.fulfill()
  }

  func provider(_ provider: CXProvider, perform action: CXAnswerCallAction) {
    configureAudioSession()
    if let id = callIds[action.callUUID] { send("answer", ["callId": id]) }
    action.fulfill()
  }

  func provider(_ provider: CXProvider, perform action: CXEndCallAction) {
    if let id = callIds[action.callUUID] { send("end", ["callId": id]) }
    forget(action.callUUID)
    action.fulfill()
  }

  func provider(_ provider: CXProvider, perform action: CXSetHeldCallAction) {
    if let id = callIds[action.callUUID] { send("hold", ["callId": id, "hold": action.isOnHold]) }
    action.fulfill()
  }

  func provider(_ provider: CXProvider, perform action: CXSetMutedCallAction) {
    if let id = callIds[action.callUUID] { send("mute", ["callId": id, "mute": action.isMuted]) }
    action.fulfill()
  }

  func provider(_ provider: CXProvider, perform action: CXPlayDTMFCallAction) {
    if let id = callIds[action.callUUID] { send("dtmf", ["callId": id, "digits": action.digits]) }
    action.fulfill()
  }

  func provider(_ provider: CXProvider, didActivate audioSession: AVAudioSession) {
    // El motor puede abrir el audio antes de esto: Dart lo reabre al recibir el aviso.
    send("audioActivated", [:])
    sendRoutes()
  }

  func provider(_ provider: CXProvider, didDeactivate audioSession: AVAudioSession) {}

  // MARK: Audio

  private func configureAudioSession() {
    let session = AVAudioSession.sharedInstance()
    do {
      try session.setCategory(.playAndRecord, mode: .voiceChat, options: [.allowBluetoothHFP])
    } catch {
      NSLog("LibreVoice audio session: \(error)")
    }
  }

  @objc private func routeChanged(_ note: Notification) {
    DispatchQueue.main.async { self.sendRoutes() }
  }

  private func sendRoutes() {
    guard !uuids.isEmpty else { return }
    let session = AVAudioSession.sharedInstance()
    let inputs = session.availableInputs ?? []
    var available: [String] = []
    if UIDevice.current.userInterfaceIdiom == .phone { available.append("earpiece") }
    available.append("speaker")
    let bluetooth = inputs.first { $0.portType == .bluetoothHFP }
    if bluetooth != nil { available.append("bluetooth") }
    if inputs.contains(where: { $0.portType == .headsetMic }) { available.append("headset") }
    let output = session.currentRoute.outputs.first?.portType
    let current: String? =
      switch output {
      case .builtInReceiver?: "earpiece"
      case .builtInSpeaker?: "speaker"
      case .bluetoothHFP?, .bluetoothA2DP?, .bluetoothLE?: "bluetooth"
      case .headphones?: "headset"
      default: nil
      }
    send("audioRoutes", [
      "current": current, "available": available, "bluetoothName": bluetooth?.portName,
    ])
  }

  private func setRoute(_ route: String) {
    let session = AVAudioSession.sharedInstance()
    do {
      if route == "speaker" {
        try session.overrideOutputAudioPort(.speaker)
      } else {
        try session.overrideOutputAudioPort(.none)
        let type: AVAudioSession.Port =
          switch route {
          case "bluetooth": .bluetoothHFP
          case "headset": .headsetMic
          default: .builtInMic
          }
        if let port = session.availableInputs?.first(where: { $0.portType == type }) {
          try session.setPreferredInput(port)
        }
      }
    } catch {
      NSLog("LibreVoice route \(route): \(error)")
    }
    sendRoutes()
  }

  // MARK: Red

  private func networkUpdated(_ interfaces: [String], satisfied: Bool) {
    defer { lastInterfaces = interfaces }
    guard satisfied, !lastInterfaces.isEmpty, interfaces != lastInterfaces else { return }
    send("networkChanged", [:])
  }
}
