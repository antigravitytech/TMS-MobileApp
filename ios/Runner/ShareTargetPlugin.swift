import Flutter
import Intents
import UIKit

/// The platform side of lib/core/services/share_target_service.dart.
///
/// The share extension saves each share in the App Group container
/// (`SharedContent/<id>/share.json` and its files); this moves them into the
/// app's own temporary folder and hands them to Flutter. Chats are offered in
/// the share sheet by donating `INSendMessageIntent` interactions.
final class ShareTargetPlugin: NSObject, FlutterPlugin, FlutterStreamHandler {
  static let appGroup = "group.com.antigravitygroup.sabi-pipu-tms"
  private static let inboxFolder = "SharedContent"
  private static let localFolder = "shared_content"
  private static let manifestName = "share.json"
  private static let serviceName = "Sabi Pipu"
  private static let maxAvatarBytes = 2_000_000

  private var sink: FlutterEventSink?
  private var activeObserver: NSObjectProtocol?

  static func register(with registrar: FlutterPluginRegistrar) {
    let instance = ShareTargetPlugin()
    let methods = FlutterMethodChannel(
      name: "com.antigravitygroup.sabi_pipu_tms/share_target",
      binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(instance, channel: methods)
    let events = FlutterEventChannel(
      name: "com.antigravitygroup.sabi_pipu_tms/share_target/events",
      binaryMessenger: registrar.messenger())
    events.setStreamHandler(instance)
    // The extension opens the app; anything it saved is handed over then.
    instance.activeObserver = NotificationCenter.default.addObserver(
      forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main
    ) { [weak instance] _ in
      instance?.flush()
    }
  }

  deinit {
    if let activeObserver { NotificationCenter.default.removeObserver(activeObserver) }
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let arguments = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "takePendingShares":
      result(Self.takePending())
    case "publishContactShortcut":
      guard let id = arguments["contactId"] as? String, !id.isEmpty,
        let fullName = arguments["fullName"] as? String, !fullName.isEmpty
      else {
        result(Self.invalid("contactId and fullName are required"))
        return
      }
      let shortName = (arguments["shortName"] as? String).flatMap { $0.isEmpty ? nil : $0 }
      let group = arguments["group"] as? Bool ?? false
      Self.loadAvatar(arguments["avatar"] as? String) { image in
        Self.donate(id: id, shortName: shortName, fullName: fullName, image: image, group: group) {
          error in
          DispatchQueue.main.async {
            result(
              error == nil
                ? nil : FlutterError(code: "donation_failed", message: nil, details: nil))
          }
        }
      }
    case "removeContactShortcut":
      guard let id = arguments["contactId"] as? String, !id.isEmpty else {
        result(Self.invalid("contactId is required"))
        return
      }
      INInteraction.delete(with: id) { _ in DispatchQueue.main.async { result(nil) } }
    case "removeAllContactShortcuts":
      INInteraction.deleteAll { _ in DispatchQueue.main.async { result(nil) } }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink)
    -> FlutterError?
  {
    sink = events
    flush()
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    sink = nil
    return nil
  }

  private func flush() {
    guard let sink else { return }
    for share in Self.takePending() { sink(share) }
  }

  private static func invalid(_ message: String) -> FlutterError {
    FlutterError(code: "invalid_arguments", message: message, details: nil)
  }

  // MARK: Shares from the extension

  /// Every finished share, oldest first. Each is returned once.
  static func takePending() -> [[String: Any]] {
    let files = FileManager.default
    guard
      let container = files.containerURL(forSecurityApplicationGroupIdentifier: appGroup)
    else { return [] }
    let inbox = container.appendingPathComponent(inboxFolder, isDirectory: true)
    let local = files.temporaryDirectory.appendingPathComponent(localFolder, isDirectory: true)
    prune(local)
    guard
      let folders = try? files.contentsOfDirectory(
        at: inbox, includingPropertiesForKeys: [.creationDateKey], options: [.skipsHiddenFiles])
    else { return [] }
    var shares: [(Date, [String: Any])] = []
    for folder in folders {
      let created =
        (try? folder.resourceValues(forKeys: [.creationDateKey]).creationDate) ?? .distantPast
      guard
        let data = try? Data(contentsOf: folder.appendingPathComponent(manifestName)),
        let manifest = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
        let id = manifest["id"] as? String
      else {
        // The extension writes the manifest last; an old folder without one
        // was abandoned.
        if created < Date().addingTimeInterval(-3600) { try? files.removeItem(at: folder) }
        continue
      }
      let target = local.appendingPathComponent(folder.lastPathComponent, isDirectory: true)
      do {
        try files.createDirectory(at: local, withIntermediateDirectories: true)
        try? files.removeItem(at: target)
        try files.moveItem(at: folder, to: target)
      } catch {
        try? files.removeItem(at: folder)
        continue
      }
      try? files.removeItem(at: target.appendingPathComponent(manifestName))
      let shared = (manifest["files"] as? [[String: Any]] ?? []).compactMap {
        file -> [String: Any]? in
        guard let relative = file["file"] as? String else { return nil }
        let url = target.appendingPathComponent(relative)
        guard files.fileExists(atPath: url.path) else { return nil }
        return [
          "path": url.path,
          "name": file["name"] as? String ?? url.lastPathComponent,
          "mimeType": file["mimeType"] as? String ?? "application/octet-stream",
          "size": file["size"] as? Int ?? 0,
        ]
      }
      let contact: Any = (manifest["contactId"] as? String).map { $0 as Any } ?? NSNull()
      shares.append(
        (
          created,
          [
            "id": id, "contactId": contact, "text": manifest["text"] as? String ?? "",
            "files": shared,
          ]
        ))
    }
    return shares.sorted { $0.0 < $1.0 }.map { $0.1 }
  }

  /// Shares not sent within a day are deleted.
  private static func prune(_ folder: URL) {
    let files = FileManager.default
    let cutoff = Date().addingTimeInterval(-86_400)
    let items =
      (try? files.contentsOfDirectory(
        at: folder, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
    for item in items {
      let modified =
        (try? item.resourceValues(forKeys: [.contentModificationDateKey])
          .contentModificationDate) ?? .distantPast
      if modified < cutoff { try? files.removeItem(at: item) }
    }
  }

  // MARK: Share sheet suggestions

  private static func loadAvatar(_ raw: String?, completion: @escaping (INImage?) -> Void) {
    guard let raw, !raw.isEmpty else { return completion(nil) }
    if raw.hasPrefix("https://"), let url = URL(string: raw) {
      let request = URLRequest(url: url, timeoutInterval: 5)
      URLSession.shared.dataTask(with: request) { data, response, _ in
        let succeeded = (response as? HTTPURLResponse).map { (200..<300).contains($0.statusCode) }
        guard succeeded == true, let data, data.count <= maxAvatarBytes else {
          return completion(nil)
        }
        completion(INImage(imageData: data))
      }.resume()
      return
    }
    let encoded = raw.components(separatedBy: "base64,").last ?? raw
    completion(
      Data(base64Encoded: encoded, options: .ignoreUnknownCharacters).map {
        INImage(imageData: $0)
      })
  }

  /// Tells the system a message went to the chat, so it ranks in the share
  /// sheet's suggestions. The conversation id comes back to the extension.
  private static func donate(
    id: String, shortName: String?, fullName: String, image: INImage?, group: Bool,
    completion: @escaping (Error?) -> Void
  ) {
    var names = PersonNameComponents()
    names.nickname = shortName
    let person = INPerson(
      personHandle: INPersonHandle(value: id, type: .unknown),
      nameComponents: group ? nil : names,
      displayName: fullName,
      image: image,
      contactIdentifier: nil,
      customIdentifier: id)
    let intent = INSendMessageIntent(
      recipients: [person],
      outgoingMessageType: .outgoingMessageText,
      content: nil,
      speakableGroupName: group ? INSpeakableString(spokenPhrase: fullName) : nil,
      conversationIdentifier: id,
      serviceName: serviceName,
      sender: nil,
      attachments: nil)
    if group, let image {
      intent.setImage(image, forParameterNamed: \.speakableGroupName)
    }
    let interaction = INInteraction(intent: intent, response: nil)
    interaction.direction = .outgoing
    interaction.groupIdentifier = id
    interaction.donate(completion: completion)
  }
}
