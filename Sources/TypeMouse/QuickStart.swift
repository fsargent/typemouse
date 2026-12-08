import AppKit
import Observation
import SwiftUI
import TypeMouseCore

@MainActor
@Observable
final class QuickStartController: NSObject, NSWindowDelegate {
    enum Step {
        case welcome, click, missionControl, windowList, finished

        var title: String {
            switch self {
            case .welcome: return "Meet TypeMouse"
            case .click: return "Click with the keyboard"
            case .missionControl: return "Choose a window in Mission Control"
            case .windowList: return "Find a window in the list"
            case .finished: return "You’re ready"
            }
        }

        var icon: String {
            switch self {
            case .welcome: return "keyboard"
            case .click: return "cursorarrow.rays"
            case .missionControl: return "rectangle.3.group"
            case .windowList: return "list.bullet"
            case .finished: return "checkmark"
            }
        }
    }

    static let missionWindowTitle = "TypeMouse Practice Window"
    static let listWindowTitle = "TypeMouse Pocket Note"
    private(set) var step = Step.welcome
    private var window: NSWindow?
    private var practiceWindow: NSWindow?
    var isVisible: Bool { window?.isVisible == true }

    let openAccessibility: () -> Void
    let setCapsLock: (Bool) -> Bool
    let startClickMode: () -> Void
    let stopClickMode: () -> Void

    init(
        openAccessibility: @escaping () -> Void, setCapsLock: @escaping (Bool) -> Bool,
        startClickMode: @escaping () -> Void, stopClickMode: @escaping () -> Void
    ) {
        self.openAccessibility = openAccessibility
        self.setCapsLock = setCapsLock
        self.startClickMode = startClickMode
        self.stopClickMode = stopClickMode
    }

    func show(config: Config) {
        if !isVisible {
            step = .welcome
            let view = QuickStartView(tutorial: self, config: config)
            let window = NSWindow(contentViewController: NSHostingController(rootView: view))
            window.title = "TypeMouse Quick Start"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.delegate = self
            window.center()
            self.window = window
        }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }

    func next() {
        switch step {
        case .welcome:
            step = .click
            NSApp.activate()
            window?.makeKeyAndOrderFront(nil)
            // Give AppKit time to expose the new SwiftUI controls to Accessibility.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
                guard let self, self.step == .click, self.window?.isKeyWindow == true else { return }
                self.startClickMode()
            }
        case .click:
            stopClickMode()
            step = .missionControl
            openPracticeWindow(tiny: false)
        case .missionControl:
            closePracticeWindow()
            step = .windowList
            openPracticeWindow(tiny: true)
            window?.makeKeyAndOrderFront(nil)
        case .windowList:
            closePracticeWindow()
            step = .finished
            window?.makeKeyAndOrderFront(nil)
        case .finished:
            window?.close()
        }
    }

    var listPracticeWindow: WindowInfo? {
        guard step == .windowList, let practiceWindow, practiceWindow.isVisible else { return nil }
        let app = NSRunningApplication.current
        let number = CGWindowID(practiceWindow.windowNumber)
        let axApp = AXUIElementCreateApplication(app.processIdentifier)
        let axWindow = axApp.elements(kAXWindowsAttribute).first { $0.windowID == number }
        return WindowInfo(app: app, window: axWindow, id: number, title: practiceWindow.title, minimized: false)
    }

    func selectPracticeWindow(_ info: WindowInfo) -> Bool {
        guard step == .windowList, info.app.processIdentifier == ProcessInfo.processInfo.processIdentifier,
            let practiceWindow, info.id == CGWindowID(practiceWindow.windowNumber)
        else { return false }
        next()
        return true
    }

    func windowDidBecomeKey(_ notification: Notification) {
        guard step == .missionControl, let selected = notification.object as? NSWindow, selected === practiceWindow
        else { return }
        // Let Mission Control finish selecting the preview before opening the next exercise.
        DispatchQueue.main.async { [weak self, weak selected] in
            guard let self, let selected, self.step == .missionControl, selected === self.practiceWindow else { return }
            self.next()
        }
    }

    func windowWillClose(_ notification: Notification) {
        guard let closed = notification.object as? NSWindow, closed === window else { return }
        closePracticeWindow()
        if step == .click { stopClickMode() }
        step = .welcome
        window = nil
    }

    private func openPracticeWindow(tiny: Bool) {
        guard let window else { return }
        let size = tiny ? NSSize(width: 132, height: 42) : NSSize(width: 340, height: 164)
        let icon = tiny ? "note.text" : "rectangle.on.rectangle"
        let view = VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: tiny ? 15 : 38))
                .foregroundStyle(Color.accentColor)
            if !tiny { Text("Mission Control practice").font(.title2.weight(.semibold)) }
        }
        .frame(width: size.width, height: size.height)
        .background(.regularMaterial)
        let practice = NSWindow(contentViewController: NSHostingController(rootView: view))
        practice.title = tiny ? Self.listWindowTitle : Self.missionWindowTitle
        practice.styleMask = [.titled]
        practice.collectionBehavior = tiny ? [.transient, .ignoresCycle] : [.managed]
        practice.isReleasedWhenClosed = false
        practice.delegate = self
        let area = window.screen?.visibleFrame ?? window.frame
        let x = min(window.frame.maxX + 18, area.maxX - practice.frame.width)
        let origin =
            tiny
            ? CGPoint(x: area.minX + 12, y: area.minY + 12)
            : CGPoint(x: x, y: window.frame.midY - practice.frame.height / 2)
        practice.setFrameOrigin(origin)
        practiceWindow = practice
        practice.order(.below, relativeTo: window.windowNumber)
    }

    private func closePracticeWindow() {
        let practice = practiceWindow
        practiceWindow = nil
        practice?.close()
    }
}

