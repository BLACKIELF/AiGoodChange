import AppKit
import CryptoKit
import Darwin
import Foundation
import IOKit

// MARK: - Native AppleSMC Fan Control (No external app required)

enum FanControlMode: String, Equatable, Sendable {
    case automatic
    case manual
    case unknown

    var title: String {
        switch self {
        case .automatic: return "系统自动"
        case .manual: return "手动控速"
        case .unknown: return "状态未知"
        }
    }
}

enum FanSpeedPreset: String, CaseIterable, Sendable {
    case automatic
    case quiet
    case balanced
    case turbo

    var title: String {
        switch self {
        case .automatic: return "系统自动"
        case .quiet: return "静音低噪"
        case .balanced: return "均衡散热"
        case .turbo: return "全速降温"
        }
    }

    var fractionOfRange: Double? {
        switch self {
        case .automatic: return nil
        case .quiet: return 0.18
        case .balanced: return 0.48
        case .turbo: return 0.88
        }
    }
}

struct FanHardwareInfo: Equatable, Sendable {
    let index: Int
    let name: String
    let actualRPM: Int
    let minRPM: Int?
    let maxRPM: Int?
    let targetRPM: Int?
    let mode: FanControlMode
    let supportsManualControl: Bool

    /// Returns the actual hardware safe RPM interval only when both limits are live, finite, and properly ordered.
    var safeRange: ClosedRange<Int>? {
        guard let low = minRPM, let high = maxRPM, low > 0, high >= low, high <= 20_000 else {
            return nil
        }
        return low...high
    }

    func rpm(for preset: FanSpeedPreset) -> Int? {
        guard supportsManualControl, let frac = preset.fractionOfRange, let range = safeRange else {
            return nil
        }
        let span = range.upperBound - range.lowerBound
        if span == 0 {
            return range.lowerBound
        }
        let raw = Double(range.lowerBound) + Double(span) * frac
        let snapped: Int
        if span >= 100 {
            snapped = Int((raw / 50.0).rounded() * 50.0)
        } else {
            snapped = Int(raw.rounded())
        }
        return min(range.upperBound, max(range.lowerBound, snapped))
    }
}

struct FanHardwareSnapshot: Equatable, Sendable {
    enum State: Equatable, Sendable {
        case fans([FanHardwareInfo])
        case fanless
        case unavailable
    }

    let state: State
    let cpuTemperatureCelsius: Double?

    var anyManualMode: Bool {
        if case let .fans(list) = state {
            return list.contains { $0.mode == .manual }
        }
        return false
    }

    var allModeUnknown: Bool {
        if case let .fans(list) = state, !list.isEmpty {
            return list.allSatisfy { $0.mode == .unknown }
        }
        return false
    }

    var canManualControlAll: Bool {
        if case let .fans(list) = state, !list.isEmpty {
            return list.allSatisfy { $0.supportsManualControl && $0.safeRange != nil }
        }
        return false
    }

    /// Strict intersection of every fan's real hardware range; nil if any fan lacks valid limits or ranges are disjoint.
    var synchronizedRange: ClosedRange<Int>? {
        guard case let .fans(list) = state, !list.isEmpty else { return nil }
        var commonMin = Int.min
        var commonMax = Int.max
        for fan in list {
            guard fan.supportsManualControl, let range = fan.safeRange else { return nil }
            commonMin = max(commonMin, range.lowerBound)
            commonMax = min(commonMax, range.upperBound)
        }
        guard commonMin <= commonMax, commonMin > 0 else { return nil }
        return commonMin...commonMax
    }
}

enum FanControlCommand: Equatable, Sendable {
    case setAutomatic
    case setManualTargets([(index: Int, rpm: Int)])

    static func == (lhs: FanControlCommand, rhs: FanControlCommand) -> Bool {
        switch (lhs, rhs) {
        case (.setAutomatic, .setAutomatic):
            return true
        case let (.setManualTargets(a), .setManualTargets(b)):
            guard a.count == b.count else { return false }
            return zip(a, b).allSatisfy { $0.index == $1.index && $0.rpm == $1.rpm }
        default:
            return false
        }
    }

    var cliArguments: [String] {
        switch self {
        case .setAutomatic:
            return ["--smc-set-fan", "auto"]
        case .setManualTargets(let pairs):
            return ["--smc-set-fan", "set"] + pairs.map { "\($0.index):\($0.rpm)" }
        }
    }

    /// Strict grammar:
    ///   --smc-set-fan auto
    ///   --smc-set-fan set <idx>:<rpm> [<idx>:<rpm> ...]
    /// Rejects trailing tokens, extra flags, negative numbers, empty split fields, and duplicate fan indices.
    static func parseCLIArguments(_ args: [String]) -> FanControlCommand? {
        guard args.first == "--smc-set-fan", args.count >= 2 else {
            return nil
        }
        let action = args[1]
        if action == "auto" {
            return args.count == 2 ? .setAutomatic : nil
        }
        if action == "set" {
            guard args.count >= 3 else { return nil }
            var pairs: [(index: Int, rpm: Int)] = []
            var seenIndices: Set<Int> = []
            for token in args.dropFirst(2) {
                let parts = token.split(separator: ":", omittingEmptySubsequences: false)
                guard parts.count == 2,
                      isStrictASCIIDigits(parts[0]),
                      isStrictASCIIDigits(parts[1]),
                      let index = Int(parts[0]), (0...9).contains(index),
                      let rpm = Int(parts[1]), (200...20_000).contains(rpm),
                      seenIndices.insert(index).inserted else {
                    return nil
                }
                pairs.append((index: index, rpm: rpm))
            }
            return pairs.isEmpty ? nil : .setManualTargets(pairs)
        }
        return nil
    }

    private static func isStrictASCIIDigits(_ slice: Substring) -> Bool {
        guard !slice.isEmpty else { return false }
        return slice.unicodeScalars.allSatisfy { $0.value >= 48 && $0.value <= 57 }
    }
}

enum FanControlApplyResult: Equatable, Sendable {
    case success(String)
    case cancelled
    case failure(String)
}

struct PinnedExecutableIdentity: Equatable, Sendable {
    let resolvedPath: String
    let byteSize: UInt64
    let sha256Hex: String
}

// MARK: - Testable SMC Fan Transport

struct SMCKeyDescriptor: Equatable, Sendable {
    let type: UInt32
    let size: UInt32
}

protocol SMCFanTransport {
    func readKeyInfo(_ key: String) -> SMCKeyDescriptor?
    func readRawBytes(_ key: String, size: UInt32) -> [UInt8]?
    func writeRawBytes(_ key: String, payload: [UInt8]) -> Bool
}

extension SMCFanTransport {
    func readDouble(_ key: String) -> Double? {
        guard let info = readKeyInfo(key),
              let raw = readRawBytes(key, size: info.size) else { return nil }
        return AppleSMCFanController.decodeSMCNumber(type: info.type, size: info.size, bytes: raw)
    }

    func readRawUInt8(_ key: String) -> UInt8? {
        guard let info = readKeyInfo(key), info.size == 1,
              let raw = readRawBytes(key, size: 1), raw.count == 1 else { return nil }
        return raw[0]
    }

