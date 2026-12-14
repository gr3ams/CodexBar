import AppKit

private enum BarLayout {
    static let width: CGFloat = 624
    static let height: CGFloat = 30
}

final class TouchBarController: NSObject, NSTouchBarDelegate {
    private let itemIdentifier = NSTouchBarItem.Identifier("dev.codexbar.main")
    private var bar: NSTouchBar?
    private weak var mascot: MascotView?
    private weak var statusLabel: NSTextField?
    private weak var detailLabel: NSTextField?
    private weak var timerLabel: NSTextField?
    private weak var modelLabel: NSTextField?
    private weak var tokenLabel: NSTextField?
    private weak var limitStack: NSStackView?
    private weak var usageStylePicker: NSSegmentedControl?
    private weak var fiveHourView: UsageLimitView?
    private weak var weeklyView: UsageLimitView?
    private var usage = CodexUsage()
    private var usageStyle = UsageStyle(rawValue: UserDefaults.standard.integer(forKey: "usageStyle")) ?? .rings
    private weak var actionStack: NSStackView?
    private var startedAt: Date?
    private var currentPermission: PermissionRequest?
    private var lastState: CodexState?
    private var completionTime: Date?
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
        if let state, state.status == "Done" {
            if let timestamp = state.finishedAt {
                completionTime = Date(timeIntervalSince1970: timestamp)
            } else if lastState?.status != "Done" {
                completionTime = Date()
            }
        } else {
            completionTime = nil
        }
        let doneExpired = state?.status == "Done"
            && completionTime.map { Date().timeIntervalSince($0) >= 20 } == true
        let visibleStatus = doneExpired ? "Ready" : (state?.status ?? "Ready")
        if doneExpired { startedAt = nil }
        lastState = state
        currentPermission = permission
        guard bar != nil else { return }

