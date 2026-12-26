import Cocoa

final class ConsoleSheetController: NSWindowController, NSTextFieldDelegate {
    private let titleLabel = NSTextField(labelWithString: "")
    private let statusBadge = PillBadgeView(frame: .zero)
    private let spinner = NSProgressIndicator()
    private let scrollView = NSScrollView()
    private let textView = NSTextView()
    private let inputField = NSTextField()
    private let sendButton = NSButton()
    private let enterButton = NSButton()
    private let yesButton = NSButton()
    private let noButton = NSButton()
    private let copyButton = NSButton()
    private let saveButton = NSButton()
    private let actionButton = NSButton()

    private let runner: TaskRunner
    private var logBuffer = ""
    private var isTaskActive = false

    var onDismiss: (() -> Void)?

    init(runner: TaskRunner) {
        self.runner = runner
        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 660, height: 470),
            styleMask: [.titled, .resizable, .closable],
            backing: .buffered,
            defer: false
        )
        win.minSize = NSSize(width: 520, height: 360)
        win.title = L10n.shared.s("btn.console")
        super.init(window: win)
        buildUI()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not supported") }

    private func buildUI() {
        guard let win = window, let content = win.contentView else { return }
        content.userInterfaceLayoutDirection = L10n.shared.layoutDirection

        titleLabel.font = NSFont.systemFont(ofSize: 15, weight: .semibold)
        titleLabel.textColor = .labelColor
        titleLabel.translatesAutoresizingMaskIntoConstraints = false

        spinner.style = .spinning
        spinner.controlSize = .small
        spinner.isDisplayedWhenStopped = false
        spinner.translatesAutoresizingMaskIntoConstraints = false

        let headerSep = NSBox()
        headerSep.boxType = .separator
        headerSep.translatesAutoresizingMaskIntoConstraints = false

        // Strictly LTR monospaced console output
        scrollView.borderType = .bezelBorder
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.autohidesScrollers = true
        scrollView.userInterfaceLayoutDirection = .leftToRight
        scrollView.translatesAutoresizingMaskIntoConstraints = false

        textView.isEditable = false
        textView.isSelectable = true
        textView.isRichText = false
        textView.font = AppTheme.monoFont(size: 11.5)
        textView.textColor = .textColor
        textView.backgroundColor = .textBackgroundColor
        textView.textContainerInset = NSSize(width: 10, height: 10)
        textView.autoresizingMask = [.width]
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.textContainer?.widthTracksTextView = true
        textView.baseWritingDirection = .leftToRight
        scrollView.documentView = textView

        inputField.placeholderString = L10n.shared.s("console.input_placeholder")
        inputField.font = AppTheme.bodyFont(size: 12)
        inputField.delegate = self
        inputField.translatesAutoresizingMaskIntoConstraints = false

        sendButton.title = L10n.shared.s("btn.send")
        sendButton.bezelStyle = .rounded
        sendButton.target = self
        sendButton.action = #selector(handleSend)
        sendButton.translatesAutoresizingMaskIntoConstraints = false

        enterButton.title = L10n.shared.s("btn.send_enter")
        enterButton.bezelStyle = .rounded
        enterButton.controlSize = .small
        enterButton.target = self
        enterButton.action = #selector(handleSendEnter)
        enterButton.translatesAutoresizingMaskIntoConstraints = false

        yesButton.title = L10n.shared.s("btn.yes")
        yesButton.bezelStyle = .rounded
        yesButton.controlSize = .small
        yesButton.target = self
        yesButton.action = #selector(handleSendYes)
        yesButton.translatesAutoresizingMaskIntoConstraints = false

        noButton.title = L10n.shared.s("btn.no")
        noButton.bezelStyle = .rounded
        noButton.controlSize = .small
        noButton.target = self
        noButton.action = #selector(handleSendNo)
        noButton.translatesAutoresizingMaskIntoConstraints = false

        let quickRow = NSStackView(views: [enterButton, yesButton, noButton])
        quickRow.orientation = .horizontal
        quickRow.spacing = 6
        quickRow.translatesAutoresizingMaskIntoConstraints = false

        let footerSep = NSBox()
        footerSep.boxType = .separator
        footerSep.translatesAutoresizingMaskIntoConstraints = false

        copyButton.title = L10n.shared.s("btn.copy_log")
        copyButton.bezelStyle = .rounded
        copyButton.target = self
        copyButton.action = #selector(handleCopy)
        copyButton.translatesAutoresizingMaskIntoConstraints = false

        saveButton.title = L10n.shared.s("btn.save_log")
        saveButton.bezelStyle = .rounded
        saveButton.target = self
        saveButton.action = #selector(handleSave)
        saveButton.translatesAutoresizingMaskIntoConstraints = false

        actionButton.title = L10n.shared.s("btn.close")
        actionButton.bezelStyle = .rounded
        actionButton.keyEquivalent = "\r"
        actionButton.target = self
        actionButton.action = #selector(handleAction)
        actionButton.translatesAutoresizingMaskIntoConstraints = false

        for v in [titleLabel, spinner, statusBadge, headerSep, scrollView, inputField, sendButton, quickRow, footerSep, copyButton, saveButton, actionButton] {
            content.addSubview(v)
        }

        NSLayoutConstraint.activate([
            titleLabel.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 18),
            titleLabel.topAnchor.constraint(equalTo: content.topAnchor, constant: 14),

            statusBadge.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -18),
            statusBadge.centerYAnchor.constraint(equalTo: titleLabel.centerYAnchor),

            spinner.trailingAnchor.constraint(equalTo: statusBadge.leadingAnchor, constant: -8),
            spinner.centerYAnchor.constraint(equalTo: titleLabel.centerYAnchor),

            headerSep.topAnchor.constraint(equalTo: titleLabel.bottomAnchor, constant: 12),
            headerSep.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            headerSep.trailingAnchor.constraint(equalTo: content.trailingAnchor),

            scrollView.topAnchor.constraint(equalTo: headerSep.bottomAnchor, constant: 12),
            scrollView.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 18),
            scrollView.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -18),
            scrollView.bottomAnchor.constraint(equalTo: inputField.topAnchor, constant: -10),

            inputField.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 18),
            inputField.trailingAnchor.constraint(equalTo: sendButton.leadingAnchor, constant: -8),
            inputField.bottomAnchor.constraint(equalTo: quickRow.topAnchor, constant: -8),

            sendButton.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -18),
            sendButton.centerYAnchor.constraint(equalTo: inputField.centerYAnchor),
            sendButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 72),

            quickRow.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 18),
            quickRow.bottomAnchor.constraint(equalTo: footerSep.topAnchor, constant: -12),

            footerSep.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            footerSep.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            footerSep.bottomAnchor.constraint(equalTo: actionButton.topAnchor, constant: -12),

            copyButton.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 18),
            copyButton.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -14),

            saveButton.leadingAnchor.constraint(equalTo: copyButton.trailingAnchor, constant: 8),
            saveButton.centerYAnchor.constraint(equalTo: copyButton.centerYAnchor),

            actionButton.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -18),
            actionButton.centerYAnchor.constraint(equalTo: copyButton.centerYAnchor),
            actionButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 90),
        ])

        setIdleDisplay()
    }

    func beginTask(title: String) {
        window?.contentView?.userInterfaceLayoutDirection = L10n.shared.layoutDirection
        titleLabel.stringValue = title
        titleLabel.alignment = L10n.shared.isRTL ? .right : .left
        inputField.placeholderString = L10n.shared.s("console.input_placeholder")
        sendButton.title = L10n.shared.s("btn.send")
        enterButton.title = L10n.shared.s("btn.send_enter")
        yesButton.title = L10n.shared.s("btn.yes")
        noButton.title = L10n.shared.s("btn.no")
        copyButton.title = L10n.shared.s("btn.copy_log")
        saveButton.title = L10n.shared.s("btn.save_log")

        logBuffer = ""
        textView.string = ""
        isTaskActive = true
        spinner.startAnimation(nil)
        statusBadge.configure(text: L10n.shared.s("console.running"), color: AppTheme.accentColor)
        actionButton.title = L10n.shared.s("btn.stop")
        actionButton.keyEquivalent = ""
        setInteractiveControlsEnabled(true)
    }

    func prepareReadOnlyView() {
        window?.contentView?.userInterfaceLayoutDirection = L10n.shared.layoutDirection
        titleLabel.stringValue = L10n.shared.s("btn.console")
        if logBuffer.isEmpty {
            textView.string = L10n.shared.s("console.empty")
            statusBadge.configure(text: L10n.shared.s("console.ready"), color: .secondaryLabelColor)
        }
        setInteractiveControlsEnabled(isTaskActive)
        actionButton.title = isTaskActive ? L10n.shared.s("btn.stop") : L10n.shared.s("btn.close")
    }

    func appendOutput(_ chunk: String) {
        logBuffer.append(chunk)
        let attrs: [NSAttributedString.Key: Any] = [
            .font: AppTheme.monoFont(size: 11.5),
            .foregroundColor: NSColor.textColor,
        ]
        textView.textStorage?.append(NSAttributedString(string: chunk, attributes: attrs))
        textView.scrollToEndOfDocument(nil)
    }

    func finishTask(exitCode: Int32) {
        isTaskActive = false
        spinner.stopAnimation(nil)
        setInteractiveControlsEnabled(false)
        actionButton.title = L10n.shared.s("btn.close")
        actionButton.keyEquivalent = "\r"
        if exitCode == 0 {
            statusBadge.configure(text: L10n.shared.s("console.completed"), color: AppTheme.badgeOkColor)
        } else if exitCode == 15 || exitCode == -15 {
            statusBadge.configure(text: L10n.shared.s("console.stopped"), color: AppTheme.badgeWarnColor)
        } else {
            statusBadge.configure(text: "\(L10n.shared.s("console.failed")) (\(exitCode))", color: AppTheme.badgeErrorColor)
        }
    }

    private func setIdleDisplay() {
        isTaskActive = false
        spinner.stopAnimation(nil)
        statusBadge.configure(text: L10n.shared.s("console.ready"), color: .secondaryLabelColor)
        textView.string = L10n.shared.s("console.empty")
        setInteractiveControlsEnabled(false)
    }

    private func setInteractiveControlsEnabled(_ enabled: Bool) {
        inputField.isEnabled = enabled
        sendButton.isEnabled = enabled
        enterButton.isEnabled = enabled
        yesButton.isEnabled = enabled
        noButton.isEnabled = enabled
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        if commandSelector == #selector(NSResponder.insertNewline(_:)) && isTaskActive {
            handleSend()
            return true
        }
        return false
    }

    @objc private func handleSend() {
        guard isTaskActive else { return }
        let txt = inputField.stringValue
        runner.sendInput(txt + "\n")
        inputField.stringValue = ""
    }

    @objc private func handleSendEnter() {
        guard isTaskActive else { return }
        runner.sendInput("\n")
    }

    @objc private func handleSendYes() {
        guard isTaskActive else { return }
        runner.sendInput("y\n")
    }

    @objc private func handleSendNo() {
        guard isTaskActive else { return }
        runner.sendInput("n\n")
    }

    @objc private func handleCopy() {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(logBuffer, forType: .string)
    }

    @objc private func handleSave() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "openphone-log.txt"
        panel.allowedFileTypes = ["txt", "log"]
        guard let win = window else { return }
        panel.beginSheetModal(for: win) { [weak self] resp in
            guard resp == .OK, let url = panel.url, let self = self else { return }
            try? self.logBuffer.write(to: url, atomically: true, encoding: .utf8)
        }
    }

    @objc private func handleAction() {
        if isTaskActive {
            runner.terminate()
        } else {
            if let win = window, let parent = win.sheetParent {
                parent.endSheet(win)
            } else {
                window?.close()
            }
            onDismiss?()
        }
    }
}
