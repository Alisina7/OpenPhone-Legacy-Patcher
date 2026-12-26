import Cocoa

enum AppTheme {
    static let windowWidth: CGFloat = 710
    static let windowHeight: CGFloat = 570

    static var accentColor: NSColor {
        if #available(macOS 10.14, *) {
            return NSColor.controlAccentColor
        }
        return NSColor.systemBlue
    }

    static var cardBackground: NSColor {
        NSColor.controlBackgroundColor
    }

    static var cardHoverBackground: NSColor {
        NSColor.selectedControlColor.withAlphaComponent(0.14)
    }

    static var hairline: NSColor {
        NSColor.separatorColor.withAlphaComponent(0.55)
    }

    static var badgeNeutralBg: NSColor {
        NSColor.secondaryLabelColor.withAlphaComponent(0.12)
    }

    static var badgeOkColor: NSColor {
        NSColor(calibratedRed: 0.16, green: 0.58, blue: 0.34, alpha: 1.0)
    }

    static var badgeWarnColor: NSColor {
        NSColor(calibratedRed: 0.78, green: 0.49, blue: 0.08, alpha: 1.0)
    }

    static var badgeErrorColor: NSColor {
        NSColor(calibratedRed: 0.74, green: 0.21, blue: 0.21, alpha: 1.0)
    }

    static func titleFont(size: CGFloat = 20) -> NSFont {
        NSFont.systemFont(ofSize: size, weight: .semibold)
    }

    static func sectionFont(size: CGFloat = 11) -> NSFont {
        NSFont.systemFont(ofSize: size, weight: .semibold)
    }

    static func bodyFont(size: CGFloat = 12.5) -> NSFont {
        NSFont.systemFont(ofSize: size, weight: .regular)
    }

    static func monoFont(size: CGFloat = 11.5) -> NSFont {
        NSFont.monospacedSystemFont(ofSize: size, weight: .regular)
    }
}

final class PillBadgeView: NSView {
    private let dot = NSView()
    private let label = NSTextField(labelWithString: "")
    private var labelLeadingWithDot: NSLayoutConstraint!
    private var labelLeadingNoDot: NSLayoutConstraint!

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.cornerRadius = 10
        layer?.masksToBounds = true
        translatesAutoresizingMaskIntoConstraints = false

        dot.wantsLayer = true
        dot.layer?.cornerRadius = 3.5
        dot.translatesAutoresizingMaskIntoConstraints = false

        label.font = NSFont.systemFont(ofSize: 11, weight: .medium)
        label.textColor = .labelColor
        label.translatesAutoresizingMaskIntoConstraints = false

        addSubview(dot)
        addSubview(label)

        labelLeadingWithDot = label.leadingAnchor.constraint(equalTo: dot.trailingAnchor, constant: 5)
        labelLeadingNoDot = label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10)

        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 21),
            dot.widthAnchor.constraint(equalToConstant: 7),
            dot.heightAnchor.constraint(equalToConstant: 7),
            dot.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            dot.centerYAnchor.constraint(equalTo: centerYAnchor),
            labelLeadingWithDot,
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            label.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not supported") }

    func configure(text: String, color: NSColor, showDot: Bool = true) {
        label.stringValue = text
        label.textColor = color
        dot.isHidden = !showDot
        labelLeadingWithDot.isActive = showDot
        labelLeadingNoDot.isActive = !showDot
        dot.layer?.backgroundColor = color.cgColor
        layer?.backgroundColor = color.withAlphaComponent(0.12).cgColor
        layer?.borderWidth = 0.75
        layer?.borderColor = color.withAlphaComponent(0.28).cgColor
    }
}

final class ActionCardView: NSControl {
    private let iconPlate = NSView()
    private let iconView = NSImageView()
    private let titleLabel = NSTextField(labelWithString: "")
    private let subtitleLabel = NSTextField(wrappingLabelWithString: "")
    private let chevronView = NSImageView()
    private var trackingAreaRef: NSTrackingArea?
    private var isHovered = false
    private var isPressed = false
    private var iconKind: Icons.Kind = .buildInstall
    private var onActivate: (() -> Void)?

