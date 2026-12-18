import Intents
import UIKit
import UniformTypeIdentifiers

/// The "Sabi Pipu" entry in the share sheet. It saves what was shared in the
/// App Group container (`SharedContent/<id>/`, with `share.json` written last)
/// and opens the app, which picks the share up (ShareTargetPlugin.swift) and
/// opens the chat tapped in the share sheet, or "Send to" to choose one.
final class ShareViewController: UIViewController {
  private let appGroup = "group.com.antigravitygroup.sabi-pipu-tms"
  private let appURL = URL(string: "sabipipu://share")!
  /// A chat message takes up to ten files.
  private let maxFiles = 10

  private let status = UILabel()
  private let spinner = UIActivityIndicatorView(style: .medium)
  private let done = UIButton(type: .system)
  private var started = false

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .systemBackground
    status.text = NSLocalizedString(
      "share.preparing", value: "Preparing to share…", comment: "While shared items are saved")
    status.font = .preferredFont(forTextStyle: .body)
    status.adjustsFontForContentSizeCategory = true
    status.numberOfLines = 0
    status.textAlignment = .center
    done.setTitle(NSLocalizedString("share.done", value: "Done", comment: "Closes the sheet"), for: .normal)
    done.titleLabel?.font = .preferredFont(forTextStyle: .headline)
    done.isHidden = true
    done.addTarget(self, action: #selector(close), for: .touchUpInside)
    let stack = UIStackView(arrangedSubviews: [spinner, status, done])
    stack.axis = .vertical
    stack.alignment = .center
    stack.spacing = 16
    stack.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(stack)
    NSLayoutConstraint.activate([
      stack.centerYAnchor.constraint(equalTo: view.safeAreaLayoutGuide.centerYAnchor),
      stack.leadingAnchor.constraint(equalTo: view.layoutMarginsGuide.leadingAnchor),
      stack.trailingAnchor.constraint(equalTo: view.layoutMarginsGuide.trailingAnchor),
    ])
    spinner.startAnimating()
  }

  override func viewDidAppear(_ animated: Bool) {
    super.viewDidAppear(animated)
    guard !started else { return }
    started = true
    collect()
  }

  // MARK: Collecting

  private func collect() {
    let files = FileManager.default
    guard let context = extensionContext,
      let container = files.containerURL(forSecurityApplicationGroupIdentifier: appGroup)
    else { return fail() }
    let id = UUID().uuidString
    let folder = container.appendingPathComponent("SharedContent", isDirectory: true)
      .appendingPathComponent(id, isDirectory: true)
    do {
      try files.createDirectory(at: folder, withIntermediateDirectories: true)
    } catch {
      return fail()
    }
    // Set when a person or group was tapped in the share sheet.
    let contactId = (context.intent as? INSendMessageIntent)?.conversationIdentifier
    let providers = (context.inputItems as? [NSExtensionItem] ?? []).flatMap {
      $0.attachments ?? []
    }
    var items = [Int: SharedItem]()
    let lock = NSLock()
    let group = DispatchGroup()
    for (index, provider) in providers.enumerated() {
      group.enter()
      // Each item gets its own folder, so equal names can't collide.
      let store = ItemStore(
        folder: folder.appendingPathComponent("\(index)", isDirectory: true),
        relative: "\(index)")
      store.load(provider) { item in
        if let item {
          lock.lock()
          items[index] = item
          lock.unlock()
        }
        group.leave()
      }
    }
    group.notify(queue: .main) { [weak self] in
      self?.save(
        id: id, folder: folder, contactId: contactId,
        items: items.keys.sorted().compactMap { items[$0] })
    }
  }

  private func save(id: String, folder: URL, contactId: String?, items: [SharedItem]) {
    var texts = [String]()
    var files = [[String: Any]]()
    for item in items {
      switch item {
      case .text(let text):
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty, !texts.contains(trimmed) { texts.append(trimmed) }
      case .file(let relative, let name, let mimeType, let size):
        if files.count < maxFiles {
          files.append(["file": relative, "name": name, "mimeType": mimeType, "size": size])
        } else {
          try? FileManager.default.removeItem(at: folder.appendingPathComponent(relative))
        }
      }
    }
    guard !texts.isEmpty || !files.isEmpty || contactId != nil else {
      try? FileManager.default.removeItem(at: folder)
      return fail()
    }
    let manifest: [String: Any] = [
      "id": id,
      "contactId": contactId.map { $0 as Any } ?? NSNull(),
      "text": texts.joined(separator: "\n"),
      "files": files,
    ]
    do {
      let data = try JSONSerialization.data(withJSONObject: manifest)
      try data.write(to: folder.appendingPathComponent("share.json"), options: .atomic)
    } catch {
      try? FileManager.default.removeItem(at: folder)
      return fail()
    }
    openApp { [weak self] opened in
      if opened {
        self?.extensionContext?.completeRequest(returningItems: nil)
      } else {
        // The share is saved; the app picks it up the next time it opens.
        self?.show(
          NSLocalizedString(
            "share.open_app", value: "Saved. Open Sabi Pipu to choose a chat and send it.",
            comment: "When the app couldn't be opened"))
      }
    }
  }

  // MARK: Finishing

