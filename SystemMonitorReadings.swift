import Darwin
import Foundation
import IOBluetooth
import IOKit
import IOKit.ps

enum SystemMonitorModule: String, CaseIterable, Hashable, Codable, Sendable {
    case cpu
    case gpu
    case memory
    case storage
    case network
    case power
    case fansAndSensors
    case battery
    case bluetooth
    case timeZones

    static let recommendedPreset: Set<SystemMonitorModule> = [.memory, .storage, .network, .power, .fansAndSensors]

    var title: String {
        switch self {
        case .cpu: return "CPU"
        case .gpu: return "GPU"
        case .memory: return "内存"
        case .storage: return "储存"
        case .network: return "网络"
        case .power: return "功耗与用电"
        case .fansAndSensors: return "传感器与风扇"
        case .battery: return "电池"
        case .bluetooth: return "蓝牙"
        case .timeZones: return "多时区"
        }
    }

    var shortTitle: String {
        switch self {
        case .cpu: return "CPU"
        case .gpu: return "GPU"
        case .memory: return "内存"
        case .storage: return "储存"
        case .network: return "网络"
        case .power: return "功耗"
        case .fansAndSensors: return "风扇"
        case .battery: return "电池"
        case .bluetooth: return "蓝牙"
        case .timeZones: return "时区"
        }
    }

    var subtitle: String {
        switch self {
        case .cpu: return "总负载与用户 / 系统占比"
        case .gpu: return "图形核心利用率"
        case .memory: return "已用、压缩与物理内存"
        case .storage: return "启动盘可用与总容量"
        case .network: return "实时下行 / 上行速率"
        case .power: return "实时整机 / 芯片功耗（W）与今日累计用电量（Wh / 度）"
        case .fansAndSensors: return "风扇 RPM 与温度（含 Macs Fan Control）"
        case .battery: return "电量、供电状态与剩余时间"
        case .bluetooth: return "已连接配对蓝牙设备"
        case .timeZones: return "本地时间与自定义对比时区"
        }
    }

    var symbolName: String {
        switch self {
        case .cpu: return "cpu"
        case .gpu: return "square.stack.3d.up"
        case .memory: return "memorychip"
        case .storage: return "internaldrive"
        case .network: return "network"
        case .power: return "bolt.fill"
        case .fansAndSensors: return "fanblades"
        case .battery: return "battery.100"
        case .bluetooth: return "wave.3.right"
        case .timeZones: return "clock"
        }
    }
}

enum SystemMonitorReadings {
    struct CPUUsage: Equatable, Sendable {
        let totalFraction: Double
        let userFraction: Double
        let systemFraction: Double
    }

    struct GPUUsage: Equatable, Sendable {
        let utilizationFraction: Double
        let tilerFraction: Double?
    }

    struct Usage: Equatable, Sendable {
        let usedBytes: UInt64
        let totalBytes: UInt64
        let compressedBytes: UInt64
        let wiredBytes: UInt64

        init(usedBytes: UInt64, totalBytes: UInt64, compressedBytes: UInt64 = 0, wiredBytes: UInt64 = 0) {
            self.usedBytes = usedBytes
            self.totalBytes = totalBytes
            self.compressedBytes = compressedBytes
            self.wiredBytes = wiredBytes
        }

        var availableBytes: UInt64 { totalBytes >= usedBytes ? totalBytes - usedBytes : 0 }
        var fractionUsed: Double { totalBytes > 0 ? min(1, max(0, Double(usedBytes) / Double(totalBytes))) : 0 }
    }

    struct NetworkThroughput: Equatable, Sendable {
        let downloadBytesPerSecond: Double
        let uploadBytesPerSecond: Double
        let interfaceName: String?
    }

    enum PowerSourceKind: String, Equatable, Sendable {
        case systemTotal
        case dcInput
        case batteryDischarge
        case socPackage
    }

    struct PowerUsage: Equatable, Sendable {
        let systemWatts: Double?
        let cpuWatts: Double?
        let gpuWatts: Double?
        let aneWatts: Double?
        let adapterInputWatts: Double?
        let adapterRatedWatts: Int?
        let batteryPowerWatts: Double?
        let todayWh: Double
        let sessionWh: Double
        let sourceKind: PowerSourceKind

        var primaryWatts: Double? {
            if let systemWatts { return systemWatts }
            if let adapterInputWatts { return adapterInputWatts }
            if let batteryPowerWatts, batteryPowerWatts < 0 { return abs(batteryPowerWatts) }
            let packageParts = [cpuWatts, gpuWatts, aneWatts].compactMap { $0 }
            return packageParts.isEmpty ? nil : packageParts.reduce(0, +)
        }
    }

    struct FanReading: Equatable, Sendable {
        let actualRPM: Int?
        let minRPM: Int?
        let maxRPM: Int?

        init(actualRPM: Int?, minRPM: Int? = nil, maxRPM: Int? = nil) {
            self.actualRPM = actualRPM
            self.minRPM = minRPM
            self.maxRPM = maxRPM
        }

        var fraction: Double? {
            guard let actual = actualRPM else { return nil }
            if let low = minRPM, let high = maxRPM, high > low {
                return min(1, max(0, Double(actual - low) / Double(high - low)))
            }
            if let high = maxRPM, high > 0 {
                return min(1, max(0, Double(actual) / Double(high)))
            }
            return min(1, max(0, Double(actual) / 6000.0))
        }
    }

    enum Fans: Equatable, Sendable {
        case speeds([FanReading])
        case fanless
        case unavailable
    }

    struct FansAndSensors: Equatable, Sendable {
        let fans: Fans
        let cpuTemperatureCelsius: Double?
    }

    struct BatteryInfo: Equatable, Sendable {
        let percentage: Int
        let isCharging: Bool
        let isOnAC: Bool
        let minutesRemaining: Int?
        let watts: Double?
        let adapterRatedWatts: Int?

        init(
            percentage: Int,
            isCharging: Bool,
            isOnAC: Bool,
            minutesRemaining: Int?,
            watts: Double? = nil,
            adapterRatedWatts: Int? = nil
        ) {
            self.percentage = percentage
            self.isCharging = isCharging
            self.isOnAC = isOnAC
            self.minutesRemaining = minutesRemaining
            self.watts = watts
            self.adapterRatedWatts = adapterRatedWatts
        }
    }

    enum BatteryState: Equatable, Sendable {
        case present(BatteryInfo)
        case noBattery
        case unavailable
    }

    enum BluetoothState: Equatable, Sendable {
        case connected([String])
        case unavailable
    }

    struct TimeZoneClocks: Equatable, Sendable {
        let localTime: String
        let comparisonName: String
        let comparisonTime: String
    }

