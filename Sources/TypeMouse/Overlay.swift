import AppKit
import QuartzCore
import TypeMouseCore

/// One label to draw.
struct LabelSpec {
    enum Style { case normal, highlighted, outline, region }
    struct Caption {
        let appName: String
        let windowTitle: String?
        let icon: CGImage?
        let maxWidth: CGFloat
    }

    var text: String
    var typedCount: Int
    var rect: CGRect  // AX coordinates
    var style: Style
    /// Overrides the overlay's font size for this label.
    var fontSize: CGFloat? = nil
    var caption: Caption? = nil
    var tint: NSColor? = nil
}

/// Click-through, transparent windows (one per screen) that draw labels with Core Animation.
/// They never take focus, so the target app keeps its menus and popovers open.
@MainActor
final class Overlay {
    private var windows: [(screen: NSScreen, window: NSWindow)] = []
    private let windowLevel: NSWindow.Level
    var fontSize: CGFloat = 12

    static let level = NSWindow.Level(rawValue: NSWindow.Level.popUpMenu.rawValue + 1)
    static let hintYellow = NSColor(srgbRed: 1, green: 0.85, blue: 0.2, alpha: 1)

    init(windowLevel: NSWindow.Level = Overlay.level) { self.windowLevel = windowLevel }

    func render(_ labels: [LabelSpec], banner: String? = nil, bannerPoint: CGPoint? = nil) {
        syncWindows()
        let primaryHeight = AX.primaryHeight
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for (_, w) in windows { w.contentView?.layer?.sublayers = nil }

        for spec in labels {
            let cocoa = Geometry.cocoaRect(fromAX: spec.rect, primaryHeight: primaryHeight)
            let center = CGPoint(x: cocoa.midX, y: cocoa.midY)
            guard let (screen, window) = windows.first(where: { $0.screen.frame.contains(center) }) ?? windows.first,
                let root = window.contentView?.layer
            else { continue }
            let local = cocoa.offsetBy(dx: -screen.frame.minX, dy: -screen.frame.minY)
            if spec.style == .outline || spec.style == .highlighted {
                root.addSublayer(outline(local, strong: spec.style == .highlighted))
            }
            if spec.style == .region {
                let box = outline(local.insetBy(dx: 3, dy: 3), strong: true)
                box.borderWidth = 3
                root.addSublayer(box)
            }
            if !spec.text.isEmpty {
                let scale = screen.backingScaleFactor
                if let caption = spec.caption {
                    addCaptionedLabel(spec, caption: caption, preview: local, to: root, scale: scale)
                } else {
                    root.addSublayer(label(spec, in: local, bounds: root.bounds, scale: scale))
                }
            }
        }

        let bannerScreen = bannerPoint.map { point in
            Geometry.cocoaRect(fromAX: CGRect(origin: point, size: .zero), primaryHeight: primaryHeight).origin
        }
        if let banner,
            let (screen, window) = windows.first(where: { entry in
                bannerScreen.map { entry.screen.frame.contains($0) } ?? (entry.screen == NSScreen.main)
            }) ?? windows.first,
            let root = window.contentView?.layer
        {
            let panel = bannerLayer(
                banner, maxWidth: root.bounds.width, scale: screen.backingScaleFactor)
            panel.frame.origin = CGPoint(x: root.bounds.midX - panel.bounds.width / 2, y: root.bounds.maxY - 140)
            root.addSublayer(panel)
        }
        CATransaction.commit()
        for (_, w) in windows { w.orderFrontRegardless() }
    }

    func hide() {
        for (_, w) in windows {
            w.contentView?.layer?.sublayers = nil
            w.orderOut(nil)
        }
    }

    // MARK: - Windows

    private func syncWindows() {
        let screens = NSScreen.screens
        if windows.count == screens.count, zip(windows, screens).allSatisfy({ $0.screen.frame == $1.frame }) { return }
        for entry in windows { entry.window.orderOut(nil) }
        windows = screens.map { screen in
            let w = NSWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
            w.isOpaque = false
            w.backgroundColor = .clear
            w.hasShadow = false
            w.ignoresMouseEvents = true
            w.level = windowLevel
            w.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
            w.animationBehavior = .none
            w.isReleasedWhenClosed = false
            let v = NSView(frame: CGRect(origin: .zero, size: screen.frame.size))
            v.wantsLayer = true
            w.contentView = v
            w.setFrame(screen.frame, display: false)
            return (screen, w)
        }
    }

    // MARK: - Layers

    private func addCaptionedLabel(
        _ spec: LabelSpec, caption: LabelSpec.Caption, preview: CGRect, to root: CALayer, scale: CGFloat
    ) {
        let visible = preview.intersection(root.bounds)
        guard !visible.isEmpty else { return }
        let center = CGRect(x: visible.midX, y: visible.midY, width: 0, height: 0)
        let badge = label(spec, in: center, bounds: root.bounds, scale: scale)
        let inset = visible.insetBy(dx: 6, dy: 6)
        let maxWidth = min(caption.maxWidth, inset.width)
        if maxWidth >= 44 {
            let name = panelText(caption.appName, font: .systemFont(ofSize: 16, weight: .semibold))
            let title = caption.windowTitle.map { panelText($0, font: .systemFont(ofSize: 12, weight: .medium)) }
            let lines = [name] + (title.map { [$0] } ?? [])
            let icons = caption.icon.map { [($0, CGFloat(28)), ($0, CGFloat(16))] } ?? []
            let variants =
                icons.map { (lines, Optional($0)) } + [(lines, nil)]
                + (title.map { [([$0], nil)] } ?? [])
            for (lines, icon) in variants {
                let panel = textPanel(
                    lines, maxWidth: maxWidth, padding: CGSize(width: 8, height: 4),
                    alignment: .center, scale: scale, icon: icon)
                guard
                    let layout = Geometry.captionedBadge(
                        badge: badge.bounds.size, caption: panel.bounds.size, in: inset)
                else { continue }
                badge.frame = layout.badge
                panel.frame = layout.caption
                root.addSublayer(panel)
                break
            }
        }
        root.addSublayer(badge)
    }