        let waiting = permission != nil
        statusLabel?.stringValue = waiting ? "Needs your call" : visibleStatus
        if waiting {
            detailLabel?.stringValue = "\(permission?.tool ?? "Tool") permission · \(permission?.project ?? "Codex")"
        } else if doneExpired {
            detailLabel?.stringValue = "Codex is ready"
        } else {
            let parts = [state?.detail, state?.project].compactMap { $0 }.filter { !$0.isEmpty }
            detailLabel?.stringValue = parts.isEmpty ? "Codex is ready" : parts.joined(separator: " · ")
        }
        let model = Self.displayModel(state?.model)
        modelLabel?.stringValue = model
        modelLabel?.toolTip = model
        limitStack?.isHidden = waiting
        usageStylePicker?.isHidden = waiting
        modelLabel?.isHidden = waiting
        tokenLabel?.isHidden = waiting
        actionStack?.isHidden = !waiting
        mascot?.setState(Self.mascotState(status: visibleStatus, permissionPending: waiting))
        renderUsage()
        updateTimer()
    }

    func updateUsage(_ usage: CodexUsage) {
        self.usage = usage
        renderUsage()
    }

    private func renderUsage() {
        fiveHourView?.update(remaining: usage.fiveHour?.remaining, style: usageStyle)
        weeklyView?.update(remaining: usage.weekly?.remaining, style: usageStyle)
    }

    @objc private func chooseUsageStyle(_ sender: NSSegmentedControl) {
        guard let style = UsageStyle(rawValue: sender.selectedSegment) else { return }
        usageStyle = style
        UserDefaults.standard.set(style.rawValue, forKey: "usageStyle")
        renderUsage()
    }

    private static func displayModel(_ identifier: String?) -> String {
        guard let identifier, !identifier.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return "Codex" }
        return identifier.split(separator: "-").map { part in
            let word = part.lowercased()
            if word == "gpt" || word == "xl" || word == "xhigh" { return word.uppercased() }
            return word.prefix(1).uppercased() + String(word.dropFirst())
        }.joined(separator: " ").replacingOccurrences(of: "GPT ", with: "GPT-", options: .anchored)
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

        let avatar = MascotView(frame: NSRect(x: 0, y: 0, width: 48, height: 30))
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

        let fiveHour = UsageLimitView(title: "5H", color: .systemTeal)
        let weekly = UsageLimitView(title: "7D", color: .systemBlue)
        fiveHourView = fiveHour
        weeklyView = weekly
        let limits = NSStackView(views: [fiveHour, weekly])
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
        model.font = .systemFont(ofSize: 11, weight: .semibold)
        model.textColor = .labelColor
        model.frame = NSRect(x: 405, y: 14, width: 130, height: 14)
        content.addSubview(model)
        modelLabel = model

        let tokens = label("Tokens —", size: 9, weight: .regular, color: .secondaryLabelColor)
        tokens.alignment = .center
        tokens.frame = NSRect(x: 405, y: 2, width: 130, height: 11)
        content.addSubview(tokens)
        tokenLabel = tokens

        let styles = NSSegmentedControl(labels: ["Rings", "Bars"], trackingMode: .selectOne,
                                        target: self, action: #selector(chooseUsageStyle(_:)))
        if let rings = NSImage(systemSymbolName: "circle", accessibilityDescription: "Usage rings"),
           let bars = NSImage(systemSymbolName: "chart.bar.xaxis", accessibilityDescription: "Usage bars") {
            styles.setLabel("", forSegment: 0)
            styles.setLabel("", forSegment: 1)
            styles.setImage(rings, forSegment: 0)
            styles.setImage(bars, forSegment: 1)
        }
        styles.setWidth(37, forSegment: 0)
        styles.setWidth(37, forSegment: 1)
        styles.setToolTip("Show usage rings", forSegment: 0)
        styles.setToolTip("Show usage bars", forSegment: 1)
        styles.selectedSegment = usageStyle.rawValue
        styles.frame = NSRect(x: 544, y: 2, width: 80, height: 26)
        content.addSubview(styles)
        usageStylePicker = styles
        renderUsage()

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
        animationTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak avatar] _ in
            avatar?.animate()
        }
        return root
    }

    private func updateInset() {
        guard bar != nil, let insetConstraints else { return }
        let inset: CGFloat = NSApp.isActive ? 64 : 0
        insetConstraints.leading.constant = inset
        insetConstraints.width.constant = BarLayout.width + inset
    }

    private static func mascotState(status: String?, permissionPending: Bool) -> MascotState {
        if permissionPending { return .error }
        guard let status else { return .idle }
        let normalized = status.lowercased()
        if normalized.contains("error") || normalized.contains("fail") { return .error }
        switch status {
        case "Done": return .finished
        case "Ready": return .idle
        case "Thinking": return .thinking
        default: return .coding
        }
    }

    private func label(_ text: String, size: CGFloat, weight: NSFont.Weight, color: NSColor = .labelColor) -> NSTextField {
        let field = NSTextField(labelWithString: text)
        field.font = .systemFont(ofSize: size, weight: weight)
        field.textColor = color
        field.lineBreakMode = .byTruncatingTail
        return field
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

private enum MascotState: String {
    case idle, thinking, coding, finished, error
}

private final class MascotView: NSView {
    private let imageView = NSImageView()
    private var state: MascotState = .idle
    private var enteredAt = CACurrentMediaTime()
    private var frames: [NSImage] = []
    private var displayedFrame = -1

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        imageView.imageScaling = .scaleProportionallyUpOrDown
        imageView.imageAlignment = .alignCenter
        imageView.frame = NSRect(x: 3, y: 0, width: 42, height: 30)
        addSubview(imageView)
        setState(.idle)
    }

    required init?(coder: NSCoder) { nil }

    func setState(_ next: MascotState) {
        guard state != next || imageView.image == nil else { return }
        state = next
        enteredAt = CACurrentMediaTime()
        frames = (0..<6).compactMap { index in
            let name = "\(next.rawValue)-\(String(format: "%02d", index))"
            return Bundle.main.url(forResource: name, withExtension: "png", subdirectory: "Mascot")
                .flatMap(NSImage.init(contentsOf:))
        }
        displayedFrame = -1
        imageView.alphaValue = 1
        animate()
    }

    func animate() {
        let elapsed = CACurrentMediaTime() - enteredAt
        if !frames.isEmpty {
            let frame = Int(elapsed * 6)
            let selectedFrame = state == .finished ? min(frame, frames.count - 1) : frame % frames.count
            if selectedFrame != displayedFrame {
                imageView.image = frames[selectedFrame]
                displayedFrame = selectedFrame
            }
        }
        var x: CGFloat = 3
        var y: CGFloat = 0
        switch state {
        case .idle:
            // A slow, small patrol keeps the robot within its mascot slot.
            x += CGFloat(sin(elapsed * 1.25)) * 3
            y += CGFloat(sin(elapsed * 1.8)) * 0.8
        case .thinking:
            y += CGFloat(sin(elapsed * 2.7)) * 0.7
        case .coding:
            x += CGFloat(sin(elapsed * 10)) * 0.65
            y += CGFloat(abs(sin(elapsed * 10))) * 0.7
        case .finished:
            if elapsed < 0.8 { y += CGFloat(abs(sin(elapsed * 8))) * 1.2 }
        case .error: break
        }
        imageView.frame.origin = NSPoint(x: x, y: y)
    }
}