    func readRawUInt16(_ key: String) -> UInt16? {
        guard let info = readKeyInfo(key), info.size == 2,
              let raw = readRawBytes(key, size: 2), raw.count == 2 else { return nil }
        return (UInt16(raw[0]) << 8) | UInt16(raw[1])
    }

    func writeUInt8(_ key: String, value: UInt8) -> Bool {
        guard let info = readKeyInfo(key), info.size == 1 else { return false }
        return writeRawBytes(key, payload: [value])
    }

    func writeUInt16(_ key: String, value: UInt16) -> Bool {
        guard let info = readKeyInfo(key), info.size == 2 else { return false }
        return writeRawBytes(key, payload: [UInt8((value >> 8) & 0xFF), UInt8(value & 0xFF)])
    }

    func writeFanTarget(_ key: String, rpm: Double) -> Bool {
        guard let info = readKeyInfo(key),
              let payload = AppleSMCFanController.encodeFanTargetPayload(type: info.type, size: info.size, rpm: rpm) else {
            return false
        }
        return writeRawBytes(key, payload: payload)
    }
}

private final class IOKitSMCFanTransport: SMCFanTransport {
    private enum Command: UInt8 {
        case readValue = 5
        case writeValue = 6
        case keyInfo = 9
    }

    private struct Packet {
        static let size = 80
        private static let key = 0
        private static let dataSize = 28
        private static let dataType = 32
        private static let result = 40
        private static let command = 42
        private static let value = 48

        var bytes = Data(count: Self.size)

        init() {}

        init(key: UInt32, command: Command, size: UInt32 = 0, payload: [UInt8] = []) {
            set(key, at: Self.key)
            set(size, at: Self.dataSize)
            bytes[Self.command] = command.rawValue
            for (idx, b) in payload.prefix(32).enumerated() {
                bytes[Self.value + idx] = b
            }
        }

        var succeeded: Bool { bytes[Self.result] == 0 }
        var dataSize: UInt32 { readUInt32(at: Self.dataSize) }
        var dataType: UInt32 { readUInt32(at: Self.dataType) }

        func rawPayload(size: UInt32) -> [UInt8] {
            let count = min(32, Int(size))
            return Array(bytes[Self.value ..< Self.value + count])
        }

        private func readUInt32(at offset: Int) -> UInt32 {
            bytes.withUnsafeBytes { UInt32(littleEndian: $0.loadUnaligned(fromByteOffset: offset, as: UInt32.self)) }
        }

        private mutating func set(_ value: UInt32, at offset: Int) {
            withUnsafeBytes(of: value.littleEndian) { input in
                bytes.replaceSubrange(offset ..< offset + input.count, with: input)
            }
        }
    }

    private static let callSelector: UInt32 = 2
    private let connection: io_connect_t

    init?(openConnection: Void = ()) {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        var conn: io_connect_t = 0
        guard IOServiceOpen(service, mach_task_self_, 0, &conn) == KERN_SUCCESS else {
            return nil
        }
        self.connection = conn
    }

    deinit {
        IOServiceClose(connection)
    }

    func readKeyInfo(_ key: String) -> SMCKeyDescriptor? {
        guard let info = call(Packet(key: fourCC(key), command: .keyInfo)),
              (1...4).contains(info.dataSize) else { return nil }
        return SMCKeyDescriptor(type: info.dataType, size: info.dataSize)
    }

    func readRawBytes(_ key: String, size: UInt32) -> [UInt8]? {
        guard (1...32).contains(size),
              let val = call(Packet(key: fourCC(key), command: .readValue, size: size)) else { return nil }
        return val.rawPayload(size: size)
    }

    func writeRawBytes(_ key: String, payload: [UInt8]) -> Bool {
        guard !payload.isEmpty, payload.count <= 32 else { return false }
        return call(Packet(key: fourCC(key), command: .writeValue, size: UInt32(payload.count), payload: payload)) != nil
    }

    private func fourCC(_ key: String) -> UInt32 {
        key.utf8.reduce(UInt32(0)) { ($0 << 8) | UInt32($1) }
    }

    private func call(_ input: Packet) -> Packet? {
        var output = Packet()
        var outputSize = Packet.size
        let kr = input.bytes.withUnsafeBytes { inputBytes in
            output.bytes.withUnsafeMutableBytes { outputBytes in
                IOConnectCallStructMethod(
                    connection, Self.callSelector,
                    inputBytes.baseAddress, inputBytes.count,
                    outputBytes.baseAddress, &outputSize
                )
            }
        }
        guard kr == KERN_SUCCESS, outputSize == Packet.size, output.succeeded else { return nil }
        return output
    }
}

// MARK: - AppleSMC Fan Controller Logic

enum AppleSMCFanController {
    static let typeUI8: UInt32 = 0x75693820
    static let typeUI16: UInt32 = 0x75693136
    static let typeFPE2: UInt32 = 0x66706532
    static let typeFP88: UInt32 = 0x66703838
    static let typeSP78: UInt32 = 0x73703738
    static let typeFLT: UInt32 = 0x666c7420

    private static let temperatureKeys = ["Tp09", "Tp01", "Tp05", "Tp0D", "Tp0H", "TC0P", "TC0D", "TC0E", "TC0F"]
    private static let readBackToleranceRPM: Double = 60.0

    static func decodeSMCNumber(type: UInt32, size: UInt32, bytes: [UInt8]) -> Double? {
        guard bytes.count >= Int(size) else { return nil }
        let decoded: Double
        switch (type, size) {
        case (typeUI8, 1):
            decoded = Double(bytes[0])
        case (typeUI16, 2):
            decoded = Double((UInt16(bytes[0]) << 8) | UInt16(bytes[1]))
        case (typeFPE2, 2):
            decoded = Double((UInt16(bytes[0]) << 8) | UInt16(bytes[1])) / 4.0
        case (typeFP88, 2):
            decoded = Double((UInt16(bytes[0]) << 8) | UInt16(bytes[1])) / 256.0
        case (typeSP78, 2):
            decoded = Double(Int16(bitPattern: (UInt16(bytes[0]) << 8) | UInt16(bytes[1]))) / 256.0
        case (typeFLT, 4):
            let bits = UInt32(bytes[0])
                | (UInt32(bytes[1]) << 8)
                | (UInt32(bytes[2]) << 16)
                | (UInt32(bytes[3]) << 24)
            decoded = Double(Float(bitPattern: bits))
        default:
            return nil
        }
        guard decoded.isFinite, abs(decoded) <= 1_000_000 else { return nil }
        return decoded
    }

    static func encodeFanTargetPayload(type: UInt32, size: UInt32, rpm: Double) -> [UInt8]? {
        guard rpm.isFinite, rpm >= 0, rpm <= 20_000 else { return nil }
        switch (type, size) {
        case (typeFLT, 4): // Apple Silicon little-endian IEEE 754 float
            let bits = Float(rpm).bitPattern.littleEndian
            return withUnsafeBytes(of: bits) { Array($0) }
        case (typeFPE2, 2): // Intel 14.2 big-endian fixed point
            let scaled = (rpm * 4.0).rounded()
            guard scaled.isFinite, scaled >= 0, scaled <= Double(UInt16.max),
                  let raw = UInt16(exactly: scaled) else { return nil }
            return [UInt8((raw >> 8) & 0xFF), UInt8(raw & 0xFF)]
        default:
            return nil
        }
    }

