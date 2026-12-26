import Cocoa

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var mainWindowController: MainWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupMenus()
        let wc = MainWindowController()
        mainWindowController = wc
        wc.showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    private func setupMenus() {
        let mainMenu = NSMenu()
        let appItem = NSMenuItem()
        let appMenu = NSMenu()

        let aboutItem = NSMenuItem(title: L10n.shared.s("menu.about"), action: #selector(showAbout), keyEquivalent: "")
        aboutItem.target = self
        appMenu.addItem(aboutItem)
        appMenu.addItem(NSMenuItem.separator())

        let quitItem = NSMenuItem(title: L10n.shared.s("menu.quit"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appMenu.addItem(quitItem)

        appItem.submenu = appMenu
        mainMenu.addItem(appItem)

        // Minimal Edit menu for copy/paste in text fields and console
        let editItem = NSMenuItem()
        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = editMenu
        mainMenu.addItem(editItem)

        NSApp.mainMenu = mainMenu
    }

    @objc private func showAbout() {
        let alert = NSAlert()
        alert.messageText = "\(L10n.shared.s("app.title")) \(L10n.shared.s("app.version"))"
        alert.informativeText = L10n.shared.s("about.body")
        alert.icon = Icons.image(.appEmblem, size: 64, template: false)
        alert.addButton(withTitle: L10n.shared.s("btn.ok"))
        alert.runModal()
    }
}

func runSelfTest() -> Int32 {
    print("[self-test] Checking localizations...")
    let l10nResult = L10n.selfTestCompleteness()
    print("[self-test] \(l10nResult.report)")
    guard l10nResult.ok else { return 1 }

    print("[self-test] Checking vector icons...")
    for kind in Icons.Kind.allCases {
        let img = Icons.image(kind, size: 24, template: true)
        guard let tiff = img.tiffRepresentation, tiff.count > 100 else {
            print("[self-test] FAILED icon render: \(kind)")
            return 2
        }
    }
    print("[self-test] Verified \(Icons.Kind.allCases.count) vector icons")

    print("[self-test] Constructing MainWindowController in EN (LTR) and FA (RTL)...")
    _ = NSApplication.shared
    let origLang = L10n.shared.currentCode
    L10n.shared.currentCode = "en"
    let wc = MainWindowController()
    guard wc.window?.contentView?.userInterfaceLayoutDirection == .leftToRight else {
        print("[self-test] FAILED: expected LTR for en")
        return 3
    }
    L10n.shared.currentCode = "fa"
    guard wc.window?.contentView?.userInterfaceLayoutDirection == .rightToLeft else {
        print("[self-test] FAILED: expected RTL for fa")
        return 4
    }
    L10n.shared.currentCode = origLang
    print("[self-test] PASS: EN (LTR), FA (RTL), \(L10n.supportedLanguages.count) languages, \(Icons.Kind.allCases.count) icons")
    return 0
}

func saveViewPNG(_ view: NSView, appearance: NSAppearance.Name, to path: String) -> Bool {
    guard let app = NSAppearance(named: appearance) else { return false }
    view.appearance = app
    view.needsLayout = true
    view.layoutSubtreeIfNeeded()
    let bounds = view.bounds
    guard bounds.width > 0, bounds.height > 0 else { return false }

    let scale: CGFloat = 2.0
    let pxW = Int(bounds.width * scale)
    let pxH = Int(bounds.height * scale)
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pxW,
        pixelsHigh: pxH,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else { return false }
    rep.size = bounds.size

    view.cacheDisplay(in: bounds, to: rep)
    guard let png = rep.representation(using: .png, properties: [:]) else { return false }
    do {
        try png.write(to: URL(fileURLWithPath: path))
        return true
    } catch {
        print("[screenshots] Failed to write \(path): \(error)")
        return false
    }
}

func withAppearance(_ name: NSAppearance.Name, _ body: () -> Void) {
    guard let app = NSAppearance(named: name) else { body(); return }
    if #available(macOS 11.0, *) {
        app.performAsCurrentDrawingAppearance(body)
    } else {
        let prev = NSAppearance.current
        NSAppearance.current = app
        body()
        NSAppearance.current = prev
    }
}

func renderScreenshots(to outDir: String) -> Int32 {
    let fm = FileManager.default
    try? fm.createDirectory(atPath: outDir, withIntermediateDirectories: true)
    _ = NSApplication.shared
    let origLang = L10n.shared.currentCode

    let sampleSnap = DeviceSnapshot(
        mode: .pwnedDFU,
        productName: "iPhone 7 (D10AP)",
        ecid: "1469E904326526",
        cpid: "0x8010",
        hasBootFiles: true
    )

    func renderMain(lang: String, appearance: NSAppearance.Name, file: String) -> Bool {
        L10n.shared.currentCode = lang
        let wc = MainWindowController()
        wc.setPreviewSnapshot(sampleSnap)
        guard let win = wc.window, let view = win.contentView else { return false }
        win.appearance = NSAppearance(named: appearance)
        view.appearance = NSAppearance(named: appearance)
        view.wantsLayer = true
        win.setContentSize(NSSize(width: AppTheme.windowWidth, height: AppTheme.windowHeight))
        view.frame = NSRect(x: 0, y: 0, width: AppTheme.windowWidth, height: AppTheme.windowHeight)
        view.layoutSubtreeIfNeeded()
        var ok = false
        withAppearance(appearance) {
            view.layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
            wc.updateLayerColors()
            ok = saveViewPNG(view, appearance: appearance, to: (outDir as NSString).appendingPathComponent(file))
        }
        return ok
    }

    var allOk = true
    allOk = renderMain(lang: "en", appearance: .darkAqua, file: "main-en-dark.png") && allOk
    allOk = renderMain(lang: "fa", appearance: .darkAqua, file: "main-fa-dark.png") && allOk
    allOk = renderMain(lang: "en", appearance: .aqua, file: "main-en-light.png") && allOk

    L10n.shared.currentCode = "en"
    let liveSheet = LivePatchSheetController(repoRoot: AppSettings.shared.resolvedRepoRoot())
    if let win = liveSheet.window, let view = win.contentView {
        win.appearance = NSAppearance(named: .darkAqua)
        view.wantsLayer = true
        withAppearance(.darkAqua) {
            view.layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
            allOk = saveViewPNG(view, appearance: .darkAqua, to: (outDir as NSString).appendingPathComponent("live-patch-en.png")) && allOk
        }
    }

    L10n.shared.currentCode = "fa"
    let settingsSheet = SettingsSheetController()
    if let win = settingsSheet.window, let view = win.contentView {
        win.appearance = NSAppearance(named: .darkAqua)
        view.wantsLayer = true
        withAppearance(.darkAqua) {
            view.layer?.backgroundColor = NSColor.windowBackgroundColor.cgColor
            allOk = saveViewPNG(view, appearance: .darkAqua, to: (outDir as NSString).appendingPathComponent("settings-fa.png")) && allOk
        }
    }

    L10n.shared.currentCode = origLang
    print(allOk ? "[screenshots] PASS: rendered 5 PNGs to \(outDir)" : "[screenshots] FAILED")
    return allOk ? 0 : 1
}

if CommandLine.arguments.contains("--self-test") {
    exit(runSelfTest())
}

if let idx = CommandLine.arguments.firstIndex(of: "--render-screenshots"), idx + 1 < CommandLine.arguments.count {
    exit(renderScreenshots(to: CommandLine.arguments[idx + 1]))
}

let app = NSApplication.shared
app.setActivationPolicy(.regular)
let delegate = AppDelegate()
app.delegate = delegate
app.run()
