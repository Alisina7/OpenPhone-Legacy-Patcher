import Cocoa

final class AppSettings {
    static let shared = AppSettings()

    private let d = UserDefaults.standard

    var noWatch: Bool {
        get { d.bool(forKey: "OPLPNoWatch") }
        set { d.set(newValue, forKey: "OPLPNoWatch") }
    }

    var noJournal: Bool {
        get { d.bool(forKey: "OPLPNoJournal") }
        set { d.set(newValue, forKey: "OPLPNoJournal") }
    }

    var rd17Split: Bool {
        get { d.bool(forKey: "OPLPRD17") }
        set { d.set(newValue, forKey: "OPLPRD17") }
    }

    var bootArgs: String {
        get { d.string(forKey: "OPLPBootArgs") ?? "-v wdt=-1 wlan.factory=1 thid_should_crash=0" }
        set { d.set(newValue, forKey: "OPLPBootArgs") }
    }

    var customRepoRoot: String? {
        get { d.string(forKey: "OPLPRepoRoot") }
        set { d.set(newValue, forKey: "OPLPRepoRoot") }
    }

    func resolvedRepoRoot() -> String {
        let fm = FileManager.default
        if let custom = customRepoRoot, !custom.isEmpty,
           fm.fileExists(atPath: (custom as NSString).appendingPathComponent("run.tool")) {
            return custom
        }
        let bundleParent = (Bundle.main.bundlePath as NSString).deletingLastPathComponent
        if fm.fileExists(atPath: (bundleParent as NSString).appendingPathComponent("run.tool")) {
            return bundleParent
        }
        if let resPath = Bundle.main.resourcePath {
            let payloadPath = (resPath as NSString).appendingPathComponent("Payload")
            if fm.fileExists(atPath: (payloadPath as NSString).appendingPathComponent("run.tool")) {
                return syncPayloadIfNeeded(from: payloadPath)
            }
        }
        return fm.currentDirectoryPath
    }

    private func syncPayloadIfNeeded(from payloadPath: String) -> String {
        let fm = FileManager.default
        let appSupportBase = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: (NSHomeDirectory() as NSString).appendingPathComponent("Library/Application Support"))
        let targetURL = appSupportBase.appendingPathComponent("OpenPhone Legacy Patcher", isDirectory: true)
        let targetPath = targetURL.path

        let shortVer = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.0"
        let buildVer = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "100"
        let expectedVersion = "\(shortVer)-\(buildVer)"
        let markerPath = (targetPath as NSString).appendingPathComponent(".oplp_payload_version")
        let installedVersion = (try? String(contentsOfFile: markerPath, encoding: .utf8))?.trimmingCharacters(in: .whitespacesAndNewlines)

        let targetRunTool = (targetPath as NSString).appendingPathComponent("run.tool")
        if installedVersion == expectedVersion && fm.fileExists(atPath: targetRunTool) {
            return targetPath
        }

        try? fm.createDirectory(atPath: targetPath, withIntermediateDirectories: true)

        // Preserve user-generated deps/, boot_*/, and artifacts/portssh_key* while updating bundled scripts & artifacts
        let preservedKeys = ["portssh_key", "portssh_key.pub"]
        var savedKeys: [String: Data] = [:]
        let artifactsDir = (targetPath as NSString).appendingPathComponent("artifacts")
        for keyName in preservedKeys {
            let kp = (artifactsDir as NSString).appendingPathComponent(keyName)
            if let data = try? Data(contentsOf: URL(fileURLWithPath: kp)) {
                savedKeys[keyName] = data
            }
        }

        for item in ["run.tool", "artifacts", "tools"] {
            let src = (payloadPath as NSString).appendingPathComponent(item)
            let dst = (targetPath as NSString).appendingPathComponent(item)
            guard fm.fileExists(atPath: src) else { continue }
            try? fm.removeItem(atPath: dst)
            try? fm.copyItem(atPath: src, toPath: dst)
        }

        for (keyName, data) in savedKeys {
            let kp = (artifactsDir as NSString).appendingPathComponent(keyName)
            try? data.write(to: URL(fileURLWithPath: kp))
        }

        try? expectedVersion.write(toFile: markerPath, atomically: true, encoding: .utf8)
        return targetPath
    }

    func installEnv() -> [String: String] {
        var env: [String: String] = [:]
        if noWatch { env["NO_WATCH"] = "1" }
        if noJournal { env["NO_JOURNAL"] = "1" }
        if rd17Split { env["RD17"] = "1" }
        let ba = bootArgs.trimmingCharacters(in: .whitespaces)
        if !ba.isEmpty { env["BOOT_ARGS"] = ba }
        return env
    }
}

final class SettingsSheetController: NSWindowController {
    private let langPopup = NSPopUpButton()
    private let noWatchCheck = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    private let noJournalCheck = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    private let rd17Check = NSButton(checkboxWithTitle: "", target: nil, action: nil)
    private let bootArgsField = NSTextField()
    private let repoField = NSTextField()