    static func safeRPMInt(_ value: Double?, minAllowed: Int = 0, maxAllowed: Int = 20_000) -> Int? {
        guard let value, value.isFinite else { return nil }
        let rounded = value.rounded()
        guard rounded.isFinite, let intVal = Int(exactly: rounded),
              intVal >= minAllowed, intVal <= maxAllowed else {
            return nil
        }
        return intVal
    }

    private static func discoverPerFanModeKey(index: Int, transport: SMCFanTransport) -> String? {
        for key in ["F\(index)Md", "F\(index)md"] {
            if let info = transport.readKeyInfo(key), info.size == 1 {
                return key
            }
        }
        return nil
    }

    private static func isTargetKeyWritable(index: Int, transport: SMCFanTransport) -> Bool {
        guard let info = transport.readKeyInfo("F\(index)Tg") else { return false }
        return (info.type == typeFLT && info.size == 4) || (info.type == typeFPE2 && info.size == 2)
    }

    static func readSnapshot() -> FanHardwareSnapshot {
        guard let transport = IOKitSMCFanTransport() else {
            return FanHardwareSnapshot(state: .unavailable, cpuTemperatureCelsius: nil)
        }
        return readSnapshot(transport: transport)
    }

    static func readSnapshot(transport: SMCFanTransport) -> FanHardwareSnapshot {
        var tempSamples: [Double] = []
        for key in temperatureKeys {
            if let t = transport.readDouble(key), t.isFinite, (15.0...115.0).contains(t) {
                tempSamples.append(t)
            }
        }
        let avgTemp = tempSamples.isEmpty ? nil : tempSamples.reduce(0, +) / Double(tempSamples.count)

        guard let rawCount = transport.readDouble("FNum"),
              let fanCount = safeRPMInt(rawCount, minAllowed: 0, maxAllowed: 10),
              Double(fanCount) == rawCount else {
            return FanHardwareSnapshot(state: .unavailable, cpuTemperatureCelsius: avgTemp)
        }
        if fanCount == 0 {
            return FanHardwareSnapshot(state: .fanless, cpuTemperatureCelsius: avgTemp)
        }

        let legacyForceMask: UInt16? = transport.readRawUInt16("FS! ")
        var fans: [FanHardwareInfo] = []
        for i in 0..<fanCount {
            guard let actual = safeRPMInt(transport.readDouble("F\(i)Ac")) else { continue }
            let rawMin = safeRPMInt(transport.readDouble("F\(i)Mn"), minAllowed: 1, maxAllowed: 20_000)
            let rawMax = safeRPMInt(transport.readDouble("F\(i)Mx"), minAllowed: 1, maxAllowed: 20_000)
            let validMin: Int?
            let validMax: Int?
            if let lo = rawMin, let hi = rawMax, hi >= lo {
                validMin = lo
                validMax = hi
            } else {
                validMin = nil
                validMax = nil
            }
            let targetVal = safeRPMInt(transport.readDouble("F\(i)Tg"))

            let mode: FanControlMode
            let hasModeControl: Bool
            if let modeKey = discoverPerFanModeKey(index: i, transport: transport),
               let mdByte = transport.readRawUInt8(modeKey) {
                mode = (mdByte == 1) ? .manual : (mdByte == 0 ? .automatic : .unknown)
                hasModeControl = true
            } else if let mask = legacyForceMask {
                mode = (mask & (UInt16(1) << UInt16(i))) != 0 ? .manual : .automatic
                hasModeControl = true
            } else {
                mode = .unknown
                hasModeControl = false
            }

            let targetWritable = isTargetKeyWritable(index: i, transport: transport)
            let supportsManual = hasModeControl && targetWritable && validMin != nil && validMax != nil
            let title = fanCount == 1 ? "主风扇" : "风扇 \(i + 1)"
            fans.append(FanHardwareInfo(
                index: i,
                name: title,
                actualRPM: actual,
                minRPM: validMin,
                maxRPM: validMax,
                targetRPM: targetVal,
                mode: mode,
                supportsManualControl: supportsManual
            ))
        }
        if fans.isEmpty {
            return FanHardwareSnapshot(state: .unavailable, cpuTemperatureCelsius: avgTemp)
        }
        return FanHardwareSnapshot(state: .fans(fans), cpuTemperatureCelsius: avgTemp)
    }

    /// Executes inside privileged CLI invocation (`QuickToggle --smc-set-fan ...`).
    /// Preflights all fans before any write, clamps strictly to live hardware [F{i}Mn, F{i}Mx],
    /// verifies read-back state, and rolls back every modified fan on failure.
    static func executePrivilegedCLI(_ command: FanControlCommand) -> (success: Bool, message: String) {
        guard let transport = IOKitSMCFanTransport() else {
            return (false, "无法打开 AppleSMC 设备连接")
        }
        return executePrivilegedCLI(command, transport: transport)
    }