    struct Snapshot: Equatable, Sendable {
        let cpu: CPUUsage?
        let gpu: GPUUsage?
        let memory: Usage?
        let storage: Usage?
        let network: NetworkThroughput?
        let power: PowerUsage?
        let fansAndSensors: FansAndSensors?
        let battery: BatteryState?
        let bluetooth: BluetoothState?
        let timeZones: TimeZoneClocks?
        let needsWarmup: Bool

        init(
            cpu: CPUUsage? = nil,
            gpu: GPUUsage? = nil,
            memory: Usage? = nil,
            storage: Usage? = nil,
            network: NetworkThroughput? = nil,
            power: PowerUsage? = nil,
            fansAndSensors: FansAndSensors? = nil,
            battery: BatteryState? = nil,
            bluetooth: BluetoothState? = nil,
            timeZones: TimeZoneClocks? = nil,
            needsWarmup: Bool = false
        ) {
            self.cpu = cpu
            self.gpu = gpu
            self.memory = memory
            self.storage = storage
            self.network = network
            self.power = power
            self.fansAndSensors = fansAndSensors
            self.battery = battery
            self.bluetooth = bluetooth
            self.timeZones = timeZones
            self.needsWarmup = needsWarmup
        }
    }

    struct History: Equatable, Sendable {
        static let maxCount = 24
        var cpu: [Double] = []
        var gpu: [Double] = []
        var memory: [Double] = []
        var networkDownload: [Double] = []
        var networkUpload: [Double] = []
        var powerWatts: [Double] = []

        mutating func append(_ value: Double, to series: WritableKeyPath<History, [Double]>) {
            var current = self[keyPath: series]
            current.append(value)
            if current.count > Self.maxCount {
                current.removeFirst(current.count - Self.maxCount)
            }
            self[keyPath: series] = current
        }
    }

    static func sample(modules: Set<SystemMonitorModule> = Set(SystemMonitorModule.allCases)) -> Snapshot {
        let sampler = SystemMonitorSampler()
        return sampler.sample(modules: modules).snapshot
    }

    static func energyToWatts(rawValue: Int64, unit: String, elapsedSeconds: Double) -> Double? {
        guard rawValue >= 0, elapsedSeconds > 0 else { return nil }
        let trimmed = unit.trimmingCharacters(in: .whitespacesAndNewlines)
        let joulesScale: Double
        switch trimmed {
        case "nJ": joulesScale = 1e-9
        case "uJ", "µJ": joulesScale = 1e-6
        case "mJ": joulesScale = 1e-3
        case "J": joulesScale = 1.0
        default: return nil
        }
        let watts = (Double(rawValue) * joulesScale) / elapsedSeconds
        guard watts.isFinite, watts >= 0, watts <= 600 else { return nil }
        return watts
    }

    static func decodeSignedMilliAmps(_ raw: Any?) -> Int? {
        guard let number = raw as? NSNumber else { return nil }
        let val64 = number.int64Value
        if val64 > Int64(Int32.max) {
            return Int(Int64(bitPattern: number.uint64Value))
        }
        return Int(val64)
    }
}

final class DailyEnergyTracker {
    private static let dateKey = "quickToggle.systemMonitor.energyDate"
    private static let todayWhKey = "quickToggle.systemMonitor.energyTodayWh"

    private let writableDefaults: UserDefaults?
    private let dateProvider: () -> Date
    private var currentDayKey: String
    private var lastSample: (watts: Double, timestamp: CFAbsoluteTime)?
    private var lastPersistedTime: CFAbsoluteTime = 0
    private var lastPersistedWh: Double = 0

    private(set) var todayWh: Double
    private(set) var sessionWh: Double = 0

    init(defaults: UserDefaults?, persist: Bool, dateProvider: @escaping () -> Date = Date.init) {
        self.writableDefaults = persist ? defaults : nil
        self.dateProvider = dateProvider
        let dayKey = Self.dayString(for: dateProvider())
        self.currentDayKey = dayKey

        if let storedDate = defaults?.string(forKey: Self.dateKey), storedDate == dayKey {
            let storedWh = defaults?.double(forKey: Self.todayWhKey) ?? 0
            self.todayWh = storedWh.isFinite && storedWh >= 0 ? storedWh : 0
        } else {
            self.todayWh = 0
            if persist {
                defaults?.set(dayKey, forKey: Self.dateKey)
                defaults?.set(0.0, forKey: Self.todayWhKey)
            }
        }
        self.lastPersistedWh = self.todayWh
    }

    func record(watts: Double, at timestamp: CFAbsoluteTime) {
        rolloverIfNeeded(at: timestamp)
        let clampedWatts = max(0, min(600, watts))
        if let prev = lastSample {
            let rawDelta = timestamp - prev.timestamp
            if rawDelta > 0 {
                let dt = min(30.0, rawDelta)
                let avgWatts = (prev.watts + clampedWatts) * 0.5
                let deltaWh = avgWatts * (dt / 3600.0)
                if deltaWh.isFinite && deltaWh >= 0 {
                    todayWh += deltaWh
                    sessionWh += deltaWh
                }
            }
        }
        lastSample = (clampedWatts, timestamp)
        persistIfDue(at: timestamp)
    }

    func resetSession() {
        lastSample = nil
        sessionWh = 0
        flushPersistence(at: CFAbsoluteTimeGetCurrent())
    }

    private func rolloverIfNeeded(at timestamp: CFAbsoluteTime) {
        let day = Self.dayString(for: dateProvider())
        guard day != currentDayKey else { return }
        currentDayKey = day
        todayWh = 0
        lastPersistedWh = 0
        lastSample = nil
        flushPersistence(at: timestamp)
    }

    private func persistIfDue(at timestamp: CFAbsoluteTime) {
        guard writableDefaults != nil else { return }
        if (timestamp - lastPersistedTime >= 20.0) || (todayWh - lastPersistedWh >= 0.05) {
            flushPersistence(at: timestamp)
        }
    }

    private func flushPersistence(at timestamp: CFAbsoluteTime) {
        guard let writableDefaults else { return }
        writableDefaults.set(currentDayKey, forKey: Self.dateKey)
        writableDefaults.set(todayWh, forKey: Self.todayWhKey)
        lastPersistedTime = timestamp
        lastPersistedWh = todayWh
    }

    private static func dayString(for date: Date) -> String {
        let components = Calendar.current.dateComponents([.year, .month, .day], from: date)
        let y = components.year ?? 1970
        let m = components.month ?? 1
        let d = components.day ?? 1
        return String(format: "%04d-%02d-%02d", y, m, d)
    }
}