    var onMaintenanceAction: ((String, [String: String]) -> Void)?
    var onRepoChanged: (() -> Void)?

    init() {
        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 580, height: 440),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        win.title = L10n.shared.s("settings.title")
        super.init(window: win)
        buildUI()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not supported") }

    private func buildUI() {
        guard let win = window, let content = win.contentView else { return }
        content.userInterfaceLayoutDirection = L10n.shared.layoutDirection
        let align: NSTextAlignment = L10n.shared.isRTL ? .right : .left

        let title = NSTextField(labelWithString: L10n.shared.s("settings.title"))
        title.font = NSFont.systemFont(ofSize: 16, weight: .semibold)
        title.alignment = align
        title.translatesAutoresizingMaskIntoConstraints = false

        let sep1 = NSBox(); sep1.boxType = .separator; sep1.translatesAutoresizingMaskIntoConstraints = false

        let langLabel = NSTextField(labelWithString: L10n.shared.s("settings.language"))
        langLabel.font = AppTheme.sectionFont(size: 11.5)
        langLabel.textColor = .secondaryLabelColor
        langLabel.alignment = align
        langLabel.translatesAutoresizingMaskIntoConstraints = false

        for opt in L10n.supportedLanguages {
            langPopup.addItem(withTitle: opt.nativeName)
            langPopup.lastItem?.representedObject = opt.code
        }
        if let idx = L10n.supportedLanguages.firstIndex(where: { $0.code == L10n.shared.currentCode }) {
            langPopup.selectItem(at: idx)
        }
        langPopup.target = self
        langPopup.action = #selector(languageChanged)
        langPopup.translatesAutoresizingMaskIntoConstraints = false

        let flagsLabel = NSTextField(labelWithString: L10n.shared.s("settings.install_flags"))
        flagsLabel.font = AppTheme.sectionFont(size: 11.5)
        flagsLabel.textColor = .secondaryLabelColor
        flagsLabel.alignment = align
        flagsLabel.translatesAutoresizingMaskIntoConstraints = false

        noWatchCheck.title = L10n.shared.s("settings.flag.no_watch")
        noWatchCheck.state = AppSettings.shared.noWatch ? .on : .off
        noJournalCheck.title = L10n.shared.s("settings.flag.no_journal")
        noJournalCheck.state = AppSettings.shared.noJournal ? .on : .off
        rd17Check.title = L10n.shared.s("settings.flag.rd17")
        rd17Check.state = AppSettings.shared.rd17Split ? .on : .off

        let flagsStack = NSStackView(views: [noWatchCheck, noJournalCheck, rd17Check])
        flagsStack.orientation = .vertical
        flagsStack.alignment = .leading
        flagsStack.spacing = 7
        flagsStack.translatesAutoresizingMaskIntoConstraints = false

        let bootLabel = NSTextField(labelWithString: L10n.shared.s("settings.boot_args"))
        bootLabel.font = AppTheme.sectionFont(size: 11.5)
        bootLabel.textColor = .secondaryLabelColor
        bootLabel.alignment = align
        bootLabel.translatesAutoresizingMaskIntoConstraints = false

        bootArgsField.stringValue = AppSettings.shared.bootArgs
        bootArgsField.font = AppTheme.monoFont(size: 11.5)
        bootArgsField.translatesAutoresizingMaskIntoConstraints = false

        let repoLabel = NSTextField(labelWithString: L10n.shared.s("settings.repo_path"))
        repoLabel.font = AppTheme.sectionFont(size: 11.5)
        repoLabel.textColor = .secondaryLabelColor
        repoLabel.alignment = align
        repoLabel.translatesAutoresizingMaskIntoConstraints = false

        repoField.stringValue = AppSettings.shared.resolvedRepoRoot()
        repoField.font = AppTheme.monoFont(size: 11)
        repoField.isEditable = false
        repoField.translatesAutoresizingMaskIntoConstraints = false

        let chooseBtn = NSButton(title: L10n.shared.s("btn.choose"), target: self, action: #selector(chooseRepo))
        chooseBtn.bezelStyle = .rounded
        chooseBtn.translatesAutoresizingMaskIntoConstraints = false

        let maintLabel = NSTextField(labelWithString: L10n.shared.s("settings.maintenance"))
        maintLabel.font = AppTheme.sectionFont(size: 11.5)
        maintLabel.textColor = .secondaryLabelColor
        maintLabel.alignment = align
        maintLabel.translatesAutoresizingMaskIntoConstraints = false

        let cellBtn = NSButton(title: L10n.shared.s("settings.maint.cell"), target: self, action: #selector(runCellOnly))
        cellBtn.bezelStyle = .rounded
        cellBtn.controlSize = .small
        let kcBtn = NSButton(title: L10n.shared.s("settings.maint.kc"), target: self, action: #selector(runKcOnly))
        kcBtn.bezelStyle = .rounded
        kcBtn.controlSize = .small
        let sshBtn = NSButton(title: L10n.shared.s("settings.maint.ssh"), target: self, action: #selector(runSshInstall))
        sshBtn.bezelStyle = .rounded
        sshBtn.controlSize = .small

        let maintRow = NSStackView(views: [cellBtn, kcBtn, sshBtn])
        maintRow.orientation = .horizontal
        maintRow.distribution = .fillEqually
        maintRow.spacing = 8
        maintRow.translatesAutoresizingMaskIntoConstraints = false

        let sep2 = NSBox(); sep2.boxType = .separator; sep2.translatesAutoresizingMaskIntoConstraints = false

        let okBtn = NSButton(title: L10n.shared.s("btn.ok"), target: self, action: #selector(handleOK))
        okBtn.bezelStyle = .rounded
        okBtn.keyEquivalent = "\r"
        okBtn.translatesAutoresizingMaskIntoConstraints = false

        for v in [title, sep1, langLabel, langPopup, flagsLabel, flagsStack, bootLabel, bootArgsField,
                  repoLabel, repoField, chooseBtn, maintLabel, maintRow, sep2, okBtn] {
            content.addSubview(v)
        }

        NSLayoutConstraint.activate([
            title.topAnchor.constraint(equalTo: content.topAnchor, constant: 18),
            title.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),
            title.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),

            sep1.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 12),
            sep1.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            sep1.trailingAnchor.constraint(equalTo: content.trailingAnchor),

            langLabel.topAnchor.constraint(equalTo: sep1.bottomAnchor, constant: 14),
            langLabel.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),
            langPopup.centerYAnchor.constraint(equalTo: langLabel.centerYAnchor),
            langPopup.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),
            langPopup.widthAnchor.constraint(equalToConstant: 180),

            flagsLabel.topAnchor.constraint(equalTo: langLabel.bottomAnchor, constant: 18),
            flagsLabel.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),

            flagsStack.topAnchor.constraint(equalTo: flagsLabel.bottomAnchor, constant: 8),
            flagsStack.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),

            bootLabel.topAnchor.constraint(equalTo: flagsStack.bottomAnchor, constant: 16),
            bootLabel.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),

