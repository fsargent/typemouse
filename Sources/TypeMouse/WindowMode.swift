import AppKit
import TypeMouseCore

/// Window switcher: a list of windows with labels based on app name and row order.
///
/// - Type a label to focus that window. One key for apps with one window, two keys otherwise.
/// - A typed key that matches no label starts a fuzzy filter on app name and title.
/// - Enter focuses the highlighted row. The default row is the previous window, so
///   hotkey + Enter toggles between the two most recent windows.
/// - ⌘W closes, ⌘M minimizes, ⌘H hides, ⌘Q quits the highlighted row's window or app.
@MainActor
final class WindowMode {
    struct Row {
        let info: WindowInfo?
        let launchBundleID: String?  // pinned app that is not running
        let appName: String
        let icon: NSImage?
        let title: String
        var label: String
        var age: TimeInterval?

        var recencyGroup: String {
            guard info?.window != nil else { return "Pinned apps" }
            guard let age else { return "Last used unknown" }
            if age < 5 * 60 { return "Within 5 minutes" }
            if age < 30 * 60 { return "Within 30 minutes" }
            if age < 60 * 60 { return "Within 1 hour" }
            if age < 24 * 60 * 60 { return "Within 24 hours" }
            return "Over 24 hours ago"
        }

        var alphabeticalGroup: String {
            let name = appName.folding(options: [.diacriticInsensitive, .widthInsensitive], locale: .current)
            guard let initial = name.first, initial.isLetter else { return "#" }
            return initial.uppercased()
        }

        var ageLabel: String {
            guard let age else { return "" }
            if age < 60 { return "Just now" }
            if age < 3600 { return "\(Int(age / 60))m ago" }
            if age < 86400 { return "\(Int(age / 3600))h ago" }
            return "\(Int(age / 86400))d ago"
        }
    }

    enum SortMode: String {
        case recent = "Last used"
        case alphabetical = "Alphabetical"

        func group(for row: Row) -> String {
            switch self {
            case .recent: return row.recencyGroup
            case .alphabetical: return row.alphabeticalGroup
            }
        }
    }

    private(set) var isActive = false
    private var rows: [Row] = []
    private var ordered: [Int] = []
    private var visible: [Int] = []
    private var typed = ""
    private var filter: String?
    private var highlight = 0
    private var sortMode = SortMode.recent
    var extraWindow: (() -> WindowInfo?)?
    var selectExtraWindow: ((WindowInfo) -> Bool)?

    /// One panel per screen, so the list shows on every monitor.
    private var panels: [WindowPanel] = []
    private let capture: KeyCapture
    private var config: Config

    init(capture: KeyCapture, config: Config) {
        self.capture = capture
        self.config = config
    }

    func update(config: Config) {
        self.config = config
        if !config.isModeEnabled(.windowList) { exit() }
    }

    func start() {
        capture.setActive(true)
        isActive = true
        typed = ""
        filter = nil
        let start = Date()
        if let front = NSWorkspace.shared.frontmostApplication {
            WindowProvider.shared.noteFocusedWindow(of: front.processIdentifier)
        }
        rows = buildRows()
        orderRowsAndAssignLabels()
        Log.info(String(format: "windows: %d rows in %.0f ms", rows.count, Date().timeIntervalSince(start) * 1000))
        highlight = sortMode == .recent ? 1 : 0
        refresh()
    }

    /// Pressing the hotkey again while open moves down, like ⌘Tab.
    func hotkeyAgain() {
        moveHighlight(1)
    }

    func exit() {
        guard isActive else { return }
        isActive = false
        capture.setActive(false)
        for panel in panels { panel.hide() }
    }

