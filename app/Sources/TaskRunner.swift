import Cocoa
import Darwin

final class TaskRunner {
    private var process: Process?
    private var masterFD: Int32 = -1
    private var readSource: DispatchSourceRead?
    private let ioQueue = DispatchQueue(label: "org.openphone.task-io", qos: .userInitiated)

    var onOutput: ((String) -> Void)?
    var onFinished: ((Int32) -> Void)?
    var isRunning: Bool { process?.isRunning ?? false }

    func runScript(
        path: String,
        arguments: [String] = [],
        workingDirectory: String,
        extraEnv: [String: String] = [:]
    ) -> Bool {
        guard !isRunning else { return false }

        var master: Int32 = -1
        var slave: Int32 = -1
        guard openpty(&master, &slave, nil, nil, nil) == 0 else {
            DispatchQueue.main.async { [weak self] in
                self?.onOutput?("ERROR: openpty() failed.\n")
                self?.onFinished?(-1)
            }
            return false
        }
        masterFD = master

        // Make master non-blocking for safe DispatchSource reads
        let flags = fcntl(master, F_GETFL, 0)
        _ = fcntl(master, F_SETFL, flags | O_NONBLOCK)

        let slaveHandle = FileHandle(fileDescriptor: slave, closeOnDealloc: true)
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/bin/zsh")
        proc.arguments = [path] + arguments
        proc.currentDirectoryURL = URL(fileURLWithPath: workingDirectory)

        var env = ProcessInfo.processInfo.environment
        let basePath = "/usr/local/bin:/opt/homebrew/bin:/usr/bin:/bin:/usr/sbin:/sbin"
        if let existing = env["PATH"], !existing.isEmpty {
            env["PATH"] = "\(basePath):\(existing)"
        } else {
            env["PATH"] = basePath
        }
        env["TERM"] = "dumb"
        for (k, v) in extraEnv {
            env[k] = v
        }
        proc.environment = env
        proc.standardInput = slaveHandle
        proc.standardOutput = slaveHandle
        proc.standardError = slaveHandle

        proc.terminationHandler = { [weak self] p in
            guard let self = self else { return }
            self.drainAndClose()
            let code = p.terminationStatus
            DispatchQueue.main.async {
                self.process = nil
                self.onFinished?(code)
            }
        }

        let source = DispatchSource.makeReadSource(fileDescriptor: master, queue: ioQueue)
        source.setEventHandler { [weak self] in
            self?.readAvailable()
        }
        readSource = source

        do {
            try proc.run()
            process = proc
            source.resume()
            return true
        } catch {
            readSource?.cancel()
            readSource = nil
            close(master)
            masterFD = -1
            DispatchQueue.main.async { [weak self] in
                self?.onOutput?("ERROR: Failed to start \(path): \(error.localizedDescription)\n")
                self?.onFinished?(-1)
            }
            return false
        }
    }

    func sendInput(_ text: String) {
        guard masterFD >= 0, let data = text.data(using: .utf8) else { return }
        data.withUnsafeBytes { raw in
            guard let ptr = raw.baseAddress else { return }
            _ = write(masterFD, ptr, raw.count)
        }
    }

    func terminate() {
        guard let proc = process, proc.isRunning else { return }
        proc.terminate()
    }

    private func readAvailable() {
        guard masterFD >= 0 else { return }
        var buffer = [UInt8](repeating: 0, count: 4096)
        while true {
            let n = read(masterFD, &buffer, buffer.count)
            if n > 0 {
                let data = Data(bytes: buffer, count: n)
                if let str = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) {
                    let clean = stripANSI(str)
                    if !clean.isEmpty {
                        DispatchQueue.main.async { [weak self] in
                            self?.onOutput?(clean)
                        }
                    }
                }
            } else {
                break
            }
        }
    }

    private func drainAndClose() {
        ioQueue.sync {
            readAvailable()
            readSource?.cancel()
            readSource = nil
            if masterFD >= 0 {
                close(masterFD)
                masterFD = -1
            }
        }
    }

    private func stripANSI(_ s: String) -> String {
        var result = s.replacingOccurrences(of: "\r\n", with: "\n")
        result = result.replacingOccurrences(of: "\r", with: "\n")
        guard let regex = try? NSRegularExpression(pattern: #"\u{001B}\[[0-9;]*[A-Za-z]"#) else {
            return result
        }
        let range = NSRange(location: 0, length: (result as NSString).length)
        return regex.stringByReplacingMatches(in: result, range: range, withTemplate: "")
    }
}
