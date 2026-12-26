import Cocoa

enum DeviceConnectionMode {
    case disconnected
    case normalIOS
    case recovery
    case dfu
    case pwnedDFU
}

struct DeviceSnapshot {
    let mode: DeviceConnectionMode
    let productName: String
    let ecid: String?
    let cpid: String?
    let hasBootFiles: Bool
}

final class DeviceMonitor {
    private let queue = DispatchQueue(label: "org.openphone.device-monitor", qos: .utility)
    private var timer: DispatchSourceTimer?
    var repoRootProvider: () -> String = { "" }
    var onUpdate: ((DeviceSnapshot) -> Void)?

    func start() {
        stop()
        pollNow()
        let t = DispatchSource.makeTimerSource(queue: queue)
        t.schedule(deadline: .now() + 2.5, repeating: 2.5)
        t.setEventHandler { [weak self] in
            self?.performPoll()
        }
        timer = t
        t.resume()
    }

    func stop() {
        timer?.cancel()
        timer = nil
    }

    func pollNow() {
        queue.async { [weak self] in
            self?.performPoll()
        }
    }

    private func performPoll() {
        let root = repoRootProvider()
        let out = runCapture("/usr/sbin/ioreg", args: ["-p", "IOUSB", "-l", "-w0"])
        let snapshot = parseIOReg(out, repoRoot: root)
        DispatchQueue.main.async { [weak self] in
            self?.onUpdate?(snapshot)
        }
    }

    private func parseIOReg(_ raw: String, repoRoot: String) -> DeviceSnapshot {
        // Split entries at "+-o "
        let blocks = raw.components(separatedBy: "+-o ")
        var bestMode: DeviceConnectionMode = .disconnected
        var productName = ""
        var isPwned = false
        var detectedECID: String?
        var detectedCPID: String?

        for block in blocks {
            guard block.contains("\"idVendor\" = 1452") || block.contains("0x5ac") else { continue }
            var pid: Int?
            if let r = block.range(of: #""idProduct" = ([0-9]+)"#, options: .regularExpression) {
                let s = String(block[r]).components(separatedBy: "=").last?.trimmingCharacters(in: .whitespaces) ?? ""
                pid = Int(s)
            }
            guard let productID = pid else { continue }

            // 0x1227 = DFU, 0x1281 = Recovery, 0x12a8 / 0x12ab = Normal iOS
            if productID == 0x1227 {
                isPwned = block.contains("YOLO:checkra1n")
                bestMode = isPwned ? .pwnedDFU : .dfu
                productName = "iPhone (DFU)"
                detectedECID = extractHex(from: block, pattern: #"ECID:([0-9A-Fa-f]+)"#)
                detectedCPID = extractHex(from: block, pattern: #"CPID:([0-9A-Fa-f]+)"#)
                break
            } else if productID == 0x1281 {
                bestMode = .recovery
                productName = "iPhone (Recovery)"
                detectedECID = extractHex(from: block, pattern: #"ECID:([0-9A-Fa-f]+)"#)
                detectedCPID = extractHex(from: block, pattern: #"CPID:([0-9A-Fa-f]+)"#)
                break
            } else if productID == 0x12a8 {
                bestMode = .normalIOS
                productName = "iPhone"
                if let r = block.range(of: #""USB Product Name" = "([^"]+)""#, options: .regularExpression) {
                    let s = String(block[r])
                    if let q1 = s.range(of: "= \""), let q2 = s.lastIndex(of: "\"") {
                        productName = String(s[q1.upperBound..<q2])
                    }
                }
            }
        }

        // Optional irecovery lookup when in DFU/Recovery and ECID was not in USB serial
        if (bestMode == .dfu || bestMode == .pwnedDFU || bestMode == .recovery) && detectedECID == nil {
            if let irecPath = findBinary("irecovery", repoRoot: repoRoot) {
                let info = runCapture(irecPath, args: ["-q"])
                if let e = extractValue(from: info, key: "ECID:") { detectedECID = e.uppercased().replacingOccurrences(of: "0X", with: "") }
                if let c = extractValue(from: info, key: "CPID:") { detectedCPID = c.uppercased() }
            }
        }

        var hasBoot = false
        if !repoRoot.isEmpty {
            let fm = FileManager.default
            if let ecid = detectedECID {
                let candidate = (repoRoot as NSString).appendingPathComponent("boot_\(ecid.uppercased())/llb.img4")
                let candidateLow = (repoRoot as NSString).appendingPathComponent("boot_\(ecid.lowercased())/llb.img4")
                hasBoot = fm.fileExists(atPath: candidate) || fm.fileExists(atPath: candidateLow)
            } else if let items = try? fm.contentsOfDirectory(atPath: repoRoot) {
                hasBoot = items.contains(where: { item in
                    item.hasPrefix("boot_") && fm.fileExists(atPath: (repoRoot as NSString).appendingPathComponent("\(item)/llb.img4"))
                })
            }
        }

        return DeviceSnapshot(mode: bestMode, productName: productName, ecid: detectedECID, cpid: detectedCPID, hasBootFiles: hasBoot)
    }

    private func extractHex(from text: String, pattern: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let ns = text as NSString
        guard let match = regex.firstMatch(in: text, range: NSRange(location: 0, length: ns.length)), match.numberOfRanges > 1 else {
            return nil
        }
        return ns.substring(with: match.range(at: 1)).uppercased()
    }

    private func extractValue(from text: String, key: String) -> String? {
        for line in text.components(separatedBy: .newlines) {
            let t = line.trimmingCharacters(in: .whitespaces)
            if t.hasPrefix(key) {
                return t.dropFirst(key.count).trimmingCharacters(in: .whitespaces)
            }
        }
        return nil
    }

    private func findBinary(_ name: String, repoRoot: String) -> String? {
        let candidates = [
            (repoRoot as NSString).appendingPathComponent("deps/bin/\(name)"),
            "/usr/local/bin/\(name)",
            "/opt/homebrew/bin/\(name)",
        ]
        for c in candidates where FileManager.default.isExecutableFile(atPath: c) {
            return c
        }
        return nil
    }

    private func runCapture(_ launchPath: String, args: [String]) -> String {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: launchPath)
        proc.arguments = args
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = FileHandle.nullDevice
        do {
            try proc.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            proc.waitUntilExit()
            return String(data: data, encoding: .utf8) ?? ""
        } catch {
            return ""
        }
    }
}