    func handle(_ key: KeyEvent) {
        guard isActive else { return }
        switch key.special {
        case .escape:
            exit()
            return
        case .enter:
            choose(highlightedRow())
            return
        case .down:
            moveHighlight(1)
            return
        case .up:
            moveHighlight(-1)
            return
        case .tab:
            moveHighlight(key.shift && !key.hyperHeld ? -1 : 1)
            return
        case .backspace:
            backspace()
            return
        default: break
        }
        if key.command && !key.hyperHeld {
            if key.char == "s" && key.isRepeat { return }
            commandKey(key.char)
            return
        }
        if key.control && key.char == "n" {
            moveHighlight(1)
            return
        }
        if key.control && key.char == "p" {
            moveHighlight(-1)
            return
        }
        if key.special == .space && filter != nil {
            appendFilter(" ")
            return
        }
        guard !key.char.isEmpty else { return }
        if key.char == "/" && filter == nil {
            filter = ""
            typed = ""
            refresh()
            return
        }

        if filter != nil {
            appendFilter(key.char)
            return
        }

        let next = typed + key.char
        let hits = rows.indices.filter { rows[$0].label.hasPrefix(next) && !rows[$0].label.isEmpty }
        if hits.count == 1, rows[hits[0]].label == next {
            choose(hits[0])
        } else if !hits.isEmpty {
            typed = next
            refresh()
        } else {
            // Not a label. Treat everything typed so far as a search.
            filter = next
            typed = ""
            refresh()
        }
    }

    // MARK: - Rows

    private func buildRows() -> [Row] {
        var windows = WindowProvider.shared.list()
        if let extra = extraWindow?() { windows.append(extra) }
        let now = Date()
        var rows: [Row] = windows.map { w in
            let age = w.id.flatMap { WindowProvider.shared.lastUsedAt($0, now: now) }
                .map { max(0, now.timeIntervalSince($0)) }
            return Row(
                info: w, launchBundleID: nil, appName: w.appName, icon: w.app.icon,
                title: w.title.isEmpty
                    ? (w.minimized ? "(minimized)" : "—") : w.title + (w.minimized ? "  (minimized)" : ""),
                label: "", age: age)
        }
        // Pinned apps with no window: a row that activates (or launches) the app.
        let present = Set(windows.map(\.appID))
        for (_, bundleID) in config.pins.sorted(by: { $0.key < $1.key }) where !present.contains(bundleID) {
            let running = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first
            let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)
            guard running != nil || url != nil else { continue }
            let name =
                running?.localizedName ?? url.map { FileManager.default.displayName(atPath: $0.path) } ?? bundleID
            let icon = running?.icon ?? url.map { NSWorkspace.shared.icon(forFile: $0.path) }
            if let running {
                let info = WindowInfo(app: running, window: nil, id: nil, title: "", minimized: false)
                rows.append(
                    Row(info: info, launchBundleID: nil, appName: name, icon: icon, title: "(no windows)", label: ""))
            } else {
                rows.append(
                    Row(info: nil, launchBundleID: bundleID, appName: name, icon: icon, title: "launch", label: ""))
            }
        }