final class SystemMonitorSampler {
    private var previousCPUTicks: (user: UInt32, system: UInt32, idle: UInt32, nice: UInt32)?
    private var previousNetCounters: (rx: UInt64, tx: UInt64, timestamp: CFAbsoluteTime, iface: String?)?
    private let ioReportReader = IOReportPowerReader()
    private let energyTracker: DailyEnergyTracker
    private(set) var history = SystemMonitorReadings.History()

    init(energyTracker: DailyEnergyTracker = DailyEnergyTracker(defaults: nil, persist: false)) {
        self.energyTracker = energyTracker
    }

    func reset() {
        previousCPUTicks = nil
        previousNetCounters = nil
        ioReportReader.reset()
        energyTracker.resetSession()
        history = SystemMonitorReadings.History()
    }

    func sample(modules: Set<SystemMonitorModule>, comparisonTimeZoneID: String = "UTC") -> (snapshot: SystemMonitorReadings.Snapshot, history: SystemMonitorReadings.History) {
        var needsWarmup = false

        var cpu: SystemMonitorReadings.CPUUsage?
        if modules.contains(.cpu) {
            let result = readCPU()
            cpu = result.usage
            if result.needsWarmup { needsWarmup = true }
            if let cpu {
                history.append(cpu.totalFraction, to: \.cpu)
            }
        } else {
            previousCPUTicks = nil
        }

        let gpu: SystemMonitorReadings.GPUUsage? = modules.contains(.gpu) ? Self.readGPU() : nil
        if let gpu {
            history.append(gpu.utilizationFraction, to: \.gpu)
        }

        let memory: SystemMonitorReadings.Usage? = modules.contains(.memory) ? Self.readMemory() : nil
        if let memory {
            history.append(memory.fractionUsed, to: \.memory)
        }

        let storage: SystemMonitorReadings.Usage? = modules.contains(.storage) ? Self.readStorage() : nil

        var network: SystemMonitorReadings.NetworkThroughput?
        if modules.contains(.network) {
            let result = readNetwork()
            network = result.throughput
            if result.needsWarmup { needsWarmup = true }
            if let network {
                history.append(network.downloadBytesPerSecond, to: \.networkDownload)
                history.append(network.uploadBytesPerSecond, to: \.networkUpload)
            }
        } else {
            previousNetCounters = nil
        }

        var smartBatteryPower: SmartBatteryReader.PowerMetrics?
        if modules.contains(.power) || modules.contains(.battery) {
            smartBatteryPower = SmartBatteryReader.readPower()
        }

        var power: SystemMonitorReadings.PowerUsage?
        if modules.contains(.power) {
            let result = readPower(smartBattery: smartBatteryPower)
            power = result.usage
            if result.needsWarmup { needsWarmup = true }
            if let primaryWatts = power?.primaryWatts {
                history.append(primaryWatts, to: \.powerWatts)
            }
        } else {
            ioReportReader.reset()
        }

        let fansAndSensors: SystemMonitorReadings.FansAndSensors? = modules.contains(.fansAndSensors)
            ? AppleSMCReader.sampleFansAndSensors()
            : nil

        let battery: SystemMonitorReadings.BatteryState? = modules.contains(.battery)
            ? Self.readBattery(smartBattery: smartBatteryPower)
            : nil

        let bluetooth: SystemMonitorReadings.BluetoothState? = modules.contains(.bluetooth)
            ? BluetoothDeviceReader.sample()
            : nil

        let timeZones: SystemMonitorReadings.TimeZoneClocks? = modules.contains(.timeZones)
            ? TimeZoneClockReader.sample(comparisonTimeZoneID: comparisonTimeZoneID)
            : nil

        let snapshot = SystemMonitorReadings.Snapshot(
            cpu: cpu,
            gpu: gpu,
            memory: memory,
            storage: storage,
            network: network,
            power: power,
            fansAndSensors: fansAndSensors,
            battery: battery,
            bluetooth: bluetooth,
            timeZones: timeZones,
            needsWarmup: needsWarmup
        )
        return (snapshot, history)
    }

    private func readPower(smartBattery: SmartBatteryReader.PowerMetrics?) -> (usage: SystemMonitorReadings.PowerUsage?, needsWarmup: Bool) {
        let smcPower = AppleSMCReader.readPower()
        let ioReport = ioReportReader.sample()
        let now = CFAbsoluteTimeGetCurrent()

        let batteryWatts = smartBattery?.batteryWatts ?? smcPower.batteryRail
        let adapterInputWatts = smcPower.dcInput
        let cpuWatts = smcPower.cpu ?? ioReport.cpuWatts
        let gpuWatts = smcPower.gpu ?? ioReport.gpuWatts
        let aneWatts = ioReport.aneWatts

        let packageSum: Double? = {
            let parts = [cpuWatts, gpuWatts, aneWatts, ioReport.dramWatts].compactMap { $0 }
            guard !parts.isEmpty else { return nil }
            let total = parts.reduce(0, +)
            return total > 0.01 ? total : nil
        }()

        let chosenWatts: Double?
        let sourceKind: SystemMonitorReadings.PowerSourceKind
        if let sys = smcPower.systemTotal {
            chosenWatts = sys
            sourceKind = .systemTotal
        } else if let dc = adapterInputWatts {
            chosenWatts = dc
            sourceKind = .dcInput
        } else if let bat = batteryWatts, bat < -0.05 {
            chosenWatts = abs(bat)
            sourceKind = .batteryDischarge
        } else if let pkg = packageSum {
            chosenWatts = pkg
            sourceKind = .socPackage
        } else {
            chosenWatts = nil
            sourceKind = .socPackage
        }

        if let chosenWatts {
            energyTracker.record(watts: chosenWatts, at: now)
        }

        let hasAnyReading = chosenWatts != nil || cpuWatts != nil || gpuWatts != nil || batteryWatts != nil || adapterInputWatts != nil
        if !hasAnyReading {
            return (nil, ioReport.needsWarmup)
        }

        let usage = SystemMonitorReadings.PowerUsage(
            systemWatts: smcPower.systemTotal ?? chosenWatts,
            cpuWatts: cpuWatts,
            gpuWatts: gpuWatts,
            aneWatts: aneWatts,
            adapterInputWatts: adapterInputWatts,
            adapterRatedWatts: smartBattery?.adapterRatedWatts,
            batteryPowerWatts: batteryWatts,
            todayWh: energyTracker.todayWh,
            sessionWh: energyTracker.sessionWh,
            sourceKind: sourceKind
        )
        return (usage, ioReport.needsWarmup)
    }