private struct QuickStartView: View {
    let tutorial: QuickStartController
    let config: Config
    @State private var useCapsLock: Bool
    @State private var sample = ""
    @State private var saveFailed = false

    init(tutorial: QuickStartController, config: Config) {
        self.tutorial = tutorial
        self.config = config
        _useCapsLock = State(initialValue: config.capsLockToHyper)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 16) {
                Image(systemName: tutorial.step.icon)
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 58, height: 58)
                    .background(Color.accentColor.opacity(0.14), in: .rect(cornerRadius: 17))
                    .accessibilityHidden(true)
                Text(tutorial.step.title)
                    .font(.largeTitle.weight(.semibold))
                    .accessibilityAddTraits(.isHeader)
            }
            VStack(alignment: .leading, spacing: 12) {
                instructions
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
            .background(.regularMaterial, in: .rect(cornerRadius: 16))
            Spacer(minLength: 0)
            if saveFailed {
                Text("Could not save the Caps Lock setting. Try again.").foregroundStyle(.red)
            }
            Divider()
            HStack {
                Label("Press Esc to cancel any mode", systemImage: "escape")
                    .foregroundStyle(.secondary)
                Spacer()
                actions
            }
        }
        .padding(28)
        .frame(width: 620, height: 385)
        .background(alignment: .topLeading) {
            LinearGradient(
                colors: [Color.accentColor.opacity(0.10), .clear], startPoint: .topLeading, endPoint: .center)
        }
    }

    @ViewBuilder private var instructions: some View {
        switch tutorial.step {
        case .welcome:
            Text(
                "Click controls and switch windows from the keyboard. TypeMouse puts letter shortcuts on things you can select."
            )
            Text("Caps Lock can act as Hyper, which presses Control, Option, Shift, and Command together.")
            Text("Use Hyper to set shortcuts that avoid conflicts with ordinary app and system shortcuts.")
            Toggle("Use Caps Lock as Hyper", isOn: $useCapsLock)
            Button("Open Accessibility Settings", action: tutorial.openAccessibility)
        case .click:
            Text("Type the letters on the practice field to focus it, then type a word.")
            TextField("Try typing here", text: $sample)
                .accessibilityLabel("Practice text field")
            Text(openMode(config.hotkeys.click, named: "Click Mode") + " Then type the label on Continue.")
        case .missionControl:
            Text(openMode(config.hotkeys.missionControl, named: "Mission Control"))
            Text("Find **TypeMouse Practice Window**. Type its label or click the preview to continue.")
        case .windowList:
            Text("A tiny window called **TypeMouse Pocket Note** is open. It is hidden from Mission Control.")
            Text(openMode(config.hotkeys.window, named: "the Window List"))
            Text("Press **/**, type **Pocket Note**, then press **Return** to select it.")
        case .finished:
            Text("Open Quick Start from the TypeMouse menu to practice again.")
        }
    }

    @ViewBuilder private var actions: some View {
        switch tutorial.step {
        case .welcome:
            Button("Start practice") {
                saveFailed = !tutorial.setCapsLock(useCapsLock)
                if !saveFailed { tutorial.next() }
            }
            .keyboardShortcut(.defaultAction)
        case .click:
            Button("Continue", action: tutorial.next)
                .keyboardShortcut(.defaultAction)
        case .missionControl, .windowList:
            Button("Skip exercise", action: tutorial.next)
        case .finished:
            Button("Done", action: tutorial.next)
                .keyboardShortcut(.defaultAction)
        }
    }

    private func openMode(_ shortcuts: [String], named name: String) -> String {
        if let shortcut = shortcuts.lazy.compactMap(HotkeySpec.init).first {
            return "Press \(shortcut.displayString) to open \(name)."
        }
        return "Choose \(name) from the TypeMouse menu."
    }
}