        return rows
    }

    private static func appID(_ r: Row) -> String { r.launchBundleID ?? r.info?.appID ?? r.appName }

    private func orderRowsAndAssignLabels() {
        switch sortMode {
        case .recent:
            ordered = rows.indices.sorted {
                let a = rows[$0]
                let b = rows[$1]
                if (a.info?.window == nil) != (b.info?.window == nil) { return a.info?.window != nil }
                return (a.age ?? .infinity) < (b.age ?? .infinity)
            }
        case .alphabetical:
            ordered = rows.indices.sorted {
                let a = rows[$0]
                let b = rows[$1]
                let aGroup = a.alphabeticalGroup
                let bGroup = b.alphabeticalGroup
                if aGroup != bGroup {
                    if aGroup == "#" || bGroup == "#" { return bGroup == "#" }
                    return aGroup.localizedStandardCompare(bGroup) == .orderedAscending
                }
                let appOrder = a.appName.localizedStandardCompare(b.appName)
                if appOrder != .orderedSame { return appOrder == .orderedAscending }
                return a.title.localizedStandardCompare(b.title) == .orderedAscending
            }
        }
        let items = ordered.map { i in
            PickerLabels.Item(windowID: UInt32(i), appID: Self.appID(rows[i]), appName: rows[i].appName)
        }
        let labels = PickerLabels.assign(items, pins: config.pins, windowKeys: config.hintAlphabet, useInputOrder: true)
        for i in rows.indices { rows[i].label = labels[UInt32(i)] ?? "" }
    }

    private func refresh(keeping selection: Int? = nil) {
        var bestMatch: Int?
        if let filter, !filter.isEmpty {
            let scored = ordered.compactMap { i -> (Int, Int)? in
                Fuzzy.score(filter, rows[i].appName + " " + rows[i].title).map { (i, $0) }
            }
            visible = scored.map(\.0)
            bestMatch = scored.max { $0.1 < $1.1 }?.0
            highlight = 0
        } else if !typed.isEmpty {
            visible = ordered.filter { rows[$0].label.hasPrefix(typed) }
            highlight = 0
        } else {
            visible = ordered
        }
        if let row = selection ?? bestMatch, let position = visible.firstIndex(of: row) {
            highlight = position
        } else {
            highlight = min(highlight, max(0, visible.count - 1))
        }
        render()
    }

    private func render() {
        let screens = NSScreen.screens
        if panels.count != screens.count || zip(panels, screens).contains(where: { $0.screen.frame != $1.frame }) {
            for panel in panels { panel.hide() }
            panels = screens.map { WindowPanel(screen: $0) }
        }
        let shown = visible.map { rows[$0] }
        for p in panels { p.show(rows: shown, typed: typed, filter: filter, highlight: highlight, sortMode: sortMode) }
    }

    private func highlightedRow() -> Int? {
        visible.indices.contains(highlight) ? visible[highlight] : nil
    }

    private func moveHighlight(_ d: Int) {
        guard !visible.isEmpty else { return }
        highlight = (highlight + d + visible.count) % visible.count
        render()
    }

    private func backspace() {
        if var f = filter {
            if f.isEmpty {
                filter = nil
            } else {
                f.removeLast()
                filter = f
            }
        } else if !typed.isEmpty {
            typed.removeLast()
        }
        refresh()
    }

    private func appendFilter(_ s: String) {
        filter = (filter ?? "") + s
        refresh()
    }

    // MARK: - Actions

    private func choose(_ index: Int?) {
        guard let index else { return }
        let row = rows[index]
        exit()
        if let id = row.launchBundleID {
            WindowActions.launch(bundleID: id)
        } else if let info = row.info, selectExtraWindow?(info) != true {
            WindowActions.focus(info)
        }
    }

    private func commandKey(_ char: String) {
        if char == "s" {
            sortMode = sortMode == .recent ? .alphabetical : .recent
            let selection = highlightedRow()
            typed = ""
            orderRowsAndAssignLabels()
            refresh(keeping: selection)
            return
        }
        guard let i = highlightedRow(), let info = rows[i].info else { return }
        switch char {
        case "w": WindowActions.close(info)
        case "m": WindowActions.minimize(info)
        case "h": info.app.hide()
        case "q": info.app.terminate()
        default: return
        }
        // Give the app a moment, then rebuild the list in place.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            guard let self, self.isActive else { return }
            let keep = self.highlight
            self.rows = self.buildRows()
            self.typed = ""
            self.orderRowsAndAssignLabels()
            self.highlight = keep
            self.refresh()
        }
    }
}

/// The switcher panel. It never becomes key. Keys arrive through the event tap.
@MainActor
final class WindowPanel {
    private let window: NSPanel
    private let stack = NSStackView()
    private let header = NSTextField(labelWithString: "")

    /// The screen this panel shows on.
    let screen: NSScreen

    static let width: CGFloat = 720
    static let rowHeight: CGFloat = 30
    private static let panelInset: CGFloat = 10
    private static let rowInset: CGFloat = 6
    private static let contentWidth = width - 2 * panelInset
    private static let headerHeight: CGFloat = 18
    private static let dividerHeight: CGFloat = 1
    private static let dividerSpacing: CGFloat = 5
    private static let groupHeight: CGFloat = 20