    private func readCPU() -> (usage: SystemMonitorReadings.CPUUsage?, needsWarmup: Bool) {
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }

        var info = host_cpu_load_info_data_t()
        let capacity = MemoryLayout<host_cpu_load_info_data_t>.stride / MemoryLayout<integer_t>.stride
        var count = mach_msg_type_number_t(capacity)
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: capacity) {
                host_statistics(host, HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return (nil, false) }

        let user = info.cpu_ticks.0
        let system = info.cpu_ticks.1
        let idle = info.cpu_ticks.2
        let nice = info.cpu_ticks.3
        let current = (user: user, system: system, idle: idle, nice: nice)

        defer { previousCPUTicks = current }
        guard let previous = previousCPUTicks else {
            return (nil, true)
        }

        let dUser = Double(user &- previous.user)
        let dSystem = Double(system &- previous.system)
        let dIdle = Double(idle &- previous.idle)
        let dNice = Double(nice &- previous.nice)
        let total = dUser + dSystem + dIdle + dNice
        guard total > 0 else {
            return (SystemMonitorReadings.CPUUsage(totalFraction: 0, userFraction: 0, systemFraction: 0), false)
        }
        let userFrac = min(1, max(0, (dUser + dNice) / total))
        let sysFrac = min(1, max(0, dSystem / total))
        let totalFrac = min(1, max(0, userFrac + sysFrac))
        return (SystemMonitorReadings.CPUUsage(totalFraction: totalFrac, userFraction: userFrac, systemFraction: sysFrac), false)
    }

    private static func readGPU() -> SystemMonitorReadings.GPUUsage? {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOAccelerator"), &iterator) == KERN_SUCCESS else {
            return nil
        }
        defer { IOObjectRelease(iterator) }

        var bestUtil: Double?
        var bestTiler: Double?

        while true {
            let service = IOIteratorNext(iterator)
            if service == 0 { break }
            defer { IOObjectRelease(service) }

            var unmanagedProps: Unmanaged<CFMutableDictionary>?
            guard IORegistryEntryCreateCFProperties(service, &unmanagedProps, kCFAllocatorDefault, 0) == KERN_SUCCESS,
                  let dict = unmanagedProps?.takeRetainedValue() as? [String: Any],
                  let perf = dict["PerformanceStatistics"] as? [String: Any] else { continue }

            let deviceUtil = numericPercent(perf["Device Utilization %"])
                ?? numericPercent(perf["Renderer Utilization %"])
                ?? numericPercent(perf["GPU Activity(%)"])
            if let deviceUtil {
                if let current = bestUtil {
                    bestUtil = max(current, deviceUtil)
                } else {
                    bestUtil = deviceUtil
                }
            }
            if let tiler = numericPercent(perf["Tiler Utilization %"]) {
                bestTiler = bestTiler.map { max($0, tiler) } ?? tiler
            }
        }

        guard let util = bestUtil else { return nil }
        return SystemMonitorReadings.GPUUsage(
            utilizationFraction: min(1, max(0, util / 100.0)),
            tilerFraction: bestTiler.map { min(1, max(0, $0 / 100.0)) }
        )
    }

    private static func numericPercent(_ value: Any?) -> Double? {
        if let number = value as? NSNumber { return number.doubleValue }
        if let intVal = value as? Int { return Double(intVal) }
        if let dblVal = value as? Double { return dblVal }
        return nil
    }

    private static func readMemory() -> SystemMonitorReadings.Usage? {
        let totalBytes = ProcessInfo.processInfo.physicalMemory
        guard totalBytes > 0 else { return nil }

        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_, host) }

        var stats = vm_statistics64_data_t()
        let capacity = MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride
        var count = mach_msg_type_number_t(capacity)
        let result = withUnsafeMutablePointer(to: &stats) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: capacity) {
                host_statistics64(host, HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }

        let pageSize = UInt64(vm_kernel_page_size)
        // Count anonymous, wired and physically compressed pages, excluding reclaimable pages.
        let residentPages = Int64(stats.internal_page_count) + Int64(stats.wire_count) +
            Int64(stats.compressor_page_count)
        let usedPages = UInt64(max(0, residentPages - Int64(stats.purgeable_count)))
        let usedBytes = min(totalBytes, usedPages * pageSize)
        let compressedBytes = UInt64(stats.compressor_page_count) * pageSize
        let wiredBytes = UInt64(stats.wire_count) * pageSize
        return SystemMonitorReadings.Usage(
            usedBytes: usedBytes,
            totalBytes: totalBytes,
            compressedBytes: compressedBytes,
            wiredBytes: wiredBytes
        )
    }

    private static func readStorage() -> SystemMonitorReadings.Usage? {
        let startupVolume = URL(fileURLWithPath: "/", isDirectory: true)
        guard let values = try? startupVolume.resourceValues(forKeys: [
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeAvailableCapacityKey
        ]),
            let totalBytes = values.volumeTotalCapacity, totalBytes > 0 else { return nil }

        let available64: Int64
        if let important = values.volumeAvailableCapacityForImportantUsage, important >= 0 {
            available64 = important
        } else if let standard = values.volumeAvailableCapacity, standard >= 0 {
            available64 = Int64(standard)
        } else {
            return nil
        }
        let totalU64 = UInt64(totalBytes)
        let availableU64 = min(totalU64, UInt64(max(0, available64)))
        return SystemMonitorReadings.Usage(usedBytes: totalU64 - availableU64, totalBytes: totalU64)
    }

    private func readNetwork() -> (throughput: SystemMonitorReadings.NetworkThroughput?, needsWarmup: Bool) {
        var addrList: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&addrList) == 0, let firstAddr = addrList else { return (nil, false) }
        defer { freeifaddrs(firstAddr) }

        var physicalRx: UInt64 = 0
        var physicalTx: UInt64 = 0
        var physicalActiveName: String?
        var physicalTopBytes: UInt64 = 0
        var foundPhysical = false

        var fallbackRx: UInt64 = 0
        var fallbackTx: UInt64 = 0
        var fallbackName: String?

        var cursor: UnsafeMutablePointer<ifaddrs>? = firstAddr
        while let current = cursor {
            defer { cursor = current.pointee.ifa_next }
            guard let sa = current.pointee.ifa_addr,
                  let dataPtr = current.pointee.ifa_data,
                  sa.pointee.sa_family == UInt8(AF_LINK) else { continue }

            let flags = Int32(current.pointee.ifa_flags)
            guard (flags & IFF_UP) != 0,
                  (flags & IFF_RUNNING) != 0,
                  (flags & IFF_LOOPBACK) == 0 else { continue }

            let name = String(cString: current.pointee.ifa_name)
            if name.hasPrefix("awdl") || name.hasPrefix("llw") || name.hasPrefix("anpi")
                || name.hasPrefix("ap") || name.hasPrefix("utun") || name.hasPrefix("bridge")
                || name.hasPrefix("gif") || name.hasPrefix("stf") {
                continue
            }

            let ifData = dataPtr.assumingMemoryBound(to: if_data.self).pointee
            let rx = UInt64(ifData.ifi_ibytes)
            let tx = UInt64(ifData.ifi_obytes)

            if name.hasPrefix("en") || name.hasPrefix("pdp_ip") {
                foundPhysical = true
                physicalRx &+= rx
                physicalTx &+= tx
                let combined = rx &+ tx
                if combined >= physicalTopBytes {
                    physicalTopBytes = combined
                    physicalActiveName = name
                }
            } else {
                fallbackRx &+= rx
                fallbackTx &+= tx
                if fallbackName == nil { fallbackName = name }
            }
        }

        let rxTotal = foundPhysical ? physicalRx : fallbackRx
        let txTotal = foundPhysical ? physicalTx : fallbackTx
        let ifaceName = foundPhysical ? physicalActiveName : fallbackName
        let now = CFAbsoluteTimeGetCurrent()

        defer { previousNetCounters = (rxTotal, txTotal, now, ifaceName) }
        guard let prev = previousNetCounters else {
            return (nil, true)
        }

        let elapsed = max(now - prev.timestamp, 0.1)
        let dRx = rxTotal >= prev.rx ? Double(rxTotal - prev.rx) : 0
        let dTx = txTotal >= prev.tx ? Double(txTotal - prev.tx) : 0
        return (
            SystemMonitorReadings.NetworkThroughput(
                downloadBytesPerSecond: dRx / elapsed,
                uploadBytesPerSecond: dTx / elapsed,
                interfaceName: ifaceName
            ),
            false
        )
    }

    private static func readBattery(smartBattery: SmartBatteryReader.PowerMetrics?) -> SystemMonitorReadings.BatteryState {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] else {
            return .unavailable
        }
        guard !list.isEmpty else { return .noBattery }

        for source in list {
            guard let desc = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any] else {
                continue
            }
            if let type = desc[kIOPSTypeKey] as? String, type == kIOPSInternalBatteryType || desc[kIOPSCurrentCapacityKey] != nil {
                let current = (desc[kIOPSCurrentCapacityKey] as? NSNumber)?.intValue ?? 0
                let maxCap = max(1, (desc[kIOPSMaxCapacityKey] as? NSNumber)?.intValue ?? 100)
                let percentage = min(100, max(0, Int((Double(current) / Double(maxCap) * 100.0).rounded())))
                let isCharging = (desc[kIOPSIsChargingKey] as? Bool) ?? false
                let powerState = desc[kIOPSPowerSourceStateKey] as? String
                let isOnAC = powerState == kIOPSACPowerValue
                let timeToEmpty = (desc[kIOPSTimeToEmptyKey] as? NSNumber)?.intValue
                let timeToFull = (desc[kIOPSTimeToFullChargeKey] as? NSNumber)?.intValue
                let minutes: Int?
                if isCharging, let timeToFull, timeToFull > 0 {
                    minutes = timeToFull
                } else if !isOnAC, let timeToEmpty, timeToEmpty > 0 {
                    minutes = timeToEmpty
                } else {
                    minutes = nil
                }
                return .present(SystemMonitorReadings.BatteryInfo(
                    percentage: percentage,
                    isCharging: isCharging,
                    isOnAC: isOnAC,
                    minutesRemaining: minutes,
                    watts: smartBattery?.batteryWatts,
                    adapterRatedWatts: smartBattery?.adapterRatedWatts
                ))
            }
        }
        return .noBattery
    }
}