    static func executePrivilegedCLI(_ command: FanControlCommand, transport: SMCFanTransport) -> (success: Bool, message: String) {
        guard let rawCount = transport.readDouble("FNum"),
              let fanCount = safeRPMInt(rawCount, minAllowed: 1, maxAllowed: 10),
              Double(fanCount) == rawCount else {
            return (false, "当前设备无物理风扇或无法读取风扇数量")
        }

        switch command {
        case .setAutomatic:
            var perFanModeKeys: [(index: Int, key: String)] = []
            var legacyFanIndices: [Int] = []
            var unsupportedIndices: [Int] = []

            let hasLegacyMask = transport.readKeyInfo("FS! ")?.size == 2
            for i in 0..<fanCount {
                if let key = discoverPerFanModeKey(index: i, transport: transport) {
                    perFanModeKeys.append((i, key))
                } else if hasLegacyMask {
                    legacyFanIndices.append(i)
                } else {
                    unsupportedIndices.append(i)
                }
            }

            if perFanModeKeys.isEmpty && legacyFanIndices.isEmpty {
                return (false, "当前机型未暴露风扇控制模式键")
            }

            var failures: [String] = []
            for idx in unsupportedIndices {
                failures.append("风扇 \(idx + 1) 未暴露模式键")
            }

            // Attempt automatic restoration independently for every per-fan controlled fan.
            for item in perFanModeKeys {
                if !transport.writeUInt8(item.key, value: 0) {
                    failures.append("风扇 \(item.index + 1) 写入自动模式失败")
                    continue
                }
                if let verified = transport.readRawUInt8(item.key), verified != 0 {
                    failures.append("风扇 \(item.index + 1) 硬件未接受自动模式恢复（当前值 \(verified)）")
                }
            }

            // For Intel legacy FS! fans, read current mask first and clear only the known fan bits.
            if !legacyFanIndices.isEmpty {
                guard let currentMask = transport.readRawUInt16("FS! ") else {
                    failures.append("无法读取 SMC 风扇控制掩码 FS!")
                    return (false, failures.joined(separator: "；"))
                }
                var clearBits: UInt16 = 0
                for idx in legacyFanIndices {
                    clearBits |= (UInt16(1) << UInt16(idx))
                }
                let nextMask = currentMask & ~clearBits
                if !transport.writeUInt16("FS! ", value: nextMask) {
                    failures.append("写入 SMC 自动模式掩码 FS! 失败")
                } else if let verifiedMask = transport.readRawUInt16("FS! "), (verifiedMask & clearBits) != 0 {
                    failures.append("硬件未接受 FS! 自动模式恢复")
                }
            }

            if failures.isEmpty {
                return (true, "已恢复系统自动温控")
            }
            return (false, "部分风扇恢复自动失败：" + failures.joined(separator: "；"))

        case .setManualTargets(let pairs):
            // Phase 1: Full preflight validation and backup snapshot BEFORE any SMC write.
            guard !pairs.isEmpty else {
                return (false, "未指定任何风扇目标转速")
            }

            enum ControlScheme {
                case perFan(modeKey: String, prevMode: UInt8)
                case legacyMask
            }

            struct PlannedWrite {
                let index: Int
                let clampedRPM: Int
                let targetKey: String
                let prevTargetBytes: [UInt8]
                let scheme: ControlScheme
            }

            var seenIndices: Set<Int> = []
            var needsLegacyMask = false
            var plans: [PlannedWrite] = []
            var cachedLegacyMask: UInt16?

            for pair in pairs {
                guard (0..<fanCount).contains(pair.index) else {
                    return (false, "风扇编号 \(pair.index) 超出范围（共 \(fanCount) 把）")
                }
                guard seenIndices.insert(pair.index).inserted else {
                    return (false, "风扇编号 \(pair.index) 重复指定")
                }
                guard let hwMin = safeRPMInt(transport.readDouble("F\(pair.index)Mn"), minAllowed: 1, maxAllowed: 20_000),
                      let hwMax = safeRPMInt(transport.readDouble("F\(pair.index)Mx"), minAllowed: 1, maxAllowed: 20_000),
                      hwMax >= hwMin else {
                    return (false, "无法读取风扇 \(pair.index + 1) 的有效硬件转速上下限，已拒绝写入")
                }
                let targetKey = "F\(pair.index)Tg"
                guard let targetInfo = transport.readKeyInfo(targetKey),
                      (targetInfo.type == typeFLT && targetInfo.size == 4) || (targetInfo.type == typeFPE2 && targetInfo.size == 2),
                      let prevTargetBytes = transport.readRawBytes(targetKey, size: targetInfo.size) else {
                    return (false, "无法读取风扇 \(pair.index + 1) 的目标转速键 \(targetKey)")
                }

                let scheme: ControlScheme
                if let modeKey = discoverPerFanModeKey(index: pair.index, transport: transport),
                   let prevMode = transport.readRawUInt8(modeKey) {
                    scheme = .perFan(modeKey: modeKey, prevMode: prevMode)
                } else {
                    if cachedLegacyMask == nil {
                        guard let mask = transport.readRawUInt16("FS! ") else {
                            return (false, "无法读取 SMC 风扇控制模式键或 FS! 掩码，已拒绝写入")
                        }
                        cachedLegacyMask = mask
                    }
                    needsLegacyMask = true
                    scheme = .legacyMask
                }

                let clamped = min(hwMax, max(hwMin, pair.rpm))
                plans.append(PlannedWrite(
                    index: pair.index,
                    clampedRPM: clamped,
                    targetKey: targetKey,
                    prevTargetBytes: prevTargetBytes,
                    scheme: scheme
                ))
            }

            // Phase 2: Transactional execution with full multi-fan rollback on any write or verification failure.
            struct AppliedRecord {
                let plan: PlannedWrite
                let modeTouched: Bool
                let targetTouched: Bool
            }

            var applied: [AppliedRecord] = []
            var legacyMaskWritten = false
            let originalLegacyMask = cachedLegacyMask

            func rollbackAll() -> [String] {
                var rollbackErrors: [String] = []
                if legacyMaskWritten, let originalLegacyMask {
                    if !transport.writeUInt16("FS! ", value: originalLegacyMask) {
                        rollbackErrors.append("回滚 FS! 掩码失败")
                    }
                }
                for rec in applied.reversed() {
                    if rec.targetTouched {
                        if !transport.writeRawBytes(rec.plan.targetKey, payload: rec.plan.prevTargetBytes) {
                            rollbackErrors.append("回滚风扇 \(rec.plan.index + 1) 目标转速失败")
                        }
                    }
                    if rec.modeTouched, case let .perFan(modeKey, prevMode) = rec.plan.scheme {
                        if !transport.writeUInt8(modeKey, value: prevMode) {
                            rollbackErrors.append("回滚风扇 \(rec.plan.index + 1) 模式失败")
                        }
                    }
                }
                return rollbackErrors
            }

            func failAndRollback(_ reason: String) -> (Bool, String) {
                let rbErrors = rollbackAll()
                if rbErrors.isEmpty {
                    return (false, "\(reason)（已回滚全部风扇状态）")
                }
                return (false, "\(reason)；回滚异常：" + rbErrors.joined(separator: "；"))
            }

            var nextLegacyMask: UInt16 = originalLegacyMask ?? 0
            var legacyCheckPlans: [PlannedWrite] = []
            var appliedSummary: [String] = []

            for plan in plans {
                switch plan.scheme {
                case .perFan(let modeKey, _):
                    guard transport.writeUInt8(modeKey, value: 1) else {
                        return failAndRollback("切换风扇 \(plan.index + 1) 为手动模式失败（需要管理员权限）")
                    }
                    applied.append(AppliedRecord(plan: plan, modeTouched: true, targetTouched: false))

                    guard transport.writeFanTarget(plan.targetKey, rpm: Double(plan.clampedRPM)) else {
                        return failAndRollback("写入风扇 \(plan.index + 1) 目标转速失败")
                    }
                    applied[applied.count - 1] = AppliedRecord(plan: plan, modeTouched: true, targetTouched: true)

                    // Verify read-back mode and target RPM so silent hardware rejection is caught immediately.
                    guard let verifiedMode = transport.readRawUInt8(modeKey), verifiedMode == 1 else {
                        return failAndRollback("当前机型硬件未接受风扇 \(plan.index + 1) 手动模式写入")
                    }
                    guard let verifiedTarget = transport.readDouble(plan.targetKey),
                          abs(verifiedTarget - Double(plan.clampedRPM)) <= readBackToleranceRPM else {
                        return failAndRollback("风扇 \(plan.index + 1) 转速回读校验未通过，硬件未接受目标值")
                    }

                case .legacyMask:
                    guard transport.writeFanTarget(plan.targetKey, rpm: Double(plan.clampedRPM)) else {
                        return failAndRollback("写入风扇 \(plan.index + 1) 目标转速失败")
                    }
                    applied.append(AppliedRecord(plan: plan, modeTouched: false, targetTouched: true))
                    nextLegacyMask |= (UInt16(1) << UInt16(plan.index))
                    legacyCheckPlans.append(plan)
                }
                appliedSummary.append("风扇\(plan.index + 1) \(plan.clampedRPM) RPM")
            }

            if needsLegacyMask {
                guard transport.writeUInt16("FS! ", value: nextLegacyMask) else {
                    return failAndRollback("写入风扇手动模式掩码 FS! 失败")
                }
                legacyMaskWritten = true
                var requiredBits: UInt16 = 0
                for plan in legacyCheckPlans {
                    requiredBits |= (UInt16(1) << UInt16(plan.index))
                }
                guard let verifiedMask = transport.readRawUInt16("FS! "),
                      (verifiedMask & requiredBits) == requiredBits else {
                    return failAndRollback("FS! 手动模式掩码回读校验未通过")
                }
                for plan in legacyCheckPlans {
                    guard let verifiedTarget = transport.readDouble(plan.targetKey),
                          abs(verifiedTarget - Double(plan.clampedRPM)) <= readBackToleranceRPM else {
                        return failAndRollback("风扇 \(plan.index + 1) 目标转速回读校验未通过")
                    }
                }
            }

            return (true, "已应用：" + appliedSummary.joined(separator: " · "))
        }
    }

