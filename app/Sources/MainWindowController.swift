import Cocoa

final class MainWindowController: NSWindowController {
    private let headerView = NSVisualEffectView()
    private let footerView = NSVisualEffectView()
    private let emblemView = NSImageView()
    private let titleLabel = NSTextField(labelWithString: "")
    private let subtitleLabel = NSTextField(labelWithString: "")
    private let versionBadge = PillBadgeView(frame: .zero)
    private let langPopup = NSPopUpButton()
    private let settingsIconBtn = NSButton()

    private let statusCard = NSView()
    private let statusIcon = NSImageView()
    private let statusTitle = NSTextField(labelWithString: "")
    private let statusDetail = NSTextField(labelWithString: "")
    private let statusBadge = PillBadgeView(frame: .zero)
    private let refreshBtn = NSButton()

    private var installCard: ActionCardView!
    private var bootCard: ActionCardView!
    private var liveCard: ActionCardView!
    private var diagCard: ActionCardView!

    private let fixesHeader = NSTextField(labelWithString: "")
    private let fixBadges: [PillBadgeView] = (0..<4).map { _ in PillBadgeView(frame: .zero) }

    private let creditLabel = NSTextField(labelWithString: "")
    private let openFolderBtn = NSButton()
    private let settingsBtn = NSButton()
    private let consoleBtn = NSButton()

    private let deviceMonitor = DeviceMonitor()
    private let taskRunner = TaskRunner()
    private lazy var consoleSheet = ConsoleSheetController(runner: taskRunner)
    private var latestSnapshot = DeviceSnapshot(mode: .disconnected, productName: "", ecid: nil, cpid: nil, hasBootFiles: false)
    private var activeSheetController: NSWindowController?

    init() {
        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: AppTheme.windowWidth, height: AppTheme.windowHeight),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        win.minSize = NSSize(width: 670, height: 530)
        win.titleVisibility = .hidden
        win.titlebarAppearsTransparent = true
        win.isMovableByWindowBackground = true
        win.center()
        super.init(window: win)