private enum SmartBatteryReader {
    struct PowerMetrics {
        let batteryWatts: Double?
        let adapterRatedWatts: Int?
    }

    static func readPower() -> PowerMetrics? {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }

        var unmanagedProps: Unmanaged<CFMutableDictionary>?
        guard IORegistryEntryCreateCFProperties(service, &unmanagedProps, kCFAllocatorDefault, 0) == KERN_SUCCESS,
              let props = unmanagedProps?.takeRetainedValue() as? [String: Any] else {
            return nil
        }

        var batteryWatts: Double?
        if let voltageMV = (props["Voltage"] as? NSNumber)?.doubleValue,
           voltageMV > 0,
           let amperageMA = SystemMonitorReadings.decodeSignedMilliAmps(props["InstantAmperage"] ?? props["Amperage"]) {
            let watts = (voltageMV / 1000.0) * (Double(amperageMA) / 1000.0)
            if watts.isFinite, abs(watts) <= 300 {
                batteryWatts = watts
            }
        }

        let adapterRatedWatts: Int? = (props["AdapterDetails"] as? [String: Any])?["Watts"] as? Int
        return PowerMetrics(batteryWatts: batteryWatts, adapterRatedWatts: adapterRatedWatts)
    }
}

private final class IOReportPowerReader {
    struct SampleResult {
        let cpuWatts: Double?
        let gpuWatts: Double?
        let aneWatts: Double?
        let dramWatts: Double?
        let needsWarmup: Bool
    }

    private typealias CopyChannelsFn = @convention(c) (CFString?, CFString?, UInt64, UInt64, UInt64) -> Unmanaged<CFDictionary>?
    private typealias CreateSubFn = @convention(c) (UnsafeMutableRawPointer?, CFMutableDictionary?, UnsafeMutablePointer<Unmanaged<CFMutableDictionary>?>?, UInt64, CFTypeRef?) -> OpaquePointer?
    private typealias CreateSamplesFn = @convention(c) (OpaquePointer?, CFMutableDictionary?, CFTypeRef?) -> Unmanaged<CFDictionary>?
    private typealias CreateDeltaFn = @convention(c) (CFDictionary, CFDictionary, CFTypeRef?) -> Unmanaged<CFDictionary>?
    private typealias GetNameFn = @convention(c) (CFDictionary) -> Unmanaged<CFString>?
    private typealias GetUnitFn = @convention(c) (CFDictionary) -> Unmanaged<CFString>?
    private typealias GetIntValFn = @convention(c) (CFDictionary, Int32) -> Int64
    private typealias IterateFn = @convention(c) (CFDictionary, @convention(block) (CFDictionary) -> Int32) -> Void

    private struct Symbols {
        let copyChannels: CopyChannelsFn
        let createSubscription: CreateSubFn
        let createSamples: CreateSamplesFn
        let createDelta: CreateDeltaFn
        let getName: GetNameFn
        let getUnit: GetUnitFn
        let getIntValue: GetIntValFn
        let iterate: IterateFn
    }