    // MARK: Executable Integrity Pinning & Privileged Script Construction

    static func captureExecutableIdentity(path: String? = Bundle.main.executablePath) -> PinnedExecutableIdentity? {
        guard let path, !path.isEmpty else { return nil }
        guard let resolvedC = realpath(path, nil) else { return nil }
        defer { free(resolvedC) }
        let resolvedPath = String(cString: resolvedC)

        let fd = open(resolvedPath, O_RDONLY | O_NOFOLLOW)
        guard fd >= 0 else { return nil }
        defer { close(fd) }

        var st = stat()
        guard fstat(fd, &st) == 0,
              (st.st_mode & S_IFMT) == S_IFREG,
              st.st_size > 0,
              st.st_size <= 128 * 1024 * 1024 else {
            return nil
        }

        var hasher = SHA256()
        var buffer = [UInt8](repeating: 0, count: 65_536)
        var totalRead: UInt64 = 0
        while true {
            let n = read(fd, &buffer, buffer.count)
            if n > 0 {
                hasher.update(data: buffer.prefix(n))
                totalRead += UInt64(n)
            } else if n == 0 {
                break
            } else {
                return nil
            }
        }
        guard totalRead == UInt64(st.st_size) else { return nil }
        let digest = hasher.finalize().map { String(format: "%02x", $0) }.joined()
        return PinnedExecutableIdentity(resolvedPath: resolvedPath, byteSize: totalRead, sha256Hex: digest)
    }

    static func shellQuoted(_ value: String) -> String {
        "'" + value.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    static func appleScriptStringEscaped(_ value: String) -> String {
        value
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "\r", with: "\\r")
            .replacingOccurrences(of: "\n", with: "\\n")
    }

    static func buildPrivilegedShellCommand(identity: PinnedExecutableIdentity, command: FanControlCommand) -> String? {
        guard !identity.resolvedPath.isEmpty,
              identity.byteSize > 0,
              identity.sha256Hex.count == 64,
              identity.sha256Hex.unicodeScalars.allSatisfy({ ($0.value >= 48 && $0.value <= 57) || ($0.value >= 97 && $0.value <= 102) }) else {
            return nil
        }
        let quotedSrc = shellQuoted(identity.resolvedPath)
        let quotedArgs = command.cliArguments.map(shellQuoted).joined(separator: " ")
        // Copy into a root-owned 0700 directory and verify exact byte size + SHA-256 digest before execution
        // so user-writable app bundles cannot be swapped in a TOCTOU race during authorization.
        return [
            "umask 077",
            "SRC=\(quotedSrc)",
            "[ -f \"$SRC\" ] && [ ! -L \"$SRC\" ] || { echo '应用可执行文件无效' >&2; exit 70; }",
            "SIZE=$(/usr/bin/stat -f %z \"$SRC\") || exit 70",
            "[ \"$SIZE\" = '\(identity.byteSize)' ] || { echo '应用二进制大小与启动时不一致，已拒绝提权执行' >&2; exit 73; }",
            "TMPDIR=$(/usr/bin/mktemp -d /private/var/tmp/aigoodchange-smc.XXXXXXXXXX) || exit 71",
            "trap '/bin/rm -rf \"$TMPDIR\"' EXIT",
            "/bin/cp \"$SRC\" \"$TMPDIR/QuickToggle\" || exit 72",
            "/bin/chmod 0700 \"$TMPDIR/QuickToggle\" || exit 72",
            "ACTUAL=$(/usr/bin/shasum -a 256 \"$TMPDIR/QuickToggle\" | /usr/bin/awk '{print $1}')",
            "[ \"$ACTUAL\" = '\(identity.sha256Hex)' ] || { echo '应用二进制 SHA-256 校验失败，已拒绝提权执行' >&2; exit 73; }",
            "\"$TMPDIR/QuickToggle\" \(quotedArgs)"
        ].joined(separator: "; ")
    }

    static func runElevatedCommand(_ command: FanControlCommand, identity: PinnedExecutableIdentity) -> FanControlApplyResult {
        guard let shellCmd = buildPrivilegedShellCommand(identity: identity, command: command) else {
            return .failure("无法生成通过完整性校验的提权命令")
        }
        let escapedCmd = appleScriptStringEscaped(shellCmd)
        let source = "do shell script \"\(escapedCmd)\" with administrator privileges"
        guard let script = NSAppleScript(source: source) else {
            return .failure("无法初始化系统授权脚本")
        }
        var errorDict: NSDictionary?
        let descriptor = script.executeAndReturnError(&errorDict)
        if let errorDict {
            let errNum = (errorDict[NSAppleScript.errorNumber] as? NSNumber)?.intValue ?? 0
            if errNum == -128 {
                return .cancelled
            }
            let message = (errorDict[NSAppleScript.errorBriefMessage] as? String)
                ?? (errorDict[NSAppleScript.errorMessage] as? String)
                ?? "管理员授权或写入失败（错误 \(errNum)）"
            return .failure(message)
        }
        let text = descriptor.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return .success(text.isEmpty ? "风扇转速已更新" : text)
    }
}

// MARK: - App-Owned Serialized Fan Control Coordinator

final class FanControlCoordinator {
    static let shared = FanControlCoordinator()

    private let writeQueue = DispatchQueue(label: "com.aigoodchange.fancontrol.write", qos: .userInitiated)
    private let readQueue = DispatchQueue(label: "com.aigoodchange.fancontrol.read", qos: .utility)

    private var pinnedIdentity: PinnedExecutableIdentity?
    private(set) var isHardwareWriteDisabled = false
    private(set) var isApplying = false
    private(set) var lastStatusMessage: String?
    private(set) var latestSnapshot = FanHardwareSnapshot(state: .unavailable, cpuTemperatureCelsius: nil)

    private var readInFlight = false
    private var readGeneration: UInt64 = 0

    var onSnapshotUpdated: ((FanHardwareSnapshot, Bool) -> Void)?
    var onApplyingStateChanged: ((Bool) -> Void)?
    var onCommandFinished: ((FanControlCommand, FanControlApplyResult) -> Void)?
    var onStatusReport: ((String, Bool) -> Void)?

    private init() {}

    func configureAtLaunch(hardwareWriteDisabled: Bool) {
        isHardwareWriteDisabled = hardwareWriteDisabled
        if !hardwareWriteDisabled && pinnedIdentity == nil {
            pinnedIdentity = AppleSMCFanController.captureExecutableIdentity()
        }
    }