    private func label(_ spec: LabelSpec, in rect: CGRect, bounds: CGRect, scale: CGFloat) -> CALayer {
        let pointSize = spec.fontSize ?? fontSize
        let font = NSFont.monospacedSystemFont(ofSize: pointSize, weight: .bold)
        // Padding, corners, border, and shadow grow with the font. At 12 pt they match the original look.
        let k = max(1, pointSize / 12)
        let highlighted = spec.style == .highlighted
        let fg = highlighted ? NSColor.white : NSColor.black
        let s = NSMutableAttributedString(
            string: spec.text.uppercased(), attributes: [.font: font, .foregroundColor: fg])
        if spec.typedCount > 0 {
            let typedUTF16 = (String(spec.text.prefix(spec.typedCount)).uppercased() as NSString).length
            s.addAttribute(
                .foregroundColor, value: fg.withAlphaComponent(0.35),
                range: NSRange(location: 0, length: min(typedUTF16, s.length)))
        }
        let textSize = s.size()
        let pad = CGSize(width: 4 * k, height: 1 * k)
        let size = CGSize(width: ceil(textSize.width) + pad.width * 2, height: ceil(textSize.height) + pad.height * 2)

        // Small targets: centered. Wide targets: at the left edge, so labels do not land on text.
        var origin =
            rect.width < size.width * 3
            ? CGPoint(x: rect.midX - size.width / 2, y: rect.midY - size.height / 2)
            : CGPoint(x: rect.minX + 2, y: rect.midY - size.height / 2)
        origin.x = min(max(origin.x, bounds.minX), bounds.maxX - size.width)
        origin.y = min(max(origin.y, bounds.minY), bounds.maxY - size.height)

        let box = CALayer()
        box.frame = CGRect(origin: origin, size: size)
        box.backgroundColor = (highlighted ? NSColor.systemBlue : spec.tint ?? Self.hintYellow).cgColor
        box.cornerRadius = 3 * k
        box.borderWidth = min(0.5 * k, 3)
        box.borderColor = NSColor.black.withAlphaComponent(0.5).cgColor
        box.shadowOpacity = 0.3
        box.shadowRadius = 1.5 * k
        box.shadowOffset = CGSize(width: 0, height: -1 * k)

        let text = CATextLayer()
        text.string = s
        text.contentsScale = scale
        text.frame = CGRect(
            x: pad.width, y: pad.height - 0.5, width: ceil(textSize.width), height: ceil(textSize.height))
        box.addSublayer(text)
        return box
    }

    private func outline(_ rect: CGRect, strong: Bool) -> CALayer {
        let l = CALayer()
        l.frame = rect.insetBy(dx: -2, dy: -2)
        l.borderColor = NSColor.systemBlue.withAlphaComponent(strong ? 0.95 : 0.45).cgColor
        l.borderWidth = strong ? 2.5 : 1
        l.cornerRadius = 4
        if strong { l.backgroundColor = NSColor.systemBlue.withAlphaComponent(0.08).cgColor }
        return l
    }

    private func bannerLayer(_ banner: String, maxWidth: CGFloat, scale: CGFloat) -> CALayer {
        let text = panelText(banner, font: .monospacedSystemFont(ofSize: 15, weight: .medium))
        return textPanel(
            [text], minWidth: 280, maxWidth: maxWidth, padding: CGSize(width: 14, height: 8),
            alignment: .left, scale: scale)
    }

    private func panelText(_ text: String, font: NSFont) -> NSAttributedString {
        NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: NSColor.white])
    }

    private func textPanel(
        _ lines: [NSAttributedString], minWidth: CGFloat = 0, maxWidth: CGFloat, padding: CGSize,
        alignment: CATextLayerAlignmentMode, scale: CGFloat, icon: (image: CGImage, size: CGFloat)? = nil
    ) -> CALayer {
        let sizes = lines.map { $0.size() }
        let textWidth = ceil(sizes.map(\.width).max() ?? 0)
        let horizontalPadding = min(padding.width, maxWidth / 4)
        let iconHeight = icon.map { $0.size + 4 } ?? 0
        let width = min(maxWidth, max(minWidth, max(textWidth, icon?.size ?? 0) + horizontalPadding * 2))
        let height = sizes.reduce(2 * padding.height + iconHeight) { $0 + ceil($1.height) }
        let box = CALayer()
        box.frame = CGRect(x: 0, y: 0, width: width, height: height)
        box.backgroundColor = NSColor.black.withAlphaComponent(0.8).cgColor
        box.cornerRadius = 8
        let lineWidth = width - horizontalPadding * 2
        var top = height - padding.height
        if let icon {
            let layer = CALayer()
            layer.contents = icon.image
            layer.contentsGravity = .resizeAspect
            layer.frame = CGRect(x: (width - icon.size) / 2, y: top - icon.size, width: icon.size, height: icon.size)
            box.addSublayer(layer)
            top -= iconHeight
        }
        for (line, size) in zip(lines, sizes) {
            let lineHeight = ceil(size.height)
            top -= lineHeight
            let layer = CATextLayer()
            layer.string = line
            layer.contentsScale = scale
            layer.alignmentMode = alignment
            layer.isWrapped = false
            layer.truncationMode = .end
            layer.frame = CGRect(
                x: horizontalPadding, y: top,
                width: lineWidth, height: lineHeight)
            box.addSublayer(layer)
        }
        return box
    }
}