    init(icon: Icons.Kind, title: String, subtitle: String, action: @escaping () -> Void) {
        self.iconKind = icon
        self.onActivate = action
        super.init(frame: .zero)
        wantsLayer = true
        layer?.cornerRadius = 11
        layer?.borderWidth = 1.0
        translatesAutoresizingMaskIntoConstraints = false

        iconPlate.wantsLayer = true
        iconPlate.layer?.cornerRadius = 9
        iconPlate.translatesAutoresizingMaskIntoConstraints = false

        iconView.image = Icons.image(icon, size: 22, template: true)
        iconView.contentTintColor = AppTheme.accentColor
        iconView.translatesAutoresizingMaskIntoConstraints = false
        iconPlate.addSubview(iconView)

        titleLabel.stringValue = title
        titleLabel.font = NSFont.systemFont(ofSize: 13.5, weight: .semibold)
        titleLabel.textColor = .labelColor
        titleLabel.lineBreakMode = .byTruncatingTail
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        subtitleLabel.stringValue = subtitle
        subtitleLabel.font = NSFont.systemFont(ofSize: 11.5, weight: .regular)
        subtitleLabel.textColor = .secondaryLabelColor
        subtitleLabel.maximumNumberOfLines = 2
        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false

        chevronView.image = Icons.image(.chevronForward, size: 13, template: true)
        chevronView.contentTintColor = .tertiaryLabelColor
        chevronView.translatesAutoresizingMaskIntoConstraints = false

        addSubview(iconPlate)
        addSubview(titleLabel)
        addSubview(subtitleLabel)
        addSubview(chevronView)

        NSLayoutConstraint.activate([
            heightAnchor.constraint(greaterThanOrEqualToConstant: 106),
            iconPlate.widthAnchor.constraint(equalToConstant: 40),
            iconPlate.heightAnchor.constraint(equalToConstant: 40),
            iconPlate.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            iconPlate.topAnchor.constraint(equalTo: topAnchor, constant: 16),

            iconView.centerXAnchor.constraint(equalTo: iconPlate.centerXAnchor),
            iconView.centerYAnchor.constraint(equalTo: iconPlate.centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 22),
            iconView.heightAnchor.constraint(equalToConstant: 22),

            chevronView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
            chevronView.topAnchor.constraint(equalTo: topAnchor, constant: 20),
            chevronView.widthAnchor.constraint(equalToConstant: 13),
            chevronView.heightAnchor.constraint(equalToConstant: 13),

            titleLabel.leadingAnchor.constraint(equalTo: iconPlate.trailingAnchor, constant: 12),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: chevronView.leadingAnchor, constant: -6),
            titleLabel.topAnchor.constraint(equalTo: topAnchor, constant: 16),

            subtitleLabel.leadingAnchor.constraint(equalTo: iconPlate.trailingAnchor, constant: 12),
            subtitleLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            subtitleLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 4),
            subtitleLabel.bottomAnchor.constraint(lessThanOrEqualTo: bottomAnchor, constant: -14),
        ])

        updateAppearance()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not supported") }

    func updateContent(title: String, subtitle: String) {
        titleLabel.stringValue = title
        subtitleLabel.stringValue = subtitle
        chevronView.image = Icons.image(.chevronForward, size: 13, template: true)
        let align: NSTextAlignment = L10n.shared.isRTL ? .right : .left
        titleLabel.alignment = align
        subtitleLabel.alignment = align
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateAppearance()
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let ta = trackingAreaRef { removeTrackingArea(ta) }
        let opts: NSTrackingArea.Options = [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect]
        let ta = NSTrackingArea(rect: bounds, options: opts, owner: self, userInfo: nil)
        addTrackingArea(ta)
        trackingAreaRef = ta
    }

    override func mouseEntered(with event: NSEvent) {
        isHovered = true
        updateAppearance()
    }

    override func mouseExited(with event: NSEvent) {
        isHovered = false
        isPressed = false
        updateAppearance()
    }

    override func mouseDown(with event: NSEvent) {
        guard isEnabled else { return }
        isPressed = true
        updateAppearance()
    }

    override func mouseUp(with event: NSEvent) {
        let inside = bounds.contains(convert(event.locationInWindow, from: nil))
        let shouldFire = isPressed && inside && isEnabled
        isPressed = false
        updateAppearance()
        if shouldFire {
            onActivate?()
        }
    }

    private func updateAppearance() {
        if !isEnabled {
            layer?.backgroundColor = NSColor.controlBackgroundColor.withAlphaComponent(0.5).cgColor
            layer?.borderColor = AppTheme.hairline.withAlphaComponent(0.35).cgColor
            alphaValue = 0.65
        } else {
            alphaValue = 1.0
            if isPressed {
                layer?.backgroundColor = AppTheme.accentColor.withAlphaComponent(0.14).cgColor
                layer?.borderColor = AppTheme.accentColor.withAlphaComponent(0.55).cgColor
            } else if isHovered {
                layer?.backgroundColor = AppTheme.cardHoverBackground.cgColor
                layer?.borderColor = AppTheme.accentColor.withAlphaComponent(0.42).cgColor
            } else {
                layer?.backgroundColor = AppTheme.cardBackground.cgColor
                layer?.borderColor = AppTheme.hairline.cgColor
            }
        }
        iconPlate.layer?.backgroundColor = AppTheme.accentColor.withAlphaComponent(isHovered ? 0.16 : 0.10).cgColor
        layer?.borderWidth = isHovered ? 1.15 : 1.0
    }
}