    init(screen: NSScreen) {
        self.screen = screen
        window = NSPanel(
            contentRect: CGRect(x: 0, y: 0, width: Self.width, height: 100),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.level = Overlay.level
        window.ignoresMouseEvents = true
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        window.isReleasedWhenClosed = false
        window.animationBehavior = .none

        let bg = NSVisualEffectView()
        bg.material = .hudWindow
        bg.state = .active
        bg.blendingMode = .behindWindow
        bg.wantsLayer = true
        bg.layer?.cornerRadius = 12
        bg.layer?.masksToBounds = true

        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 2
        stack.edgeInsets = NSEdgeInsets(
            top: Self.panelInset, left: Self.panelInset, bottom: Self.panelInset, right: Self.panelInset)
        stack.translatesAutoresizingMaskIntoConstraints = false
        bg.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: bg.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: bg.trailingAnchor),
            stack.topAnchor.constraint(equalTo: bg.topAnchor),
        ])
        header.font = .monospacedSystemFont(ofSize: 13, weight: .medium)
        header.textColor = .secondaryLabelColor
        header.lineBreakMode = .byTruncatingTail
        let headerRow = textRow(header, height: Self.headerHeight)
        let divider = NSBox()
        divider.boxType = .separator
        NSLayoutConstraint.activate([
            divider.widthAnchor.constraint(equalToConstant: Self.contentWidth),
            divider.heightAnchor.constraint(equalToConstant: Self.dividerHeight),
        ])
        stack.addArrangedSubview(headerRow)
        stack.addArrangedSubview(divider)
        stack.setCustomSpacing(Self.dividerSpacing, after: headerRow)
        stack.setCustomSpacing(Self.dividerSpacing, after: divider)
        window.contentView = bg
    }

    func show(
        rows: [WindowMode.Row], typed: String, filter: String?, highlight: Int, sortMode: WindowMode.SortMode
    ) {
        for view in stack.arrangedSubviews.dropFirst(2) { view.removeFromSuperview() }
        let maxRows = 24
        let groups = rows.map { sortMode.group(for: $0) }
        let frame = screen.visibleFrame
        let top = frame.maxY - frame.height * 0.18
        let baseHeight = 2 * Self.panelInset + Self.headerHeight + Self.dividerHeight + 2 * Self.dividerSpacing
        let available = top - frame.minY - baseHeight

        func visibleRange(from start: Int) -> (end: Int, height: CGFloat) {
            var height: CGFloat = 0
            var end = start
            while end < min(start + maxRows, rows.count) {
                let startsGroup = end == start || groups[end] != groups[end - 1]
                let rowHeight = Self.rowHeight + 2 + (startsGroup ? Self.groupHeight + 2 : 0)
                if end > start && height + rowHeight > available { break }
                height += rowHeight
                end += 1
            }
            return (end, height)
        }

        var windowStart = max(0, highlight - maxRows + 1)
        var (windowEnd, rowsHeight) = visibleRange(from: windowStart)
        while windowEnd <= highlight && windowEnd < rows.count {
            windowStart += 1
            (windowEnd, rowsHeight) = visibleRange(from: windowStart)
        }
        let rangeNote =
            windowEnd - windowStart < rows.count ? "  (\(windowStart + 1)–\(windowEnd) of \(rows.count))" : ""
        let sortNote = " · \(sortMode.rawValue) · ⌘S Change sort"
        if let filter {
            header.stringValue = "/ \(filter)▏\(sortNote)\(rangeNote)"
        } else {
            let base = typed.isEmpty ? "type a label · / to search · ⏎ focus" : "› \(typed.uppercased())"
            header.stringValue = base + sortNote + rangeNote
        }
        for rowIndex in windowStart..<windowEnd {
            if rowIndex == windowStart || groups[rowIndex] != groups[rowIndex - 1] {
                let group = NSTextField(labelWithString: groups[rowIndex])
                group.font = .systemFont(ofSize: 12, weight: .semibold)
                group.textColor = .secondaryLabelColor
                stack.addArrangedSubview(textRow(group, height: Self.groupHeight))
            }
            stack.addArrangedSubview(
                rowView(rows[rowIndex], typed: filter == nil ? typed.count : 0, selected: rowIndex == highlight))
        }
        if rows.isEmpty {
            stack.addArrangedSubview(textRow(NSTextField(labelWithString: "no matches"), height: Self.rowHeight))
        }

        let height = baseHeight + max(Self.rowHeight + 2, rowsHeight)
        // Pin the top edge, so rows stay in place when the list grows or shrinks.
        let wasVisible = window.isVisible
        window.setFrame(
            CGRect(x: frame.midX - Self.width / 2, y: top - height, width: Self.width, height: height),
            display: true, animate: false)
        guard !wasVisible else { return }
        // The only motion: a fast fade-in when the panel first appears.
        window.alphaValue = 0
        window.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.08
            window.animator().alphaValue = 1
        }
    }

    func hide() { window.orderOut(nil) }

    private func textRow(_ field: NSTextField, height: CGFloat) -> NSView {
        let row = NSView()
        field.translatesAutoresizingMaskIntoConstraints = false
        row.addSubview(field)
        NSLayoutConstraint.activate([
            row.heightAnchor.constraint(equalToConstant: height),
            row.widthAnchor.constraint(equalToConstant: Self.contentWidth),
            field.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: Self.rowInset),
            field.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -Self.rowInset),
            field.centerYAnchor.constraint(equalTo: row.centerYAnchor),
        ])
        return row
    }

    private func rowView(_ row: WindowMode.Row, typed: Int, selected: Bool) -> NSView {
        let label = NSTextField(labelWithString: "")
        let upper = row.label.uppercased()
        let s = NSMutableAttributedString(
            string: upper,
            attributes: [
                .font: NSFont.monospacedSystemFont(ofSize: 14, weight: .bold),
                .foregroundColor: NSColor.black,
            ])
        if typed > 0 {
            let typedUTF16 = (String(row.label.prefix(typed)).uppercased() as NSString).length
            s.addAttribute(
                .foregroundColor, value: NSColor.black.withAlphaComponent(0.35),
                range: NSRange(location: 0, length: min(typedUTF16, s.length)))
        }
        label.attributedStringValue = s
        label.alignment = .center
        label.wantsLayer = true
        label.layer?.backgroundColor = Overlay.hintYellow.withAlphaComponent(row.label.isEmpty ? 0 : 0.9).cgColor
        label.layer?.cornerRadius = 4

        let icon = NSImageView(image: row.icon ?? NSImage())
        icon.imageScaling = .scaleProportionallyUpOrDown

        let app = NSTextField(labelWithString: row.appName)
        app.font = .systemFont(ofSize: 13, weight: .semibold)
        app.lineBreakMode = .byTruncatingTail

        let title = NSTextField(labelWithString: row.title)
        title.font = .systemFont(ofSize: 13)
        title.textColor = .secondaryLabelColor
        title.lineBreakMode = .byTruncatingTail

        let age = NSTextField(labelWithString: row.ageLabel)
        age.font = .monospacedDigitSystemFont(ofSize: 12, weight: .regular)
        age.textColor = .secondaryLabelColor
        age.alignment = .right
        let rowView = NSView()
        let columns: [NSView] = [icon, app, label, title, age]
        for column in columns {
            column.translatesAutoresizingMaskIntoConstraints = false
            rowView.addSubview(column)
            column.centerYAnchor.constraint(equalTo: rowView.centerYAnchor).isActive = true
        }
        for (left, right) in zip(columns, columns.dropFirst()) {
            right.leadingAnchor.constraint(equalTo: left.trailingAnchor, constant: 10).isActive = true
        }
        rowView.wantsLayer = true
        rowView.layer?.cornerRadius = 6
        if selected {
            rowView.layer?.backgroundColor = NSColor.selectedContentBackgroundColor.withAlphaComponent(0.6).cgColor
        }
        NSLayoutConstraint.activate([
            icon.leadingAnchor.constraint(equalTo: rowView.leadingAnchor, constant: Self.rowInset),
            age.trailingAnchor.constraint(equalTo: rowView.trailingAnchor, constant: -Self.rowInset),
            label.widthAnchor.constraint(equalToConstant: 48),
            icon.widthAnchor.constraint(equalToConstant: 20),
            icon.heightAnchor.constraint(equalToConstant: 20),
            app.widthAnchor.constraint(equalToConstant: 150),
            age.widthAnchor.constraint(equalToConstant: 72),
            rowView.heightAnchor.constraint(equalToConstant: Self.rowHeight),
            rowView.widthAnchor.constraint(equalToConstant: Self.contentWidth),
        ])
        return rowView
    }
}