    func requestRefresh(resetDraft: Bool) {
        guard !readInFlight else { return }
        readInFlight = true
        let expectedGen = readGeneration
        readQueue.async { [weak self] in
            let snap = AppleSMCFanController.readSnapshot()
            DispatchQueue.main.async {
                guard let self else { return }
                self.readInFlight = false
                guard self.readGeneration == expectedGen else { return }
                self.latestSnapshot = snap
                self.onSnapshotUpdated?(snap, resetDraft)
            }
        }
    }

    func execute(_ command: FanControlCommand) {
        guard !isApplying else { return }
        if isHardwareWriteDisabled {
            let msg = "诊断/预览模式下已禁用硬件风扇写入。"
            lastStatusMessage = msg
            onCommandFinished?(command, .failure(msg))
            return
        }
        if pinnedIdentity == nil {
            pinnedIdentity = AppleSMCFanController.captureExecutableIdentity()
        }
        guard let identity = pinnedIdentity else {
            let msg = "无法校验当前应用二进制完整性，已取消提权写入。"
            lastStatusMessage = msg
            onCommandFinished?(command, .failure(msg))
            return
        }

        isApplying = true
        onApplyingStateChanged?(true)
        writeQueue.async { [weak self] in
            let result = AppleSMCFanController.runElevatedCommand(command, identity: identity)
            DispatchQueue.main.async {
                guard let self else { return }
                self.isApplying = false
                self.readGeneration &+= 1
                self.onApplyingStateChanged?(false)
                switch result {
                case .success(let msg):
                    self.lastStatusMessage = "✓ \(msg)"
                    self.onStatusReport?(msg, false)
                case .cancelled:
                    self.lastStatusMessage = "已取消管理员授权，转速未变更。"
                case .failure(let err):
                    self.lastStatusMessage = "未能应用：\(err)"
                    self.onStatusReport?("风扇调速失败：\(err)", true)
                }
                self.onCommandFinished?(command, result)
                if case .success = result {
                    self.requestRefresh(resetDraft: command == .setAutomatic)
                }
            }
        }
    }
}

// MARK: - Lightweight Integrated Fan Control Panel (Zero External Apps)

final class FanControlPanelController: NSObject, NSWindowDelegate {
    var onClosed: (() -> Void)?

    private let coordinator: FanControlCoordinator
    private var window: NSPanel?
    private var container: TokenMonitorGlassPanelView?
    private var refreshTimer: Timer?
    private var latestSnapshot: FanHardwareSnapshot
    private var draftTargetRPM: Int?
    private var visibilityObservers: [NSObjectProtocol] = []

    private let tempBadge = NSTextField(labelWithString: "—")
    private let liveRPMLabel = NSTextField(labelWithString: "检测中…")
    private let rangeLabel = NSTextField(labelWithString: "")
    private let targetLabel = NSTextField(labelWithString: "")
    private let slider = NSSlider(value: 1500, minValue: 1000, maxValue: 3500, target: nil, action: nil)
    private let sliderCard = FanControlRowBox()
    private let messageLabel = NSTextField(wrappingLabelWithString: "")
    private let statusLabel = NSTextField(wrappingLabelWithString: "写入 AppleSMC 转速需管理员授权，完全内置于轻唤。")
    private let autoButton = TokenMonitorPillButton(title: "恢复自动", symbolName: "arrow.uturn.backward", target: nil, action: nil)
    private let applyButton = TokenMonitorPillButton(title: "应用转速", symbolName: "checkmark.circle", target: nil, action: nil)
    private var presetButtons: [TokenMonitorPillButton] = []

    init(coordinator: FanControlCoordinator = .shared) {
        self.coordinator = coordinator
        self.latestSnapshot = coordinator.latestSnapshot
        super.init()
        bindCoordinator()
    }

    deinit {
        stopPolling()
        removeVisibilityObservers()
        unbindCoordinator()
    }

    private func bindCoordinator() {
        coordinator.onSnapshotUpdated = { [weak self] snap, resetDraft in
            self?.applySnapshot(snap, resetDraft: resetDraft)
        }
        coordinator.onApplyingStateChanged = { [weak self] applying in
            guard let self else { return }
            if applying {
                self.statusLabel.stringValue = "正在校验完整性并请求管理员授权写入 AppleSMC…"
            }
            self.updateControlInteractivity()
        }
        coordinator.onCommandFinished = { [weak self] _, result in
            guard let self else { return }
            switch result {
            case .success(let msg):
                self.statusLabel.stringValue = "✓ \(msg)"
            case .cancelled:
                self.statusLabel.stringValue = "已取消管理员授权，转速未变更。"
            case .failure(let err):
                self.statusLabel.stringValue = "未能应用：\(err)"
            }
            self.updateControlInteractivity()
        }
    }

    private func unbindCoordinator() {
        coordinator.onSnapshotUpdated = nil
        coordinator.onApplyingStateChanged = nil
        coordinator.onCommandFinished = nil
    }

    func present(anchorWindow: NSWindow?) {
        let panel = ensureWindow()
        bindCoordinator()
        if let last = coordinator.lastStatusMessage {
            statusLabel.stringValue = last
        } else if coordinator.isHardwareWriteDisabled {
            statusLabel.stringValue = "诊断/预览模式下仅支持查看风扇状态，已禁用硬件写入。"
        }
        applySnapshot(coordinator.latestSnapshot, resetDraft: true)
        coordinator.requestRefresh(resetDraft: true)
        NSApp.activate(ignoringOtherApps: true)
        if let anchorWindow, anchorWindow.isVisible {
            let af = anchorWindow.frame
            let s = panel.frame.size
            panel.setFrameOrigin(NSPoint(x: (af.midX - s.width / 2).rounded(), y: (af.midY - s.height / 2).rounded()))
        } else {
            panel.center()
        }
        panel.makeKeyAndOrderFront(nil)
        updatePollingForVisibility()
    }

    func closePanel() {
        stopPolling()
        unbindCoordinator()
        window?.orderOut(nil)
        onClosed?()
    }

    func windowWillClose(_ notification: Notification) {
        stopPolling()
        unbindCoordinator()
        onClosed?()
    }

    func windowDidMiniaturize(_ notification: Notification) {
        updatePollingForVisibility()
    }

    func windowDidDeminiaturize(_ notification: Notification) {
        updatePollingForVisibility()
    }

    func windowDidChangeOcclusionState(_ notification: Notification) {
        updatePollingForVisibility()
    }

    private func ensureWindow() -> NSPanel {
        if let window { return window }
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 276),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        panel.title = "风扇调速"
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.delegate = self