        buildUI()
        applyLocalization()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleLanguageChanged),
            name: .oplpLanguageDidChange,
            object: nil
        )

        taskRunner.onOutput = { [weak self] text in
            self?.consoleSheet.appendOutput(text)
        }
        taskRunner.onFinished = { [weak self] code in
            self?.consoleSheet.finishTask(exitCode: code)
            self?.deviceMonitor.pollNow()
        }

        deviceMonitor.repoRootProvider = { AppSettings.shared.resolvedRepoRoot() }
        deviceMonitor.onUpdate = { [weak self] snap in
            self?.latestSnapshot = snap
            self?.renderStatus(snap)
        }
        deviceMonitor.start()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not supported") }

    private func buildUI() {
        guard let win = window, let root = win.contentView else { return }

        // Header (translucent visual effect)
        headerView.blendingMode = .behindWindow
        headerView.material = .titlebar
        headerView.state = .active
        headerView.translatesAutoresizingMaskIntoConstraints = false

        let emblemPlate = NSView()
        emblemPlate.wantsLayer = true
        emblemPlate.layer?.cornerRadius = 11
        emblemPlate.layer?.backgroundColor = AppTheme.accentColor.withAlphaComponent(0.14).cgColor
        emblemPlate.layer?.borderWidth = 1.0
        emblemPlate.layer?.borderColor = AppTheme.accentColor.withAlphaComponent(0.30).cgColor
        emblemPlate.translatesAutoresizingMaskIntoConstraints = false

        emblemView.image = Icons.image(.appEmblem, size: 26, template: true)
        emblemView.contentTintColor = AppTheme.accentColor
        emblemView.translatesAutoresizingMaskIntoConstraints = false
        emblemPlate.addSubview(emblemView)

        titleLabel.font = AppTheme.titleFont(size: 19)
        titleLabel.textColor = .labelColor
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        subtitleLabel.font = AppTheme.bodyFont(size: 11.5)
        subtitleLabel.textColor = .secondaryLabelColor
        subtitleLabel.lineBreakMode = .byTruncatingTail
        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false

        for opt in L10n.supportedLanguages {
            langPopup.addItem(withTitle: opt.nativeName)
            langPopup.lastItem?.representedObject = opt.code
        }
        if let idx = L10n.supportedLanguages.firstIndex(where: { $0.code == L10n.shared.currentCode }) {
            langPopup.selectItem(at: idx)
        }
        langPopup.controlSize = .small
        langPopup.font = NSFont.systemFont(ofSize: 11.5)
        langPopup.target = self
        langPopup.action = #selector(handleLangPopup)
        langPopup.translatesAutoresizingMaskIntoConstraints = false

        settingsIconBtn.bezelStyle = .rounded
        settingsIconBtn.isBordered = false
        settingsIconBtn.image = Icons.image(.settings, size: 17, template: true)
        settingsIconBtn.contentTintColor = .secondaryLabelColor
        settingsIconBtn.target = self
        settingsIconBtn.action = #selector(openSettings)
        settingsIconBtn.translatesAutoresizingMaskIntoConstraints = false

        let headerSep = NSBox()
        headerSep.boxType = .separator
        headerSep.translatesAutoresizingMaskIntoConstraints = false

        headerView.addSubview(emblemPlate)
        headerView.addSubview(titleLabel)
        headerView.addSubview(versionBadge)
        headerView.addSubview(subtitleLabel)
        headerView.addSubview(langPopup)
        headerView.addSubview(settingsIconBtn)
        headerView.addSubview(headerSep)

        // Status banner card
        statusCard.wantsLayer = true
        statusCard.layer?.cornerRadius = 11
        statusCard.layer?.backgroundColor = NSColor.controlBackgroundColor.cgColor
        statusCard.layer?.borderWidth = 1.0
        statusCard.layer?.borderColor = AppTheme.hairline.cgColor
        statusCard.translatesAutoresizingMaskIntoConstraints = false

        statusIcon.image = Icons.image(.usb, size: 20, template: true)
        statusIcon.contentTintColor = .secondaryLabelColor
        statusIcon.translatesAutoresizingMaskIntoConstraints = false

        statusTitle.font = NSFont.systemFont(ofSize: 13, weight: .semibold)
        statusTitle.textColor = .labelColor
        statusTitle.translatesAutoresizingMaskIntoConstraints = false

        statusDetail.font = AppTheme.monoFont(size: 11)
        statusDetail.textColor = .secondaryLabelColor
        statusDetail.translatesAutoresizingMaskIntoConstraints = false

        refreshBtn.bezelStyle = .rounded
        refreshBtn.controlSize = .small
        refreshBtn.image = Icons.image(.refresh, size: 13, template: true)
        refreshBtn.imagePosition = .imageLeading
        refreshBtn.target = self
        refreshBtn.action = #selector(handleRefresh)
        refreshBtn.translatesAutoresizingMaskIntoConstraints = false

        statusCard.addSubview(statusIcon)
        statusCard.addSubview(statusTitle)
        statusCard.addSubview(statusDetail)
        statusCard.addSubview(statusBadge)
        statusCard.addSubview(refreshBtn)

        // 2x2 Action Grid
        installCard = ActionCardView(icon: .buildInstall, title: "", subtitle: "") { [weak self] in
            self?.launchInstall()
        }
        bootCard = ActionCardView(icon: .bootTethered, title: "", subtitle: "") { [weak self] in
            self?.launchBoot()
        }
        liveCard = ActionCardView(icon: .livePatches, title: "", subtitle: "") { [weak self] in
            self?.openLivePatchSheet()
        }
        diagCard = ActionCardView(icon: .diagnostics, title: "", subtitle: "") { [weak self] in
            self?.openDiagnosticsMenu()
        }

        let topRow = NSStackView(views: [installCard, bootCard])
        topRow.orientation = .horizontal
        topRow.distribution = .fillEqually
        topRow.spacing = 14
        topRow.translatesAutoresizingMaskIntoConstraints = false

        let bottomRow = NSStackView(views: [liveCard, diagCard])
        bottomRow.orientation = .horizontal
        bottomRow.distribution = .fillEqually
        bottomRow.spacing = 14
        bottomRow.translatesAutoresizingMaskIntoConstraints = false

        let gridStack = NSStackView(views: [topRow, bottomRow])
        gridStack.orientation = .vertical
        gridStack.distribution = .fillEqually
        gridStack.spacing = 14
        gridStack.translatesAutoresizingMaskIntoConstraints = false

        // Included fixes row
        fixesHeader.font = AppTheme.sectionFont(size: 11)
        fixesHeader.textColor = .secondaryLabelColor
        fixesHeader.translatesAutoresizingMaskIntoConstraints = false

        let fixesStack = NSStackView(views: fixBadges)
        fixesStack.orientation = .horizontal
        fixesStack.spacing = 8
        fixesStack.alignment = .centerY
        fixesStack.translatesAutoresizingMaskIntoConstraints = false

        // Footer
        footerView.blendingMode = .behindWindow
        footerView.material = .windowBackground
        footerView.state = .active
        footerView.translatesAutoresizingMaskIntoConstraints = false

        let footerSep = NSBox()
        footerSep.boxType = .separator
        footerSep.translatesAutoresizingMaskIntoConstraints = false

        creditLabel.font = NSFont.systemFont(ofSize: 11)
        creditLabel.textColor = .tertiaryLabelColor
        creditLabel.translatesAutoresizingMaskIntoConstraints = false

        openFolderBtn.bezelStyle = .rounded
        openFolderBtn.controlSize = .small
        openFolderBtn.image = Icons.image(.folder, size: 13, template: true)
        openFolderBtn.imagePosition = .imageLeading
        openFolderBtn.target = self
        openFolderBtn.action = #selector(openProjectFolder)
        openFolderBtn.translatesAutoresizingMaskIntoConstraints = false

        settingsBtn.bezelStyle = .rounded
        settingsBtn.controlSize = .small
        settingsBtn.image = Icons.image(.settings, size: 13, template: true)
        settingsBtn.imagePosition = .imageLeading
        settingsBtn.target = self
        settingsBtn.action = #selector(openSettings)
        settingsBtn.translatesAutoresizingMaskIntoConstraints = false

        consoleBtn.bezelStyle = .rounded
        consoleBtn.controlSize = .small
        consoleBtn.image = Icons.image(.console, size: 13, template: true)
        consoleBtn.imagePosition = .imageLeading
        consoleBtn.target = self
        consoleBtn.action = #selector(openConsole)
        consoleBtn.translatesAutoresizingMaskIntoConstraints = false

        footerView.addSubview(footerSep)
        footerView.addSubview(creditLabel)
        footerView.addSubview(openFolderBtn)
        footerView.addSubview(settingsBtn)
        footerView.addSubview(consoleBtn)

        root.addSubview(headerView)
        root.addSubview(statusCard)
        root.addSubview(gridStack)
        root.addSubview(fixesHeader)
        root.addSubview(fixesStack)
        root.addSubview(footerView)

        NSLayoutConstraint.activate([
            headerView.topAnchor.constraint(equalTo: root.topAnchor),
            headerView.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            headerView.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            headerView.heightAnchor.constraint(equalToConstant: 100),

            emblemPlate.widthAnchor.constraint(equalToConstant: 46),
            emblemPlate.heightAnchor.constraint(equalToConstant: 46),
            emblemPlate.leadingAnchor.constraint(equalTo: headerView.leadingAnchor, constant: 24),
            emblemPlate.topAnchor.constraint(equalTo: headerView.topAnchor, constant: 36),

            emblemView.centerXAnchor.constraint(equalTo: emblemPlate.centerXAnchor),
            emblemView.centerYAnchor.constraint(equalTo: emblemPlate.centerYAnchor),
            emblemView.widthAnchor.constraint(equalToConstant: 26),
            emblemView.heightAnchor.constraint(equalToConstant: 26),

            titleLabel.leadingAnchor.constraint(equalTo: emblemPlate.trailingAnchor, constant: 14),
            titleLabel.topAnchor.constraint(equalTo: headerView.topAnchor, constant: 36),

            versionBadge.leadingAnchor.constraint(equalTo: titleLabel.trailingAnchor, constant: 8),
            versionBadge.centerYAnchor.constraint(equalTo: titleLabel.centerYAnchor),

            subtitleLabel.leadingAnchor.constraint(equalTo: titleLabel.leadingAnchor),
            subtitleLabel.trailingAnchor.constraint(lessThanOrEqualTo: langPopup.leadingAnchor, constant: -12),
            subtitleLabel.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 3),

            settingsIconBtn.trailingAnchor.constraint(equalTo: headerView.trailingAnchor, constant: -22),
            settingsIconBtn.centerYAnchor.constraint(equalTo: titleLabel.centerYAnchor),
            settingsIconBtn.widthAnchor.constraint(equalToConstant: 26),
            settingsIconBtn.heightAnchor.constraint(equalToConstant: 26),

            langPopup.trailingAnchor.constraint(equalTo: settingsIconBtn.leadingAnchor, constant: -8),
            langPopup.centerYAnchor.constraint(equalTo: titleLabel.centerYAnchor),
            langPopup.widthAnchor.constraint(equalToConstant: 102),

            headerSep.leadingAnchor.constraint(equalTo: headerView.leadingAnchor),
            headerSep.trailingAnchor.constraint(equalTo: headerView.trailingAnchor),
            headerSep.bottomAnchor.constraint(equalTo: headerView.bottomAnchor),

            statusCard.topAnchor.constraint(equalTo: headerView.bottomAnchor, constant: 20),
            statusCard.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 24),
            statusCard.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -24),
            statusCard.heightAnchor.constraint(equalToConstant: 64),

            statusIcon.leadingAnchor.constraint(equalTo: statusCard.leadingAnchor, constant: 16),
            statusIcon.centerYAnchor.constraint(equalTo: statusCard.centerYAnchor),
            statusIcon.widthAnchor.constraint(equalToConstant: 20),
            statusIcon.heightAnchor.constraint(equalToConstant: 20),

            statusTitle.leadingAnchor.constraint(equalTo: statusIcon.trailingAnchor, constant: 12),
            statusTitle.topAnchor.constraint(equalTo: statusCard.topAnchor, constant: 14),

            statusDetail.leadingAnchor.constraint(equalTo: statusTitle.leadingAnchor),
            statusDetail.trailingAnchor.constraint(lessThanOrEqualTo: statusBadge.leadingAnchor, constant: -12),
            statusDetail.topAnchor.constraint(equalTo: statusTitle.bottomAnchor, constant: 2),

            refreshBtn.trailingAnchor.constraint(equalTo: statusCard.trailingAnchor, constant: -14),
            refreshBtn.centerYAnchor.constraint(equalTo: statusCard.centerYAnchor),

            statusBadge.trailingAnchor.constraint(equalTo: refreshBtn.leadingAnchor, constant: -10),
            statusBadge.centerYAnchor.constraint(equalTo: statusCard.centerYAnchor),

            gridStack.topAnchor.constraint(equalTo: statusCard.bottomAnchor, constant: 18),
            gridStack.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 24),
            gridStack.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -24),
            gridStack.heightAnchor.constraint(greaterThanOrEqualToConstant: 236),

            fixesHeader.topAnchor.constraint(equalTo: gridStack.bottomAnchor, constant: 20),
            fixesHeader.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 26),

            fixesStack.topAnchor.constraint(equalTo: fixesHeader.bottomAnchor, constant: 8),
            fixesStack.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 24),
            fixesStack.trailingAnchor.constraint(lessThanOrEqualTo: root.trailingAnchor, constant: -24),

            footerView.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            footerView.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            footerView.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            footerView.heightAnchor.constraint(equalToConstant: 50),

            footerSep.topAnchor.constraint(equalTo: footerView.topAnchor),
            footerSep.leadingAnchor.constraint(equalTo: footerView.leadingAnchor),
            footerSep.trailingAnchor.constraint(equalTo: footerView.trailingAnchor),

            creditLabel.leadingAnchor.constraint(equalTo: footerView.leadingAnchor, constant: 24),
            creditLabel.centerYAnchor.constraint(equalTo: footerView.centerYAnchor),

            consoleBtn.trailingAnchor.constraint(equalTo: footerView.trailingAnchor, constant: -24),
            consoleBtn.centerYAnchor.constraint(equalTo: footerView.centerYAnchor),

            settingsBtn.trailingAnchor.constraint(equalTo: consoleBtn.leadingAnchor, constant: -8),
            settingsBtn.centerYAnchor.constraint(equalTo: footerView.centerYAnchor),

            openFolderBtn.trailingAnchor.constraint(equalTo: settingsBtn.leadingAnchor, constant: -8),
            openFolderBtn.centerYAnchor.constraint(equalTo: footerView.centerYAnchor),
        ])
    }

    func applyLocalization() {
        let dir = L10n.shared.layoutDirection
        let align: NSTextAlignment = L10n.shared.isRTL ? .right : .left
        window?.contentView?.userInterfaceLayoutDirection = dir
        headerView.userInterfaceLayoutDirection = dir
        statusCard.userInterfaceLayoutDirection = dir
        footerView.userInterfaceLayoutDirection = dir
        window?.title = L10n.shared.s("app.title")

        if let idx = L10n.supportedLanguages.firstIndex(where: { $0.code == L10n.shared.currentCode }) {
            langPopup.selectItem(at: idx)
        }

        titleLabel.stringValue = L10n.shared.s("app.title")
        subtitleLabel.stringValue = L10n.shared.s("app.subtitle")
        subtitleLabel.alignment = align
        versionBadge.configure(text: L10n.shared.s("app.version"), color: .secondaryLabelColor, showDot: false)

        refreshBtn.title = L10n.shared.s("status.refresh")
        installCard.updateContent(title: L10n.shared.s("card.install.title"), subtitle: L10n.shared.s("card.install.sub"))
        bootCard.updateContent(title: L10n.shared.s("card.boot.title"), subtitle: L10n.shared.s("card.boot.sub"))
        liveCard.updateContent(title: L10n.shared.s("card.live.title"), subtitle: L10n.shared.s("card.live.sub"))
        diagCard.updateContent(title: L10n.shared.s("card.diag.title"), subtitle: L10n.shared.s("card.diag.sub"))

        fixesHeader.stringValue = L10n.shared.s("fixes.header")
        fixesHeader.alignment = align
        let fixKeys = ["fixes.thermal", "fixes.audio", "fixes.sms", "fixes.dfu"]
        for (idx, key) in fixKeys.enumerated() where idx < fixBadges.count {
            fixBadges[idx].configure(text: L10n.shared.s(key), color: .secondaryLabelColor, showDot: false)
        }

        creditLabel.stringValue = L10n.shared.s("footer.credit")
        openFolderBtn.title = L10n.shared.s("btn.open_folder")
        settingsBtn.title = L10n.shared.s("btn.settings")
        consoleBtn.title = L10n.shared.s("btn.console")
        settingsIconBtn.toolTip = L10n.shared.s("btn.settings")

        renderStatus(latestSnapshot)
    }

    func updateLayerColors() {
        statusCard.layer?.backgroundColor = NSColor.controlBackgroundColor.cgColor
        statusCard.layer?.borderColor = AppTheme.hairline.cgColor
        installCard.needsDisplay = true
        bootCard.needsDisplay = true
        liveCard.needsDisplay = true
        diagCard.needsDisplay = true
        applyLocalization()
    }

    func setPreviewSnapshot(_ snap: DeviceSnapshot) {
        deviceMonitor.stop()
        latestSnapshot = snap
        renderStatus(snap)
    }

    private func renderStatus(_ snap: DeviceSnapshot) {
        let align: NSTextAlignment = L10n.shared.isRTL ? .right : .left
        statusTitle.alignment = align
        statusDetail.alignment = align

        switch snap.mode {
        case .disconnected:
            statusTitle.stringValue = L10n.shared.s("status.disconnected")
            statusDetail.stringValue = L10n.shared.s("status.disconnected.sub")
            statusIcon.contentTintColor = .secondaryLabelColor
            statusBadge.configure(text: snap.hasBootFiles ? L10n.shared.s("status.boot_ready") : L10n.shared.s("status.boot_missing"),
                                  color: snap.hasBootFiles ? AppTheme.badgeOkColor : .secondaryLabelColor)
        case .normalIOS:
            statusTitle.stringValue = L10n.shared.s("status.normal")
            statusDetail.stringValue = snap.productName.isEmpty ? "iPhone" : snap.productName
            statusIcon.contentTintColor = AppTheme.badgeOkColor
            statusBadge.configure(text: snap.hasBootFiles ? L10n.shared.s("status.boot_ready") : L10n.shared.s("status.boot_missing"),
                                  color: snap.hasBootFiles ? AppTheme.badgeOkColor : AppTheme.accentColor)
        case .recovery:
            statusTitle.stringValue = L10n.shared.s("status.recovery")
            statusDetail.stringValue = formatDetail(snap)
            statusIcon.contentTintColor = AppTheme.badgeWarnColor
            statusBadge.configure(text: "Recovery", color: AppTheme.badgeWarnColor)
        case .dfu:
            statusTitle.stringValue = L10n.shared.s("status.dfu")
            statusDetail.stringValue = formatDetail(snap)
            statusIcon.contentTintColor = AppTheme.accentColor
            statusBadge.configure(text: "DFU", color: AppTheme.accentColor)
        case .pwnedDFU:
            statusTitle.stringValue = L10n.shared.s("status.pwndfu")
            statusDetail.stringValue = formatDetail(snap)
            statusIcon.contentTintColor = AppTheme.badgeOkColor
            statusBadge.configure(text: "Pwned DFU", color: AppTheme.badgeOkColor)
        }
    }

    private func formatDetail(_ snap: DeviceSnapshot) -> String {
        var parts: [String] = []
        if let ecid = snap.ecid { parts.append("\u{2066}\(L10n.shared.s("status.ecid")): \(ecid)\u{2069}") }
        if let cpid = snap.cpid { parts.append("\(L10n.shared.s("status.chip")): \u{2066}\(cpid)\u{2069}") }
        parts.append(snap.hasBootFiles ? L10n.shared.s("status.boot_ready") : L10n.shared.s("status.boot_missing"))
        return parts.joined(separator: "  |  ")
    }

    @objc private func handleLanguageChanged() {
        applyLocalization()
    }

    @objc private func handleLangPopup() {
        if let code = langPopup.selectedItem?.representedObject as? String {
            L10n.shared.currentCode = code
        }
    }

    @objc private func handleRefresh() {
        deviceMonitor.pollNow()
    }

    @objc private func openProjectFolder() {
        let root = AppSettings.shared.resolvedRepoRoot()
        NSWorkspace.shared.open(URL(fileURLWithPath: root))
    }

    @objc private func openSettings() {
        let sheet = SettingsSheetController()
        sheet.onRepoChanged = { [weak self] in self?.deviceMonitor.pollNow() }
        sheet.onMaintenanceAction = { [weak self] title, env in
            self?.runToolScript(title: title, extraEnv: env)
        }
        presentSheet(sheet)
    }

    @objc private func openConsole() {
        consoleSheet.prepareReadOnlyView()
        presentSheet(consoleSheet)
    }

    private func openLivePatchSheet() {
        let sheet = LivePatchSheetController(repoRoot: AppSettings.shared.resolvedRepoRoot())
        sheet.onSubmit = { [weak self] req in
            self?.runLivePatch(req)
        }
        presentSheet(sheet)
    }

    private func openDiagnosticsMenu() {
        let alert = NSAlert()
        alert.messageText = L10n.shared.s("diag.sheet.title")
        alert.informativeText = L10n.shared.s("diag.sheet.sub")
        alert.addButton(withTitle: L10n.shared.s("diag.btn.live"))
        alert.addButton(withTitle: L10n.shared.s("diag.btn.restart_audio"))
        alert.addButton(withTitle: L10n.shared.s("diag.btn.cell"))
        alert.addButton(withTitle: L10n.shared.s("diag.btn.kc"))
        alert.addButton(withTitle: L10n.shared.s("diag.btn.ssh"))
        alert.addButton(withTitle: L10n.shared.s("btn.cancel"))
        guard let win = window else { return }
        alert.beginSheetModal(for: win) { [weak self] resp in
            guard let self = self else { return }
            switch resp {
            case .alertFirstButtonReturn:
                self.runLivePatch(LivePatchRequest(
                    mode: "usb", host: "", port: "2222",
                    keyPath: (AppSettings.shared.resolvedRepoRoot() as NSString).appendingPathComponent("artifacts/portssh_key"),
                    flags: ["--diag"],
                    title: L10n.shared.s("task.diag")
                ))
            case .alertSecondButtonReturn:
                self.runLivePatch(LivePatchRequest(
                    mode: "usb", host: "", port: "2222",
                    keyPath: (AppSettings.shared.resolvedRepoRoot() as NSString).appendingPathComponent("artifacts/portssh_key"),
                    flags: ["--restart-audio", "--diag"],
                    title: L10n.shared.s("task.restart_audio")
                ))
            case .alertThirdButtonReturn:
                self.runToolScript(title: L10n.shared.s("task.cell"), extraEnv: ["CELL_ONLY": "1"])
            default:
                let idx = resp.rawValue - NSApplication.ModalResponse.alertFirstButtonReturn.rawValue
                if idx == 3 {
                    self.runToolScript(title: L10n.shared.s("task.kc"), extraEnv: ["KC_ONLY": "1"])
                } else if idx == 4 {
                    self.runToolScript(title: L10n.shared.s("task.ssh"), extraEnv: ["SSH_INSTALL": "1"])
                }
            }
        }
    }

    private func launchInstall() {
        runToolScript(title: L10n.shared.s("task.install"), extraEnv: AppSettings.shared.installEnv())
    }

    private func launchBoot() {
        if !latestSnapshot.hasBootFiles, let win = window {
            let alert = NSAlert()
            alert.alertStyle = .warning
            alert.messageText = L10n.shared.s("warn.no_boot.title")
            alert.informativeText = L10n.shared.s("warn.no_boot.body")
            alert.addButton(withTitle: L10n.shared.s("warn.no_boot.proceed"))
            alert.addButton(withTitle: L10n.shared.s("btn.cancel"))
            alert.beginSheetModal(for: win) { [weak self] resp in
                if resp == .alertFirstButtonReturn {
                    self?.runToolScript(title: L10n.shared.s("task.boot"), extraEnv: AppSettings.shared.installEnv())
                }
            }
            return
        }
        runToolScript(title: L10n.shared.s("task.boot"), extraEnv: AppSettings.shared.installEnv())
    }

    private func runToolScript(title: String, extraEnv: [String: String]) {
        guard !taskRunner.isRunning else {
            showAlert(message: L10n.shared.s("warn.running"))
            return
        }
        let root = AppSettings.shared.resolvedRepoRoot()
        let script = (root as NSString).appendingPathComponent("run.tool")
        guard FileManager.default.fileExists(atPath: script) else {
            showAlert(message: "\(L10n.shared.s("warn.script_missing"))\n\(script)")
            return
        }
        consoleSheet.beginTask(title: title)
        presentSheet(consoleSheet)
        _ = taskRunner.runScript(path: script, arguments: [], workingDirectory: root, extraEnv: extraEnv)
    }

    private func runLivePatch(_ req: LivePatchRequest) {
        guard !taskRunner.isRunning else {
            showAlert(message: L10n.shared.s("warn.running"))
            return
        }
        let root = AppSettings.shared.resolvedRepoRoot()
        let script = (root as NSString).appendingPathComponent("tools/live_patch/live_patch.sh")
        guard FileManager.default.fileExists(atPath: script) else {
            showAlert(message: "\(L10n.shared.s("warn.script_missing"))\n\(script)")
            return
        }
        var args = ["--mode", req.mode, "--port", req.port, "--key", req.keyPath]
        if req.mode == "wifi" && !req.host.isEmpty {
            args.append(contentsOf: ["--host", req.host])
        }
        args.append(contentsOf: req.flags)
        consoleSheet.beginTask(title: req.title)
        presentSheet(consoleSheet)
        _ = taskRunner.runScript(path: script, arguments: args, workingDirectory: root, extraEnv: [:])
    }

    private func presentSheet(_ controller: NSWindowController) {
        guard let win = window, let sheetWin = controller.window else { return }
        activeSheetController = controller
        win.beginSheet(sheetWin) { [weak self] _ in
            if self?.activeSheetController === controller {
                self?.activeSheetController = nil
            }
        }
    }

    private func showAlert(message: String) {
        guard let win = window else { return }
        let alert = NSAlert()
        alert.messageText = L10n.shared.s("app.title")
        alert.informativeText = message
        alert.addButton(withTitle: L10n.shared.s("btn.ok"))
        alert.beginSheetModal(for: win, completionHandler: nil)
    }
}