private enum UsageStyle: Int {
    case rings, bars
}

private final class UsageLimitView: NSView {
    private let heading = NSTextField(labelWithString: "")
    private let amount = NSTextField(labelWithString: "—")
    private let tint: NSColor
    private var remaining: Double?
    private var style: UsageStyle = .rings

    init(title: String, color: NSColor) {
        tint = color
        super.init(frame: NSRect(x: 0, y: 0, width: 58, height: 28))
        translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: 58),
            heightAnchor.constraint(equalToConstant: 28),
        ])
        heading.stringValue = title
        heading.font = .systemFont(ofSize: 8, weight: .bold)
        heading.textColor = .secondaryLabelColor
        amount.font = .monospacedDigitSystemFont(ofSize: 10, weight: .medium)
        addSubview(heading)
        addSubview(amount)
        updateLabels()
    }

    required init?(coder: NSCoder) { nil }

    func update(remaining: Double?, style: UsageStyle) {
        guard self.remaining != remaining || self.style != style else { return }
        self.remaining = remaining
        self.style = style
        updateLabels()
        needsDisplay = true
    }

    private func updateLabels() {
        amount.stringValue = remaining.map { "\(Int($0.rounded()))%" } ?? "—"
        toolTip = remaining.map { "\(Int($0.rounded()))% of the \(heading.stringValue) limit left" }
            ?? "No current \(heading.stringValue) usage data"
        switch style {
        case .rings:
            heading.frame = NSRect(x: 23, y: 15, width: 35, height: 10)
            amount.frame = NSRect(x: 23, y: 2, width: 35, height: 13)
        case .bars:
            heading.frame = NSRect(x: 1, y: 13, width: 20, height: 10)
            amount.frame = NSRect(x: 22, y: 12, width: 35, height: 13)
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        let fraction = (remaining ?? 0) / 100
        switch style {
        case .rings:
            let circle = NSRect(x: 2, y: 6, width: 16, height: 16)
            let track = NSBezierPath(ovalIn: circle)
            track.lineWidth = 2
            NSColor.tertiaryLabelColor.setStroke()
            track.stroke()
            guard fraction > 0 else { return }
            let progress = NSBezierPath()
            progress.appendArc(withCenter: NSPoint(x: circle.midX, y: circle.midY),
                               radius: circle.width / 2, startAngle: 90,
                               endAngle: 90 - 360 * fraction, clockwise: true)
            progress.lineWidth = 2
            progress.lineCapStyle = .round
            tint.setStroke()
            (fraction >= 1 ? track : progress).stroke()
        case .bars:
            let track = NSRect(x: 1, y: 5, width: 54, height: 4)
            NSColor.tertiaryLabelColor.setFill()
            NSBezierPath(roundedRect: track, xRadius: 2, yRadius: 2).fill()
            guard fraction > 0 else { return }
            var fill = track
            fill.size.width *= fraction
            tint.setFill()
            NSBezierPath(roundedRect: fill, xRadius: min(2, fill.width / 2), yRadius: 2).fill()
        }
    }
}