  /// Opens the app. Extensions can't call `UIApplication.open` directly, so
  /// this finds the application in the responder chain and calls it there.
  private func openApp(completion: @escaping (Bool) -> Void) {
    let selector = NSSelectorFromString("openURL:options:completionHandler:")
    var responder: UIResponder? = self
    while let current = responder {
      if let application = current as? UIApplication, application.responds(to: selector) {
        typealias Open =
          @convention(c) (
            AnyObject, Selector, NSURL, NSDictionary, (@convention(block) (Bool) -> Void)?
          ) -> Void
        let open = unsafeBitCast(application.method(for: selector), to: Open.self)
        let finished: @convention(block) (Bool) -> Void = { opened in
          DispatchQueue.main.async { completion(opened) }
        }
        open(application, selector, appURL as NSURL, NSDictionary(), finished)
        return
      }
      responder = current.next
    }
    completion(false)
  }

  private func fail() {
    show(
      NSLocalizedString(
        "share.failed", value: "This couldn't be shared to Sabi Pipu.",
        comment: "When nothing could be read"))
  }

  private func show(_ message: String) {
    spinner.stopAnimating()
    spinner.isHidden = true
    status.text = message
    done.isHidden = false
  }

  @objc private func close() {
    extensionContext?.completeRequest(returningItems: nil)
  }
}

/// One shared item: text or a link, or a file saved next to the manifest.
private enum SharedItem {
  case text(String)
  case file(relative: String, name: String, mimeType: String, size: Int)
}

/// Reads one item provider into [folder].
private struct ItemStore {
  let folder: URL
  /// [folder]'s path inside the share's folder.
  let relative: String

  func load(_ provider: NSItemProvider, completion: @escaping (SharedItem?) -> Void) {
    let types = provider.registeredTypeIdentifiers.compactMap { UTType($0) }
    func first(_ parent: UTType) -> UTType? { types.first { $0.conforms(to: parent) } }
    // A text file from Files has a name; a text snippet doesn't.
    let named = !(provider.suggestedName.map { ($0 as NSString).pathExtension } ?? "").isEmpty
    if let media = first(.movie) ?? first(.image) {
      copy(provider, type: media, completion: completion)
    } else if let url = first(.fileURL) ?? first(.url) {
      value(provider, type: url, completion: completion)
    } else if let text = first(.text), !named {
      value(provider, type: text, completion: completion)
    } else if let data = first(.data) ?? first(.content) {
      copy(provider, type: data, completion: completion)
    } else {
      completion(nil)
    }
  }

  private func copy(
    _ provider: NSItemProvider, type: UTType, completion: @escaping (SharedItem?) -> Void
  ) {
    _ = provider.loadFileRepresentation(forTypeIdentifier: type.identifier) { url, _ in
      // The file only exists until this handler returns.
      if let url, let item = store(file: url, suggested: provider.suggestedName, type: type) {
        return completion(item)
      }
      // Some apps offer an image only as data or a UIImage.
      value(provider, type: type, completion: completion)
    }
  }

  private func value(
    _ provider: NSItemProvider, type: UTType, completion: @escaping (SharedItem?) -> Void
  ) {
    provider.loadItem(forTypeIdentifier: type.identifier, options: nil) { item, _ in
      let suggested = provider.suggestedName
      if let url = item as? URL {
        guard url.isFileURL else { return completion(.text(url.absoluteString)) }
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        completion(store(file: url, suggested: suggested, type: type))
      } else if let text = item as? String {
        completion(.text(text))
      } else if let data = item as? Data {
        if type.conforms(to: .text), suggested == nil, let text = String(data: data, encoding: .utf8) {
          return completion(.text(text))
        }
        completion(write(data, name: name(suggested: suggested, source: nil, type: type)))
      } else if let image = item as? UIImage, let data = image.jpegData(compressionQuality: 0.9) {
        completion(write(data, name: name(suggested: suggested, source: nil, type: .jpeg)))
      } else {
        completion(nil)
      }
    }
  }

  private func store(file source: URL, suggested: String?, type: UTType) -> SharedItem? {
    let fileName = name(suggested: suggested, source: source, type: type)
    do {
      try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      try FileManager.default.copyItem(at: source, to: folder.appendingPathComponent(fileName))
    } catch {
      return nil
    }
    return describe(fileName)
  }

  private func write(_ data: Data, name: String) -> SharedItem? {
    do {
      try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      try data.write(to: folder.appendingPathComponent(name), options: .atomic)
    } catch {
      return nil
    }
    return describe(name)
  }

  private func describe(_ name: String) -> SharedItem {
    let url = folder.appendingPathComponent(name)
    let size = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? NSNumber)?
      .intValue ?? 0
    let mimeType =
      UTType(filenameExtension: url.pathExtension)?.preferredMIMEType ?? "application/octet-stream"
    return .file(relative: "\(relative)/\(name)", name: name, mimeType: mimeType, size: size)
  }

  /// The original name where there is one, with an extension for its type.
  private func name(suggested: String?, source: URL?, type: UTType) -> String {
    let original = [suggested, source?.lastPathComponent]
      .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
      .first { !$0.isEmpty } ?? "shared"
    var name = String(
      original.map { "/:\\".contains($0) ? "_" : $0 }.drop { $0 == "." }.prefix(120))
    if name.isEmpty { name = "shared" }
    if (name as NSString).pathExtension.isEmpty,
      let ext = source.map({ $0.pathExtension }).flatMap({ $0.isEmpty ? nil : $0 })
        ?? type.preferredFilenameExtension
    {
      name += ".\(ext)"
    }
    return name
  }
}
