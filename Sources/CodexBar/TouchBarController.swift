import AppKit

private enum BarLayout {
    static let width: CGFloat = 624
    static let height: CGFloat = 30
}

final class TouchBarController: NSObject, NSTouchBarDelegate {
    private let itemIdentifier = NSTouchBarItem.Identifier("dev.codexbar.main")
    private var bar: NSTouchBar?
    private weak var mascot: PixelMascotView?
    private weak var statusLabel: NSTextField?
    private weak var detailLabel: NSTextField?
    private weak var timerLabel: NSTextField?
    private weak var modelLabel: NSTextField?
    private weak var tokenLabel: NSTextField?
    private weak var limitStack: NSStackView?
    private weak var actionStack: NSStackView?
    private var startedAt: Date?
    private var currentPermission: PermissionRequest?
    private var lastState: CodexState?
    private var animationTimer: Timer?
    private var insetConstraints: (leading: NSLayoutConstraint, width: NSLayoutConstraint)?
    private var appStateObservers: [NSObjectProtocol] = []

    func show() {
        guard bar == nil else { return }
        let next = NSTouchBar()
        next.delegate = self
        next.defaultItemIdentifiers = [itemIdentifier]
        TouchBarPresenter.show(next)
        bar = next
        if appStateObservers.isEmpty {
            for name in [NSApplication.didBecomeActiveNotification, NSApplication.didResignActiveNotification] {
                let observer = NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                    self?.updateInset()
                }
                appStateObservers.append(observer)
            }
        }
        updateInset()
    }

    func dismiss() {
        guard let bar else { return }
        TouchBarPresenter.hide(bar)
        self.bar = nil
        animationTimer?.invalidate()
        animationTimer = nil
        for observer in appStateObservers { NotificationCenter.default.removeObserver(observer) }
        appStateObservers.removeAll()
        insetConstraints = nil
    }

    func update(state: CodexState?, permission: PermissionRequest?) {
        if let state, state.status != lastState?.status || state.startedAt != lastState?.startedAt {
            if let timestamp = state.startedAt { startedAt = Date(timeIntervalSince1970: timestamp) }
            else if state.status == "Done" || state.status == "Ready" { startedAt = nil }
        }
        lastState = state
        currentPermission = permission
        guard bar != nil else { return }

        let waiting = permission != nil
        statusLabel?.stringValue = waiting ? "Needs your call" : (state?.status ?? "Ready")
        if waiting {
            detailLabel?.stringValue = "\(permission?.tool ?? "Tool") permission · \(permission?.project ?? "Codex")"
        } else {
            let parts = [state?.detail, state?.project].compactMap { $0 }.filter { !$0.isEmpty }
            detailLabel?.stringValue = parts.isEmpty ? "Codex is ready" : parts.joined(separator: " · ")
        }
        modelLabel?.stringValue = state?.model ?? "Codex"
        limitStack?.isHidden = waiting
        modelLabel?.isHidden = waiting
        tokenLabel?.isHidden = waiting
        actionStack?.isHidden = !waiting
        mascot?.mood = waiting ? .alert : ((state?.status == "Done" || state?.status == "Ready") ? .calm : .working)
        mascot?.needsDisplay = true
        updateTimer()
    }

    func touchBar(_ touchBar: NSTouchBar, makeItemForIdentifier identifier: NSTouchBarItem.Identifier) -> NSTouchBarItem? {
        guard identifier == itemIdentifier else { return nil }
        let item = NSCustomTouchBarItem(identifier: identifier)
        item.view = makeContents()
        return item
    }

    private func makeContents() -> NSView {
        let inset = NSApp.isActive ? 64.0 : 0.0
        let root = NSView(frame: NSRect(x: 0, y: 0, width: BarLayout.width + inset, height: BarLayout.height))
        let content = NSView(frame: NSRect(x: inset, y: 0, width: BarLayout.width, height: BarLayout.height))
        root.translatesAutoresizingMaskIntoConstraints = false
        content.translatesAutoresizingMaskIntoConstraints = false
        root.setContentCompressionResistancePriority(.required, for: .horizontal)
        root.setContentHuggingPriority(.required, for: .horizontal)
        root.addSubview(content)

        let avatar = PixelMascotView(frame: NSRect(x: 0, y: 0, width: 42, height: 30))
        content.addSubview(avatar)
        mascot = avatar

        let title = label("Ready", size: 12, weight: .semibold)
        title.frame = NSRect(x: 48, y: 15, width: 174, height: 14)
        content.addSubview(title)
        statusLabel = title

        let detail = label("Codex is ready", size: 9, weight: .regular, color: .secondaryLabelColor)
        detail.frame = NSRect(x: 48, y: 1, width: 174, height: 12)
        content.addSubview(detail)
        detailLabel = detail

        let elapsed = label("0:00", size: 10, weight: .medium, color: .secondaryLabelColor)
        elapsed.alignment = .right
        elapsed.frame = NSRect(x: 228, y: 8, width: 42, height: 14)
        content.addSubview(elapsed)
        timerLabel = elapsed

        let limits = NSStackView(views: [limitWidget(title: "5H"), limitWidget(title: "7D")])
        limits.orientation = .horizontal
        limits.spacing = 7
        limits.alignment = .centerY
        limits.distribution = .fill
        limits.frame = NSRect(x: 278, y: 1, width: 123, height: 28)
        limits.setContentCompressionResistancePriority(.required, for: .horizontal)
        limits.setContentHuggingPriority(.required, for: .horizontal)
        content.addSubview(limits)
        limitStack = limits

        let model = label("Codex", size: 9, weight: .medium, color: .secondaryLabelColor)
        model.alignment = .center
        model.frame = NSRect(x: 410, y: 8, width: 62, height: 14)
        content.addSubview(model)
        modelLabel = model

        let tokens = label("Tokens —", size: 9, weight: .regular, color: .secondaryLabelColor)
        tokens.alignment = .right
        tokens.frame = NSRect(x: 476, y: 8, width: 66, height: 14)
        content.addSubview(tokens)
        tokenLabel = tokens

        let actions = NSStackView()
        actions.orientation = .horizontal
        actions.spacing = 6
        actions.frame = NSRect(x: 444, y: 1, width: 178, height: 28)
        actions.addArrangedSubview(button("Allow", color: .systemGreen, action: #selector(allowPermission)))
        actions.addArrangedSubview(button("Deny", color: .systemRed, action: #selector(denyPermission)))
        content.addSubview(actions)
        actionStack = actions
        actions.isHidden = true

        let leading = content.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: inset)
        let width = root.widthAnchor.constraint(equalToConstant: BarLayout.width + inset)
        NSLayoutConstraint.activate([
            leading,
            width,
            content.topAnchor.constraint(equalTo: root.topAnchor),
            content.widthAnchor.constraint(equalToConstant: BarLayout.width),
            content.heightAnchor.constraint(equalToConstant: BarLayout.height),
            root.heightAnchor.constraint(equalToConstant: BarLayout.height),
        ])
        insetConstraints = (leading, width)

        animationTimer?.invalidate()
        animationTimer = Timer.scheduledTimer(withTimeInterval: 0.45, repeats: true) { [weak avatar] _ in
            avatar?.frameIndex += 1
            avatar?.needsDisplay = true
        }
        return root
    }

    private func updateInset() {
        guard bar != nil, let insetConstraints else { return }
        let inset: CGFloat = NSApp.isActive ? 64 : 0
        insetConstraints.leading.constant = inset
        insetConstraints.width.constant = BarLayout.width + inset
    }

    private func label(_ text: String, size: CGFloat, weight: NSFont.Weight, color: NSColor = .labelColor) -> NSTextField {
        let field = NSTextField(labelWithString: text)
        field.font = .systemFont(ofSize: size, weight: weight)
        field.textColor = color
        field.lineBreakMode = .byTruncatingTail
        return field
    }

    private func limitWidget(title: String) -> NSView {
        let view = NSView(frame: NSRect(x: 0, y: 0, width: 58, height: 28))
        view.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            view.widthAnchor.constraint(equalToConstant: 58),
            view.heightAnchor.constraint(equalToConstant: 28),
        ])
        let ring = EmptyLimitRingView(frame: NSRect(x: 1, y: 4, width: 20, height: 20))
        view.addSubview(ring)
        let heading = label(title, size: 8, weight: .bold, color: .secondaryLabelColor)
        heading.frame = NSRect(x: 23, y: 15, width: 30, height: 10)
        view.addSubview(heading)
        let amount = label("—", size: 10, weight: .medium)
        amount.frame = NSRect(x: 23, y: 2, width: 30, height: 12)
        view.addSubview(amount)
        return view
    }

    private func button(_ title: String, color: NSColor, action: Selector) -> NSButton {
        let result = NSButton(title: title, target: self, action: action)
        result.bezelStyle = .rounded
        result.font = .systemFont(ofSize: 10, weight: .semibold)
        result.contentTintColor = color
        return result
    }

    private func updateTimer() {
        guard let startedAt, let timerLabel else { timerLabel?.stringValue = "0:00"; return }
        let seconds = max(0, Int(Date().timeIntervalSince(startedAt)))
        timerLabel.stringValue = String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    @objc private func allowPermission() {
        guard let currentPermission else { return }
        AppDelegate.shared?.respond(to: currentPermission, allow: true)
    }

    @objc private func denyPermission() {
        guard let currentPermission else { return }
        AppDelegate.shared?.respond(to: currentPermission, allow: false)
    }
}

private final class PixelMascotView: NSView {
    enum Mood { case calm, working, alert }
    var mood: Mood = .calm
    var frameIndex = 0

    override func draw(_ dirtyRect: NSRect) {
        let pixel: CGFloat = 3
        let origin = NSPoint(x: 8, y: 2)
        let pale = NSColor(calibratedRed: 0.87, green: 0.92, blue: 1, alpha: 1)
        let blue = NSColor(calibratedRed: 0.44, green: 0.66, blue: 1, alpha: 1)
        // Original code-scribe sprite: hood, face, robe, and a little book.
        let rows = ["...XX...", "..XXXX..", ".XX..XX.", ".X....X.", ".XX..XX.", "..XXXX..", "...XX...", "..XXXX..", ".XX..XX."]
        for (row, line) in rows.enumerated() {
            for (column, character) in line.enumerated() where character == "X" {
                if (row == 0 || row == 1 || row >= 7), mood == .working, (column + frameIndex) % 3 == 0 { continue }
                let rect = NSRect(x: origin.x + CGFloat(column) * pixel,
                                  y: origin.y + CGFloat(rows.count - row - 1) * pixel,
                                  width: pixel, height: pixel)
                (row >= 6 ? blue : pale).setFill()
                rect.fill()
            }
        }
        (mood == .alert ? NSColor.systemOrange : blue).setFill()
        NSRect(x: 30, y: 12, width: 3, height: 3).fill()
    }
}

private final class EmptyLimitRingView: NSView {
    override func draw(_ dirtyRect: NSRect) {
        let track = NSBezierPath(ovalIn: bounds.insetBy(dx: 2, dy: 2))
        track.lineWidth = 2
        NSColor.tertiaryLabelColor.setStroke()
        track.stroke()
    }
}