    private static let symbols: Symbols? = {
        guard let handle = dlopen("/usr/lib/libIOReport.dylib", RTLD_LAZY) else { return nil }
        guard let pCopy = dlsym(handle, "IOReportCopyChannelsInGroup"),
              let pSub = dlsym(handle, "IOReportCreateSubscription"),
              let pSamples = dlsym(handle, "IOReportCreateSamples"),
              let pDelta = dlsym(handle, "IOReportCreateSamplesDelta"),
              let pName = dlsym(handle, "IOReportChannelGetChannelName"),
              let pUnit = dlsym(handle, "IOReportChannelGetUnitLabel"),
              let pInt = dlsym(handle, "IOReportSimpleGetIntegerValue"),
              let pIter = dlsym(handle, "IOReportIterate") else { return nil }
        return Symbols(
            copyChannels: unsafeBitCast(pCopy, to: CopyChannelsFn.self),
            createSubscription: unsafeBitCast(pSub, to: CreateSubFn.self),
            createSamples: unsafeBitCast(pSamples, to: CreateSamplesFn.self),
            createDelta: unsafeBitCast(pDelta, to: CreateDeltaFn.self),
            getName: unsafeBitCast(pName, to: GetNameFn.self),
            getUnit: unsafeBitCast(pUnit, to: GetUnitFn.self),
            getIntValue: unsafeBitCast(pInt, to: GetIntValFn.self),
            iterate: unsafeBitCast(pIter, to: IterateFn.self)
        )
    }()

    private var subscription: OpaquePointer?
    private var subscribedChannels: CFMutableDictionary?
    private var previousSample: CFDictionary?
    private var previousTimestamp: CFAbsoluteTime = 0
    private var setupAttempted = false

    func reset() {
        previousSample = nil
        previousTimestamp = 0
    }

    func sample() -> SampleResult {
        guard let sym = Self.symbols else {
            return SampleResult(cpuWatts: nil, gpuWatts: nil, aneWatts: nil, dramWatts: nil, needsWarmup: false)
        }
        if subscription == nil && !setupAttempted {
            setupAttempted = true
            if let ch = sym.copyChannels("Energy Model" as CFString, nil, 0, 0, 0)?.takeRetainedValue(),
               let mutableCh = CFDictionaryCreateMutableCopy(kCFAllocatorDefault, 0, ch) {
                var subOut: Unmanaged<CFMutableDictionary>?
                if let sub = sym.createSubscription(nil, mutableCh, &subOut, 0, nil),
                   let subDict = subOut?.takeRetainedValue() {
                    self.subscription = sub
                    self.subscribedChannels = subDict
                }
            }
        }
        guard let subscription, let subscribedChannels,
              let currentSample = sym.createSamples(subscription, subscribedChannels, nil)?.takeRetainedValue() else {
            return SampleResult(cpuWatts: nil, gpuWatts: nil, aneWatts: nil, dramWatts: nil, needsWarmup: false)
        }

        let now = CFAbsoluteTimeGetCurrent()
        defer {
            previousSample = currentSample
            previousTimestamp = now
        }

        guard let prevSample = previousSample else {
            return SampleResult(cpuWatts: nil, gpuWatts: nil, aneWatts: nil, dramWatts: nil, needsWarmup: true)
        }

        let elapsed = max(now - previousTimestamp, 0.1)
        guard let delta = sym.createDelta(prevSample, currentSample, nil)?.takeRetainedValue() else {
            return SampleResult(cpuWatts: nil, gpuWatts: nil, aneWatts: nil, dramWatts: nil, needsWarmup: false)
        }

        var cpuSum = 0.0
        var hasCPU = false
        var gpuSum = 0.0
        var hasGPU = false
        var aneSum = 0.0
        var hasANE = false
        var dramSum = 0.0
        var hasDRAM = false

        sym.iterate(delta) { item in
            let name = (sym.getName(item)?.takeUnretainedValue() as String? ?? "").uppercased()
            let unit = sym.getUnit(item)?.takeUnretainedValue() as String? ?? ""
            let raw = sym.getIntValue(item, 0)
            guard let watts = SystemMonitorReadings.energyToWatts(rawValue: raw, unit: unit, elapsedSeconds: elapsed) else {
                return 0
            }
            if name.contains("CPU ENERGY") || name == "CPU" || name.hasSuffix("CPU") {
                cpuSum += watts
                hasCPU = true
            } else if name.contains("GPU ENERGY") || name == "GPU" || name.hasSuffix("GPU") {
                gpuSum += watts
                hasGPU = true
            } else if name.contains("ANE") {
                aneSum += watts
                hasANE = true
            } else if name.contains("DRAM") {
                dramSum += watts
                hasDRAM = true
            }
            return 0
        }

        return SampleResult(
            cpuWatts: hasCPU ? cpuSum : nil,
            gpuWatts: hasGPU ? gpuSum : nil,
            aneWatts: hasANE ? aneSum : nil,
            dramWatts: hasDRAM ? dramSum : nil,
            needsWarmup: false
        )
    }
}

private enum AppleSMCReader {
    private enum ReadCommand: UInt8 {
        case value = 5
        case keyInfo = 9
    }

    struct SMCPowerSnapshot {
        let systemTotal: Double?
        let dcInput: Double?
        let batteryRail: Double?
        let cpu: Double?
        let gpu: Double?
    }

    private static let callSelector: UInt32 = 2
    private static let temperatureKeys = ["Tp09", "Tp01", "Tp05", "Tp0D", "Tp0H", "TC0P", "TC0D", "TC0E", "TC0F"]

    // The AppleSMC user client takes an 80-byte packet. Only the read operations
    // and fields needed for fan RPM, temperature sensors, and power rails are implemented here.
    // Protocol reference: https://github.com/exelban/stats/blob/d57b39db7720ddf5cb1a9f25638d008e742faffb/SMC/smc.swift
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

        init(key: UInt32, command: ReadCommand, size: UInt32 = 0) {
            set(key, at: Self.key)
            set(size, at: Self.dataSize)
            bytes[Self.command] = command.rawValue
        }

        var succeeded: Bool { bytes[Self.result] == 0 }
        var dataSize: UInt32 { readUInt32(at: Self.dataSize) }
        var dataType: UInt32 { readUInt32(at: Self.dataType) }

