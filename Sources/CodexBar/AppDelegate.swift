import AppKit
import Foundation

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var controller: TouchBarController!
    private var refreshTimer: Timer?
    private var usageTimer: Timer?
    private let support: URL = {
        if let path = ProcessInfo.processInfo.environment["CODEXBAR_HOME"] {
            return URL(fileURLWithPath: path, isDirectory: true)
        }
        return FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/CodexBar")
    }()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        controller = TouchBarController()
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = "CodexBar"
        let menu = NSMenu()
        menu.addItem(withTitle: "Show Touch Bar", action: #selector(showBar), keyEquivalent: "")
        menu.addItem(withTitle: "Hide Touch Bar", action: #selector(hideBar), keyEquivalent: "")
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit CodexBar", action: #selector(quit), keyEquivalent: "q")
        for item in menu.items { item.target = self }
        statusItem.menu = menu
        controller.show()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in self?.refresh() }
        refreshUsage()
        usageTimer = Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { [weak self] _ in self?.refreshUsage() }
    }

    func applicationWillTerminate(_ notification: Notification) {
        refreshTimer?.invalidate()
        usageTimer?.invalidate()
        controller.dismiss()
    }

    @objc private func showBar() { controller.show() }
    @objc private func hideBar() { controller.dismiss() }
    @objc private func quit() { NSApp.terminate(nil) }

    private let usageQueue = DispatchQueue(label: "dev.codexbar.usage", qos: .utility)

    private func refreshUsage() {
        usageQueue.async { [weak self] in
            let usage = CodexUsage.readLocalSessions()
            DispatchQueue.main.async { [weak self] in self?.controller.updateUsage(usage) }
        }
    }

    private func refresh() {
        let state = (try? Data(contentsOf: support.appendingPathComponent("state.json")))
            .flatMap { try? JSONDecoder().decode(CodexState.self, from: $0) }
        let requests = support.appendingPathComponent("requests", isDirectory: true)
        let pending = (try? FileManager.default.contentsOfDirectory(at: requests, includingPropertiesForKeys: [.contentModificationDateKey]))?
            .filter { $0.pathExtension == "json" }
            .sorted { lhs, rhs in
                let l = (try? lhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                let r = (try? rhs.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                return l > r
            }.first
            .flatMap { try? Data(contentsOf: $0) }
            .flatMap { try? JSONDecoder().decode(PermissionRequest.self, from: $0) }
        controller.update(state: state, permission: pending)
    }

    func respond(to request: PermissionRequest, allow: Bool) {
        let directory = support.appendingPathComponent("responses", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let destination = directory.appendingPathComponent("\(request.id).json")
        let temporary = directory.appendingPathComponent(".\(request.id).tmp")
        guard let data = try? JSONSerialization.data(withJSONObject: ["decision": allow ? "allow" : "deny"]) else { return }
        do {
            try data.write(to: temporary, options: .atomic)
            try? FileManager.default.removeItem(at: destination)
            try FileManager.default.moveItem(at: temporary, to: destination)
        } catch { try? FileManager.default.removeItem(at: temporary) }
    }

    static var shared: AppDelegate? { NSApp.delegate as? AppDelegate }
}

@main
enum CodexBarMain {
    static func main() {
        let application = NSApplication.shared
        let delegate = AppDelegate()
        application.delegate = delegate
        application.run()
    }
}

struct CodexState: Decodable {
    let status: String
    let detail: String?
    let project: String?
    let model: String?
    let startedAt: TimeInterval?
    let finishedAt: TimeInterval?
    enum CodingKeys: String, CodingKey {
        case status, detail, project, model
        case startedAt = "started_at"
        case finishedAt = "finished_at"
    }
}

struct PermissionRequest: Decodable {
    let id: String
    let tool: String
    let project: String?
}
