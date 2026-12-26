import Cocoa

struct LivePatchRequest {
    let mode: String
    let host: String
    let port: String
    let keyPath: String
    let flags: [String]
    let title: String
}

final class LivePatchSheetController: NSWindowController {
    private let modeSegment = NSSegmentedControl()
    private let hostField = NSTextField()
    private let portField = NSTextField()
    private let keyField = NSTextField()
    private let thermalCheck = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    private let audioCheck = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    private let smsCheck = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    private let restartAudioCheck = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    private let warningLabel = NSTextField(labelWithString: "")

    private let defaultKeyPath: String
    var onSubmit: ((LivePatchRequest) -> Void)?

    init(repoRoot: String) {
        self.defaultKeyPath = (repoRoot as NSString).appendingPathComponent("artifacts/portssh_key")
        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 540, height: 440),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        win.title = L10n.shared.s("live.title")
        super.init(window: win)
        buildUI()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not supported") }

    private func buildUI() {
        guard let win = window, let content = win.contentView else { return }
        content.userInterfaceLayoutDirection = L10n.shared.layoutDirection
        let align: NSTextAlignment = L10n.shared.isRTL ? .right : .left

        let title = NSTextField(labelWithString: L10n.shared.s("live.title"))
        title.font = NSFont.systemFont(ofSize: 16, weight: .semibold)
        title.alignment = align
        title.translatesAutoresizingMaskIntoConstraints = false

        let sub = NSTextField(wrappingLabelWithString: L10n.shared.s("live.subtitle"))
        sub.font = AppTheme.bodyFont(size: 12)
        sub.textColor = .secondaryLabelColor
        sub.alignment = align
        sub.translatesAutoresizingMaskIntoConstraints = false

        let sep1 = NSBox(); sep1.boxType = .separator; sep1.translatesAutoresizingMaskIntoConstraints = false

        let transportLabel = NSTextField(labelWithString: L10n.shared.s("live.transport"))
        transportLabel.font = AppTheme.sectionFont(size: 11.5)
        transportLabel.textColor = .secondaryLabelColor
        transportLabel.alignment = align
        transportLabel.translatesAutoresizingMaskIntoConstraints = false

        modeSegment.segmentCount = 2
        modeSegment.setLabel(L10n.shared.s("live.mode.usb"), forSegment: 0)
        modeSegment.setLabel(L10n.shared.s("live.mode.wifi"), forSegment: 1)
        modeSegment.selectedSegment = 0
        modeSegment.target = self
        modeSegment.action = #selector(modeChanged)
        modeSegment.translatesAutoresizingMaskIntoConstraints = false

        let hostLabel = NSTextField(labelWithString: L10n.shared.s("live.host"))
        hostLabel.font = AppTheme.bodyFont(size: 12)
        hostLabel.alignment = align
        hostLabel.translatesAutoresizingMaskIntoConstraints = false

        hostField.placeholderString = "192.168.1.50"
        hostField.isEnabled = false
        hostField.translatesAutoresizingMaskIntoConstraints = false

        let portLabel = NSTextField(labelWithString: L10n.shared.s("live.port"))
        portLabel.font = AppTheme.bodyFont(size: 12)
        portLabel.alignment = align
        portLabel.translatesAutoresizingMaskIntoConstraints = false

        portField.stringValue = "2222"
        portField.translatesAutoresizingMaskIntoConstraints = false

        let keyLabel = NSTextField(labelWithString: L10n.shared.s("live.key"))
        keyLabel.font = AppTheme.bodyFont(size: 12)
        keyLabel.alignment = align
        keyLabel.translatesAutoresizingMaskIntoConstraints = false

        keyField.stringValue = defaultKeyPath
        keyField.font = AppTheme.monoFont(size: 11)
        keyField.translatesAutoresizingMaskIntoConstraints = false

        let chooseKeyBtn = NSButton(title: L10n.shared.s("btn.choose"), target: self, action: #selector(chooseKey))
        chooseKeyBtn.bezelStyle = .rounded
        chooseKeyBtn.translatesAutoresizingMaskIntoConstraints = false

        let patchesLabel = NSTextField(labelWithString: L10n.shared.s("live.patches"))
        patchesLabel.font = AppTheme.sectionFont(size: 11.5)
        patchesLabel.textColor = .secondaryLabelColor
        patchesLabel.alignment = align
        patchesLabel.translatesAutoresizingMaskIntoConstraints = false

        thermalCheck.title = L10n.shared.s("live.opt.thermal")
        thermalCheck.state = .on
        audioCheck.title = L10n.shared.s("live.opt.audio")
        audioCheck.state = .on
        smsCheck.title = L10n.shared.s("live.opt.sms")
        smsCheck.state = .on
        restartAudioCheck.title = L10n.shared.s("live.opt.restart_audio")
        restartAudioCheck.state = .off

        let checkStack = NSStackView(views: [thermalCheck, audioCheck, smsCheck, restartAudioCheck])
        checkStack.orientation = .vertical
        checkStack.alignment = .leading
        checkStack.spacing = 8
        checkStack.translatesAutoresizingMaskIntoConstraints = false

        warningLabel.stringValue = ""
        warningLabel.font = AppTheme.bodyFont(size: 11.5)
        warningLabel.textColor = AppTheme.badgeErrorColor
        warningLabel.alignment = align
        warningLabel.translatesAutoresizingMaskIntoConstraints = false

        let sep2 = NSBox(); sep2.boxType = .separator; sep2.translatesAutoresizingMaskIntoConstraints = false

        let diagBtn = NSButton(title: L10n.shared.s("btn.diag"), target: self, action: #selector(handleDiag))
        diagBtn.bezelStyle = .rounded
        diagBtn.translatesAutoresizingMaskIntoConstraints = false

        let cancelBtn = NSButton(title: L10n.shared.s("btn.cancel"), target: self, action: #selector(handleCancel))
        cancelBtn.bezelStyle = .rounded
        cancelBtn.keyEquivalent = "\u{1b}"
        cancelBtn.translatesAutoresizingMaskIntoConstraints = false

        let applyBtn = NSButton(title: L10n.shared.s("btn.apply"), target: self, action: #selector(handleApply))
        applyBtn.bezelStyle = .rounded
        applyBtn.keyEquivalent = "\r"
        applyBtn.translatesAutoresizingMaskIntoConstraints = false

        for v in [title, sub, sep1, transportLabel, modeSegment, hostLabel, hostField, portLabel, portField,
                  keyLabel, keyField, chooseKeyBtn, patchesLabel, checkStack, warningLabel, sep2, diagBtn, cancelBtn, applyBtn] {
            content.addSubview(v)
        }

        NSLayoutConstraint.activate([
            title.topAnchor.constraint(equalTo: content.topAnchor, constant: 18),
            title.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),
            title.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),

            sub.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 4),
            sub.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),
            sub.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),

            sep1.topAnchor.constraint(equalTo: sub.bottomAnchor, constant: 12),
            sep1.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            sep1.trailingAnchor.constraint(equalTo: content.trailingAnchor),

            transportLabel.topAnchor.constraint(equalTo: sep1.bottomAnchor, constant: 14),
            transportLabel.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),

            modeSegment.topAnchor.constraint(equalTo: transportLabel.bottomAnchor, constant: 6),
            modeSegment.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),
            modeSegment.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),

            hostLabel.topAnchor.constraint(equalTo: modeSegment.bottomAnchor, constant: 12),
            hostLabel.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),
            hostLabel.widthAnchor.constraint(equalToConstant: 80),

            hostField.centerYAnchor.constraint(equalTo: hostLabel.centerYAnchor),
            hostField.leadingAnchor.constraint(equalTo: hostLabel.trailingAnchor, constant: 6),
            hostField.widthAnchor.constraint(equalToConstant: 180),

            portLabel.centerYAnchor.constraint(equalTo: hostLabel.centerYAnchor),
            portLabel.leadingAnchor.constraint(equalTo: hostField.trailingAnchor, constant: 16),

            portField.centerYAnchor.constraint(equalTo: hostLabel.centerYAnchor),
            portField.leadingAnchor.constraint(equalTo: portLabel.trailingAnchor, constant: 6),
            portField.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),

            keyLabel.topAnchor.constraint(equalTo: hostLabel.bottomAnchor, constant: 12),
            keyLabel.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),

            keyField.topAnchor.constraint(equalTo: keyLabel.bottomAnchor, constant: 5),
            keyField.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),
            keyField.trailingAnchor.constraint(equalTo: chooseKeyBtn.leadingAnchor, constant: -8),

            chooseKeyBtn.centerYAnchor.constraint(equalTo: keyField.centerYAnchor),
            chooseKeyBtn.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),

            patchesLabel.topAnchor.constraint(equalTo: keyField.bottomAnchor, constant: 16),
            patchesLabel.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),

            checkStack.topAnchor.constraint(equalTo: patchesLabel.bottomAnchor, constant: 8),
            checkStack.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),
            checkStack.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),

            warningLabel.topAnchor.constraint(equalTo: checkStack.bottomAnchor, constant: 8),
            warningLabel.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),
            warningLabel.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),

            sep2.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            sep2.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            sep2.bottomAnchor.constraint(equalTo: applyBtn.topAnchor, constant: -12),

            diagBtn.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),
            diagBtn.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -16),

            applyBtn.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),
            applyBtn.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -16),

            cancelBtn.trailingAnchor.constraint(equalTo: applyBtn.leadingAnchor, constant: -10),
            cancelBtn.centerYAnchor.constraint(equalTo: applyBtn.centerYAnchor),
        ])
    }

    @objc private func modeChanged() {
        hostField.isEnabled = (modeSegment.selectedSegment == 1)
    }

    @objc private func chooseKey() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.showsHiddenFiles = true
        guard let win = window else { return }
        panel.beginSheetModal(for: win) { [weak self] resp in
            guard resp == .OK, let url = panel.url else { return }
            self?.keyField.stringValue = url.path
        }
    }

    @objc private func handleDiag() {
        submit(flags: ["--diag"], title: L10n.shared.s("task.diag"))
    }

    @objc private func handleApply() {
        var flags: [String] = []
        if thermalCheck.state == .on { flags.append("--thermal") }
        if audioCheck.state == .on { flags.append("--audio") }
        if smsCheck.state == .on { flags.append("--sms") }
        if restartAudioCheck.state == .on && audioCheck.state != .on { flags.append("--restart-audio") }
        guard !flags.isEmpty else {
            warningLabel.stringValue = L10n.shared.s("live.no_selection")
            return
        }
        flags.append("--diag")
        submit(flags: flags, title: L10n.shared.s("task.live"))
    }

    private func submit(flags: [String], title: String) {
        let mode = modeSegment.selectedSegment == 0 ? "usb" : "wifi"
        let req = LivePatchRequest(
            mode: mode,
            host: hostField.stringValue.trimmingCharacters(in: .whitespaces),
            port: portField.stringValue.trimmingCharacters(in: .whitespaces).isEmpty ? "2222" : portField.stringValue.trimmingCharacters(in: .whitespaces),
            keyPath: keyField.stringValue.trimmingCharacters(in: .whitespaces),
            flags: flags,
            title: title
        )
        closeSheet()
        onSubmit?(req)
    }

    @objc private func handleCancel() {
        closeSheet()
    }

    private func closeSheet() {
        if let win = window, let parent = win.sheetParent {
            parent.endSheet(win)
        } else {
            window?.close()
        }
    }
}