        func number(type: UInt32, size: UInt32) -> Double? {
            let start = Self.value
            switch (type, size) {
            case (0x75693820, 1): // ui8
                return Double(bytes[start])
            case (0x75693136, 2): // ui16
                return Double(twoByteValue(at: start))
            case (0x66706532, 2): // fpe2, 14.2 unsigned fixed point
                return Double(twoByteValue(at: start)) / 4.0
            case (0x66703838, 2): // fp88, 8.8 unsigned fixed point
                return Double(twoByteValue(at: start)) / 256.0
            case (0x73703738, 2): // sp78, signed 8.8 fixed point
                return Double(Int16(bitPattern: twoByteValue(at: start))) / 256.0
            case (0x666c7420, 4): // flt, little-endian IEEE float
                return Double(Float(bitPattern: readUInt32(at: start)))
            default:
                return nil
            }
        }

        private func twoByteValue(at offset: Int) -> UInt16 {
            UInt16(bytes[offset]) << 8 | UInt16(bytes[offset + 1])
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

    static func sampleFansAndSensors() -> SystemMonitorReadings.FansAndSensors {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"))
        guard service != 0 else { return SystemMonitorReadings.FansAndSensors(fans: .unavailable, cpuTemperatureCelsius: nil) }
        defer { IOObjectRelease(service) }

        var connection: io_connect_t = 0
        guard IOServiceOpen(service, mach_task_self_, 0, &connection) == KERN_SUCCESS else {
            return SystemMonitorReadings.FansAndSensors(fans: .unavailable, cpuTemperatureCelsius: nil)
        }
        defer { IOServiceClose(connection) }

        let fans: SystemMonitorReadings.Fans
        if let number = read("FNum", connection: connection), let count = Int(exactly: number),
           (0...10).contains(count) {
            if count == 0 {
                fans = .fanless
            } else {
                let readings: [SystemMonitorReadings.FanReading] = (0..<count).map { index in
                    let actual = read("F\(index)Ac", connection: connection).flatMap { $0 >= 0 ? Int(exactly: $0.rounded()) : nil }
                    let minRPM = read("F\(index)Mn", connection: connection).flatMap { $0 >= 0 ? Int(exactly: $0.rounded()) : nil }
                    let maxRPM = read("F\(index)Mx", connection: connection).flatMap { $0 > 0 ? Int(exactly: $0.rounded()) : nil }
                    return SystemMonitorReadings.FanReading(actualRPM: actual, minRPM: minRPM, maxRPM: maxRPM)
                }
                fans = readings.contains(where: { $0.actualRPM != nil }) ? .speeds(readings) : .unavailable
            }
        } else {
            fans = .unavailable
        }

        var tempSamples: [Double] = []
        for key in temperatureKeys {
            if let temp = read(key, connection: connection), (15.0...115.0).contains(temp) {
                tempSamples.append(temp)
            }
        }
        let averageTemp = tempSamples.isEmpty ? nil : tempSamples.reduce(0, +) / Double(tempSamples.count)
        return SystemMonitorReadings.FansAndSensors(fans: fans, cpuTemperatureCelsius: averageTemp)
    }

    static func readPower() -> SMCPowerSnapshot {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"))
        guard service != 0 else {
            return SMCPowerSnapshot(systemTotal: nil, dcInput: nil, batteryRail: nil, cpu: nil, gpu: nil)
        }
        defer { IOObjectRelease(service) }

        var connection: io_connect_t = 0
        guard IOServiceOpen(service, mach_task_self_, 0, &connection) == KERN_SUCCESS else {
            return SMCPowerSnapshot(systemTotal: nil, dcInput: nil, batteryRail: nil, cpu: nil, gpu: nil)
        }
        defer { IOServiceClose(connection) }

        func readPositiveWatts(_ keys: [String]) -> Double? {
            for key in keys {
                if let val = read(key, connection: connection), val.isFinite, (0.05...600.0).contains(val) {
                    return val
                }
            }
            return nil
        }

        func readSignedWatts(_ keys: [String]) -> Double? {
            for key in keys {
                if let val = read(key, connection: connection), val.isFinite, abs(val) > 0.05, abs(val) <= 600.0 {
                    return val
                }
            }
            return nil
        }

        return SMCPowerSnapshot(
            systemTotal: readPositiveWatts(["PSTR"]),
            dcInput: readPositiveWatts(["PDTR"]),
            batteryRail: readSignedWatts(["PB0R", "PPBR"]),
            cpu: readPositiveWatts(["PCPC", "PC0C", "PC0R"]),
            gpu: readPositiveWatts(["PCPG", "PG0R"])
        )
    }

    private static func read(_ key: String, connection: io_connect_t) -> Double? {
        let id = key.utf8.reduce(UInt32(0)) { ($0 << 8) | UInt32($1) }
        guard let info = call(Packet(key: id, command: .keyInfo), connection: connection),
              (1...4).contains(info.dataSize),
              let value = call(Packet(key: id, command: .value, size: info.dataSize), connection: connection) else { return nil }
        return value.number(type: info.dataType, size: info.dataSize)
    }

    private static func call(_ input: Packet, connection: io_connect_t) -> Packet? {
        var output = Packet()
        var outputSize = Packet.size
        let result = input.bytes.withUnsafeBytes { inputBytes in
            output.bytes.withUnsafeMutableBytes { outputBytes in
                IOConnectCallStructMethod(connection, callSelector, inputBytes.baseAddress, inputBytes.count,
                                          outputBytes.baseAddress, &outputSize)
            }
        }
        guard result == KERN_SUCCESS, outputSize == Packet.size, output.succeeded else { return nil }
        return output
    }
}

private enum BluetoothDeviceReader {
    static func sample() -> SystemMonitorReadings.BluetoothState {
        guard IOBluetoothHostController.default() != nil,
              let devices = IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice] else {
            return .unavailable
        }
        let connectedNames = devices
            .filter { $0.isConnected() }
            .compactMap { device -> String? in
                let name = device.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                if !name.isEmpty { return name }
                return device.addressString
            }
        return .connected(connectedNames)
    }
}

private enum TimeZoneClockReader {
    static func sample(comparisonTimeZoneID: String) -> SystemMonitorReadings.TimeZoneClocks {
        let now = Date()
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "HH:mm"
        formatter.timeZone = .current
        let localTime = formatter.string(from: now)

        let zone = TimeZone(identifier: comparisonTimeZoneID) ?? TimeZone(secondsFromGMT: 0)!
        formatter.timeZone = zone
        let comparisonTime = formatter.string(from: now)
        let comparisonName = zone.identifier == "UTC"
            ? "UTC"
            : (zone.identifier.split(separator: "/").last.map { String($0).replacingOccurrences(of: "_", with: " ") } ?? zone.identifier)
        return SystemMonitorReadings.TimeZoneClocks(
            localTime: localTime,
            comparisonName: comparisonName,
            comparisonTime: comparisonTime
        )
    }
}