        let glass = TokenMonitorGlassPanelView(frame: panel.contentRect(forFrameRect: panel.frame), cornerRadius: 16)
        panel.contentView = glass
        container = glass
        buildUI(in: glass.contentHostView)
        window = panel
        installVisibilityObservers(for: panel)
        return panel
    }

    private func installVisibilityObservers(for panel: NSPanel) {
        removeVisibilityObservers()
        let nc = NotificationCenter.default
        visibilityObservers.append(nc.addObserver(forName: NSApplication.didHideNotification, object: nil, queue: .main) { [weak self] _ in
            self?.stopPolling()
        })
        visibilityObservers.append(nc.addObserver(forName: NSApplication.didUnhideNotification, object: nil, queue: .main) { [weak self] _ in
            self?.updatePollingForVisibility()
        })
        visibilityObservers.append(nc.addObserver(forName: NSWindow.didBecomeKeyNotification, object: panel, queue: .main) { [weak self] _ in
            self?.updatePollingForVisibility()
        })
    }

    private func removeVisibilityObservers() {
        for obs in visibilityObservers {
            NotificationCenter.default.removeObserver(obs)
        }
        visibilityObservers.removeAll()
    }

    private func updatePollingForVisibility() {
        guard let panel = window,
              panel.isVisible,
              !panel.isMiniaturized,
              !NSApp.isHidden,
              panel.occlusionState.contains(.visible) else {
            stopPolling()
            return
        }
        startPolling()
    }

    private func buildUI(in host: NSView) {
        let titleLabel = NSTextField(labelWithString: "内置风扇调速")
        titleLabel.font = .systemFont(ofSize: 15, weight: .semibold)
        tempBadge.font = .monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
        tempBadge.textColor = .systemOrange

        let header = NSStackView(views: [titleLabel, NSView(), tempBadge])
        header.orientation = .horizontal
        header.alignment = .centerY

        let presetRow = NSStackView()
        presetRow.orientation = .horizontal
        presetRow.alignment = .centerY
        presetRow.spacing = 6
        presetButtons.removeAll()
        for (idx, preset) in FanSpeedPreset.allCases.enumerated() {
            let btn = TokenMonitorPillButton(title: preset.title, symbolName: nil, target: self, action: #selector(presetClicked(_:)))
            btn.tag = idx
            presetButtons.append(btn)
            presetRow.addArrangedSubview(btn)
        }
        presetRow.addArrangedSubview(NSView())

        liveRPMLabel.font = .monospacedDigitSystemFont(ofSize: 13.5, weight: .bold)
        targetLabel.font = .monospacedDigitSystemFont(ofSize: 11, weight: .medium)
        targetLabel.textColor = .secondaryLabelColor
        rangeLabel.font = .monospacedDigitSystemFont(ofSize: 10.5, weight: .regular)
        rangeLabel.textColor = .secondaryLabelColor
        slider.target = self
        slider.action = #selector(sliderChanged(_:))
        slider.isContinuous = true

        let rpmTop = NSStackView(views: [liveRPMLabel, NSView(), targetLabel])
        rpmTop.orientation = .horizontal
        rpmTop.alignment = .centerY
        let cardStack = NSStackView(views: [rpmTop, slider, rangeLabel])
        cardStack.orientation = .vertical
        cardStack.alignment = .leading
        cardStack.spacing = 6
        cardStack.translatesAutoresizingMaskIntoConstraints = false
        sliderCard.translatesAutoresizingMaskIntoConstraints = false
        sliderCard.addSubview(cardStack)
        NSLayoutConstraint.activate([
            cardStack.leadingAnchor.constraint(equalTo: sliderCard.leadingAnchor, constant: 12),
            cardStack.trailingAnchor.constraint(equalTo: sliderCard.trailingAnchor, constant: -12),
            cardStack.topAnchor.constraint(equalTo: sliderCard.topAnchor, constant: 10),
            cardStack.bottomAnchor.constraint(equalTo: sliderCard.bottomAnchor, constant: -10),
            rpmTop.widthAnchor.constraint(equalTo: cardStack.widthAnchor),
            slider.widthAnchor.constraint(equalTo: cardStack.widthAnchor)
        ])

        messageLabel.font = .systemFont(ofSize: 12)
        messageLabel.textColor = .secondaryLabelColor
        messageLabel.isHidden = true

        statusLabel.font = .systemFont(ofSize: 10.5)
        statusLabel.textColor = .secondaryLabelColor
        statusLabel.maximumNumberOfLines = 2

        autoButton.target = self
        autoButton.action = #selector(restoreAutoClicked)
        applyButton.target = self
        applyButton.action = #selector(applyClicked)
        applyButton.isEmphasizedPill = true

        let footer = NSStackView(views: [autoButton, NSView(), applyButton])
        footer.orientation = .horizontal
        footer.alignment = .centerY
        footer.spacing = 8

        let root = NSStackView(views: [header, presetRow, sliderCard, messageLabel, statusLabel, footer])
        root.orientation = .vertical
        root.alignment = .leading
        root.spacing = 10
        root.translatesAutoresizingMaskIntoConstraints = false
        host.addSubview(root)

        NSLayoutConstraint.activate([
            root.leadingAnchor.constraint(equalTo: host.leadingAnchor, constant: 18),
            root.trailingAnchor.constraint(equalTo: host.trailingAnchor, constant: -18),
            root.topAnchor.constraint(equalTo: host.topAnchor, constant: 32),
            root.bottomAnchor.constraint(equalTo: host.bottomAnchor, constant: -16),
            header.widthAnchor.constraint(equalTo: root.widthAnchor),
            presetRow.widthAnchor.constraint(equalTo: root.widthAnchor),
            sliderCard.widthAnchor.constraint(equalTo: root.widthAnchor),
            messageLabel.widthAnchor.constraint(equalTo: root.widthAnchor),
            statusLabel.widthAnchor.constraint(equalTo: root.widthAnchor),
            footer.widthAnchor.constraint(equalTo: root.widthAnchor)
        ])
    }

    private func startPolling() {
        guard refreshTimer == nil else { return }
        let timer = Timer(timeInterval: 2.0, repeats: true) { [weak self] _ in
            self?.coordinator.requestRefresh(resetDraft: false)
        }
        timer.tolerance = 0.4
        RunLoop.main.add(timer, forMode: .common)
        refreshTimer = timer
    }

    private func stopPolling() {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    private func updateControlInteractivity() {
        let busy = coordinator.isApplying
        let disabledByPreview = coordinator.isHardwareWriteDisabled
        switch latestSnapshot.state {
        case .fans(let fans):
            let hasAnyControllable = fans.contains { $0.supportsManualControl }
            let hasSyncRange = latestSnapshot.synchronizedRange != nil
            let canManual = !busy && !disabledByPreview && hasSyncRange
            let canAuto = !busy && !disabledByPreview && hasAnyControllable
            slider.isEnabled = canManual
            applyButton.isEnabled = canManual
            autoButton.isEnabled = canAuto
            for (idx, btn) in presetButtons.enumerated() {
                let preset = FanSpeedPreset.allCases[idx]
                btn.isEnabled = (preset == .automatic) ? canAuto : canManual
            }
        case .fanless, .unavailable:
            slider.isEnabled = false
            applyButton.isEnabled = false
            autoButton.isEnabled = false
            for btn in presetButtons { btn.isEnabled = false }
        }
    }

    private func applySnapshot(_ snap: FanHardwareSnapshot, resetDraft: Bool) {
        latestSnapshot = snap
        tempBadge.stringValue = snap.cpuTemperatureCelsius.map { "CPU \(SystemMonitorFormatter.formatTemperature($0))" } ?? "温度 —"

        switch snap.state {
        case .fans(let fans):
            let rpmStr = fans.map { SystemMonitorFormatter.formatInteger($0.actualRPM) }.joined(separator: " / ")
            liveRPMLabel.stringValue = "\(rpmStr) RPM"
            let modeText: String
            if snap.anyManualMode {
                modeText = "手动控速"
            } else if snap.allModeUnknown {
                modeText = "只读监测"
            } else {
                modeText = "系统自动"
            }

            if let common = snap.synchronizedRange {
                sliderCard.isHidden = false
                messageLabel.isHidden = true
                let countText = fans.count == 1 ? "单风扇" : "\(fans.count) 把风扇同步"
                rangeLabel.stringValue = "\(countText) · \(modeText) · 硬件范围 \(SystemMonitorFormatter.formatInteger(common.lowerBound))–\(SystemMonitorFormatter.formatInteger(common.upperBound)) RPM"

                if resetDraft || draftTargetRPM == nil {
                    let first = fans[0]
                    let seed = (first.mode == .manual ? first.targetRPM : nil) ?? first.actualRPM
                    draftTargetRPM = min(common.upperBound, max(common.lowerBound, seed))
                }
                let target = min(common.upperBound, max(common.lowerBound, draftTargetRPM ?? common.lowerBound))
                draftTargetRPM = target
                slider.minValue = Double(common.lowerBound)
                slider.maxValue = Double(common.upperBound)
                if abs(slider.doubleValue - Double(target)) > 1 {
                    slider.doubleValue = Double(target)
                }
                targetLabel.stringValue = "目标 \(SystemMonitorFormatter.formatInteger(target)) RPM"
            } else {
                sliderCard.isHidden = false
                messageLabel.isHidden = false
                messageLabel.stringValue = "当前机型未暴露一致的可控硬件转速范围，仅提供只读转速监测。"
                rangeLabel.stringValue = "\(fans.count) 把风扇 · \(modeText)"
                targetLabel.stringValue = "只读"
                draftTargetRPM = nil
            }

        case .fanless:
            sliderCard.isHidden = true
            messageLabel.isHidden = false
            messageLabel.stringValue = "当前 Mac 为无风扇设计，无需调速，仅展示实时温度。"

        case .unavailable:
            sliderCard.isHidden = true
            messageLabel.isHidden = false
            messageLabel.stringValue = "未检测到可读的 AppleSMC 风扇传感器。"
        }
        updateControlInteractivity()
    }

    @objc private func sliderChanged(_ sender: NSSlider) {
        guard let common = latestSnapshot.synchronizedRange else { return }
        let span = common.upperBound - common.lowerBound
        let raw = sender.doubleValue
        let snapped = span >= 100 ? Int((raw / 50.0).rounded() * 50.0) : Int(raw.rounded())
        let clamped = min(common.upperBound, max(common.lowerBound, snapped))
        draftTargetRPM = clamped
        targetLabel.stringValue = "目标 \(SystemMonitorFormatter.formatInteger(clamped)) RPM"
    }

    @objc private func presetClicked(_ sender: NSButton) {
        let all = FanSpeedPreset.allCases
        guard sender.tag >= 0, sender.tag < all.count else { return }
        let preset = all[sender.tag]
        if preset == .automatic {
            coordinator.execute(.setAutomatic)
            return
        }
        guard case let .fans(fans) = latestSnapshot.state,
              let common = latestSnapshot.synchronizedRange else { return }
        let pairs = fans.compactMap { fan -> (index: Int, rpm: Int)? in
            guard let rpm = fan.rpm(for: preset) else { return nil }
            return (fan.index, min(common.upperBound, max(common.lowerBound, rpm)))
        }
        guard pairs.count == fans.count, let first = pairs.first else { return }
        draftTargetRPM = first.rpm
        slider.doubleValue = Double(first.rpm)
        targetLabel.stringValue = "目标 \(SystemMonitorFormatter.formatInteger(first.rpm)) RPM"
        coordinator.execute(.setManualTargets(pairs))
    }

    @objc private func restoreAutoClicked() {
        coordinator.execute(.setAutomatic)
    }

    @objc private func applyClicked() {
        guard case let .fans(fans) = latestSnapshot.state,
              let common = latestSnapshot.synchronizedRange,
              let target = draftTargetRPM else { return }
        let clamped = min(common.upperBound, max(common.lowerBound, target))
        let pairs = fans.map { (index: $0.index, rpm: clamped) }
        coordinator.execute(.setManualTargets(pairs))
    }
}

private final class FanControlRowBox: NSView {
    override func draw(_ dirtyRect: NSRect) {
        let dark = TokenMonitorPalette.isDark(effectiveAppearance)
        TokenMonitorPalette.drawLiquidGlassCard(in: bounds.insetBy(dx: 0.5, dy: 0.5), radius: 12, dark: dark, elevated: false, hovered: false)
    }
}

final class TokenMonitorGlassPanelView: NSView {
    let contentHostView = NSView()
    private var glassBackingView: NSView?
    private let legacyEffectView = NSVisualEffectView()
    private let cornerRadius: CGFloat

    init(frame frameRect: NSRect, cornerRadius: CGFloat = 16) {
        self.cornerRadius = cornerRadius
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.cornerRadius = cornerRadius
        layer?.masksToBounds = true
        contentHostView.translatesAutoresizingMaskIntoConstraints = false

        if let glass = NativeLiquidGlass.makeView(frame: frameRect, cornerRadius: cornerRadius, contentView: contentHostView) {
            glass.translatesAutoresizingMaskIntoConstraints = false
            addSubview(glass)
            glassBackingView = glass
            NSLayoutConstraint.activate([
                glass.leadingAnchor.constraint(equalTo: leadingAnchor),
                glass.trailingAnchor.constraint(equalTo: trailingAnchor),
                glass.topAnchor.constraint(equalTo: topAnchor),
                glass.bottomAnchor.constraint(equalTo: bottomAnchor)
            ])
        } else {
            legacyEffectView.material = .hudWindow
            legacyEffectView.blendingMode = .behindWindow
            legacyEffectView.state = .active
            legacyEffectView.translatesAutoresizingMaskIntoConstraints = false
            addSubview(legacyEffectView)
            addSubview(contentHostView)
            NSLayoutConstraint.activate([
                legacyEffectView.leadingAnchor.constraint(equalTo: leadingAnchor),
                legacyEffectView.trailingAnchor.constraint(equalTo: trailingAnchor),
                legacyEffectView.topAnchor.constraint(equalTo: topAnchor),
                legacyEffectView.bottomAnchor.constraint(equalTo: bottomAnchor),
                contentHostView.leadingAnchor.constraint(equalTo: leadingAnchor),
                contentHostView.trailingAnchor.constraint(equalTo: trailingAnchor),
                contentHostView.topAnchor.constraint(equalTo: topAnchor),
                contentHostView.bottomAnchor.constraint(equalTo: bottomAnchor)
            ])
        }
        updateSurface()
    }

    required init?(coder: NSCoder) { nil }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateSurface()
    }

    private func updateSurface() {
        let dark = TokenMonitorPalette.isDark(effectiveAppearance)
        if let glassBackingView {
            NativeLiquidGlass.setTintColor(TokenMonitorPalette.glassBackground(dark), on: glassBackingView)
        }
        layer?.borderWidth = 1
        layer?.borderColor = TokenMonitorPalette.hairline(dark, strong: true).cgColor
        needsDisplay = true
    }
}