            bootArgsField.topAnchor.constraint(equalTo: bootLabel.bottomAnchor, constant: 5),
            bootArgsField.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),
            bootArgsField.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),

            repoLabel.topAnchor.constraint(equalTo: bootArgsField.bottomAnchor, constant: 14),
            repoLabel.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),

            repoField.topAnchor.constraint(equalTo: repoLabel.bottomAnchor, constant: 5),
            repoField.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),
            repoField.trailingAnchor.constraint(equalTo: chooseBtn.leadingAnchor, constant: -8),

            chooseBtn.centerYAnchor.constraint(equalTo: repoField.centerYAnchor),
            chooseBtn.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),

            maintLabel.topAnchor.constraint(equalTo: repoField.bottomAnchor, constant: 16),
            maintLabel.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),

            maintRow.topAnchor.constraint(equalTo: maintLabel.bottomAnchor, constant: 8),
            maintRow.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),
            maintRow.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),

            sep2.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            sep2.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            sep2.bottomAnchor.constraint(equalTo: okBtn.topAnchor, constant: -12),

            okBtn.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),
            okBtn.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -16),
            okBtn.widthAnchor.constraint(greaterThanOrEqualToConstant: 86),
        ])
    }

    @objc private func languageChanged() {
        if let code = langPopup.selectedItem?.representedObject as? String {
            L10n.shared.currentCode = code
            window?.title = L10n.shared.s("settings.title")
            window?.contentView?.subviews.forEach { $0.removeFromSuperview() }
            buildUI()
        }
    }

    @objc private func chooseRepo() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        guard let win = window else { return }
        panel.beginSheetModal(for: win) { [weak self] resp in
            guard resp == .OK, let url = panel.url else { return }
            AppSettings.shared.customRepoRoot = url.path
            self?.repoField.stringValue = url.path
            self?.onRepoChanged?()
        }
    }

    private func persist() {
        AppSettings.shared.noWatch = (noWatchCheck.state == .on)
        AppSettings.shared.noJournal = (noJournalCheck.state == .on)
        AppSettings.shared.rd17Split = (rd17Check.state == .on)
        AppSettings.shared.bootArgs = bootArgsField.stringValue
    }

    @objc private func runCellOnly() {
        persist()
        closeSheet()
        onMaintenanceAction?(L10n.shared.s("task.cell"), ["CELL_ONLY": "1"])
    }

    @objc private func runKcOnly() {
        persist()
        closeSheet()
        onMaintenanceAction?(L10n.shared.s("task.kc"), ["KC_ONLY": "1"])
    }

    @objc private func runSshInstall() {
        persist()
        closeSheet()
        onMaintenanceAction?(L10n.shared.s("task.ssh"), ["SSH_INSTALL": "1"])
    }

    @objc private func handleOK() {
        persist()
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