enum SystemMonitorFormatter {
    static func formatBytes(_ bytes: UInt64, style: ByteCountFormatter.CountStyle) -> String {
        ByteCountFormatter.string(fromByteCount: Int64(clamping: bytes), countStyle: style)
    }

    static func formatMemory(used: UInt64, total: UInt64) -> String {
        let usedGB = Double(used) / 1_073_741_824.0
        let totalGB = Double(total) / 1_073_741_824.0
        if totalGB >= 10 {
            return String(format: "%.1f / %.0f GB", usedGB, totalGB)
        }
        return String(format: "%.1f / %.1f GB", usedGB, totalGB)
    }

    static func formatStorageAvailable(_ bytes: UInt64) -> String {
        "\(formatBytes(bytes, style: .file)) 可用"
    }

    static func formatStorageTotal(_ bytes: UInt64) -> String {
        "总 \(formatBytes(bytes, style: .file))"
    }

    static func formatRate(_ bytesPerSec: Double, compact: Bool = false) -> String {
        let clamped = max(0, bytesPerSec)
        if clamped < 1024 {
            return "\(Int(clamped.rounded())) B/s"
        }
        let kb = clamped / 1024.0
        if kb < 1024 {
            return kb >= 100 ? String(format: "%.0f KB/s", kb) : String(format: "%.1f KB/s", kb)
        }
        let mb = kb / 1024.0
        if mb < 1024 {
            return mb >= 100 ? String(format: "%.0f MB/s", mb) : String(format: "%.1f MB/s", mb)
        }
        let gb = mb / 1024.0
        return String(format: "%.2f GB/s", gb)
    }

    static func formatWatts(_ watts: Double, signed: Bool = false) -> String {
        let absVal = abs(watts)
        let prefix = signed ? (watts >= 0 ? "+" : "-") : ""
        if absVal >= 100 {
            return String(format: "%@%.0f W", prefix, absVal)
        }
        return String(format: "%@%.1f W", prefix, absVal)
    }

    static func formatEnergyShort(_ wh: Double) -> String {
        let clamped = max(0, wh)
        if clamped >= 100 {
            return String(format: "%.2f 度", clamped / 1000.0)
        }
        return String(format: "%.1f Wh", clamped)
    }

    static func formatEnergyKWh(_ wh: Double) -> String {
        let kwh = max(0, wh) / 1000.0
        if kwh < 1.0 {
            return String(format: "%.3f 度", kwh)
        }
        return String(format: "%.2f 度", kwh)
    }

    static func formatRPM(_ readings: [SystemMonitorReadings.FanReading]) -> String {
        readings.map { $0.actualRPM.map(Self.formatInteger) ?? "—" }.joined(separator: " / ") + " RPM"
    }

    static func formatTemperature(_ celsius: Double) -> String {
        String(format: "%.0f°C", celsius.rounded())
    }

    static func formatBattery(_ state: SystemMonitorReadings.BatteryState) -> (primary: String, badge: String) {
        switch state {
        case .present(let info):
            let primary = "\(info.percentage)%"
            let wattText = info.watts.flatMap { abs($0) >= 0.3 ? formatWatts($0, signed: true).replacingOccurrences(of: " ", with: "") : nil }
            if info.isCharging {
                if let wattText {
                    return (primary, "充电中 · \(wattText)")
                }
                if let mins = info.minutesRemaining {
                    return (primary, "充电中 · \(formatDuration(mins))")
                }
                return (primary, "充电中")
            }
            if info.isOnAC {
                if let rated = info.adapterRatedWatts {
                    return (primary, "已接 \(rated)W 电源")
                }
                return (primary, "已接电源")
            }
            if let wattText {
                return (primary, "放电 \(wattText)")
            }
            if let mins = info.minutesRemaining {
                return (primary, "剩余 \(formatDuration(mins))")
            }
            return (primary, "使用电池")
        case .noBattery:
            return ("外接电源", "无电池")
        case .unavailable:
            return ("不可用", "—")
        }
    }

    static func menuBarSummary(modules: Set<SystemMonitorModule>, snapshot: SystemMonitorReadings.Snapshot?) -> String {
        guard !modules.isEmpty else { return "" }
        guard let snapshot else { return "—" }
        var parts: [String] = []
        if modules.contains(.cpu), let cpu = snapshot.cpu {
            parts.append("CPU \(Int((cpu.totalFraction * 100).rounded()))%")
        }
        if modules.contains(.gpu), let gpu = snapshot.gpu {
            parts.append("GPU \(Int((gpu.utilizationFraction * 100).rounded()))%")
        }
        if modules.contains(.memory), let memory = snapshot.memory {
            parts.append("内存 \(Int((memory.fractionUsed * 100).rounded()))%")
        }
        if modules.contains(.storage), let storage = snapshot.storage {
            parts.append("余 \(formatBytes(storage.availableBytes, style: .file))")
        }
        if modules.contains(.network), let net = snapshot.network {
            parts.append("↓\(formatRate(net.downloadBytesPerSecond, compact: true))")
        }
        if modules.contains(.power), let power = snapshot.power, let watts = power.primaryWatts {
            parts.append(formatWatts(watts).replacingOccurrences(of: " ", with: ""))
        }
        if modules.contains(.fansAndSensors), let sensors = snapshot.fansAndSensors {
            if case let .speeds(speeds) = sensors.fans,
               let fastest = speeds.compactMap(\.actualRPM).max() {
                parts.append("\(formatInteger(fastest)) RPM")
            } else if let temp = sensors.cpuTemperatureCelsius {
                parts.append(formatTemperature(temp))
            }
        }
        if modules.contains(.battery), case let .present(battery)? = snapshot.battery {
            parts.append("\(battery.percentage)%")
        }
        if modules.contains(.bluetooth), case let .connected(names)? = snapshot.bluetooth {
            parts.append("蓝牙 \(names.count)")
        }
        if modules.contains(.timeZones), let timeZones = snapshot.timeZones {
            parts.append("\(timeZones.comparisonName) \(timeZones.comparisonTime)")
        }
        return parts.isEmpty ? "—" : parts.joined(separator: " · ")
    }

    static func formatInteger(_ value: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = ","
        return formatter.string(from: NSNumber(value: value)) ?? String(value)
    }

    private static func formatDuration(_ minutes: Int) -> String {
        let hours = minutes / 60
        let mins = minutes % 60
        if hours > 0 {
            return "\(hours)h\(mins)m"
        }
        return "\(mins)m"
    }
}
