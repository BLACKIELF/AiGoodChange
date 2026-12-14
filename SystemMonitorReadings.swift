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
        case .power: return "实时功耗（W）、今日 / 本月用电度数与民用电费预估"
        case .fansAndSensors: return "风扇 RPM、温度与内置 AppleSMC 调速"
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

    enum ElectricityBillingMode: String, CaseIterable, Codable, Sendable {
        case residentialTiered
        case flatRate

        var title: String {
            switch self {
            case .residentialTiered: return "民用阶梯"
            case .flatRate: return "固定单价"
            }
        }
    }

    struct ElectricityBillingPlan: Equatable, Sendable {
        static let defaultBaseRate: Double = 0.55
        static let tier1LimitKWh: Double = 220.0
        static let tier2LimitKWh: Double = 400.0
        static let tier2Surcharge: Double = 0.05
        static let tier3Surcharge: Double = 0.30

        let mode: ElectricityBillingMode
        let baseRatePerKWh: Double

        init(mode: ElectricityBillingMode = .residentialTiered, baseRatePerKWh: Double = Self.defaultBaseRate) {
            self.mode = mode
            let sanitized = baseRatePerKWh.isFinite ? min(10.0, max(0.05, baseRatePerKWh)) : Self.defaultBaseRate
            self.baseRatePerKWh = (sanitized * 1000.0).rounded() / 1000.0
        }

        func cost(forKWh kwh: Double) -> Double {
            let usage = max(0, kwh)
            switch mode {
            case .flatRate:
                return usage * baseRatePerKWh
            case .residentialTiered:
                let t1 = min(usage, Self.tier1LimitKWh)
                let t2 = min(max(usage - Self.tier1LimitKWh, 0), Self.tier2LimitKWh - Self.tier1LimitKWh)
                let t3 = max(usage - Self.tier2LimitKWh, 0)
                return t1 * baseRatePerKWh
                    + t2 * (baseRatePerKWh + Self.tier2Surcharge)
                    + t3 * (baseRatePerKWh + Self.tier3Surcharge)
            }
        }

        func cost(forWh wh: Double) -> Double {
            cost(forKWh: max(0, wh) / 1000.0)
        }

        func marginalCost(todayKWh: Double, monthTotalKWh: Double) -> Double {
            let today = max(0, todayKWh)
            guard today > 0 else { return 0 }
            switch mode {
            case .flatRate:
                return today * baseRatePerKWh
            case .residentialTiered:
                let total = max(today, monthTotalKWh)
                return max(0, cost(forKWh: total) - cost(forKWh: total - today))
            }
        }

        func tierIndex(forKWh kwh: Double) -> Int {
            guard mode == .residentialTiered else { return 1 }
            if kwh > Self.tier2LimitKWh { return 3 }
            if kwh > Self.tier1LimitKWh { return 2 }
            return 1
        }

        var shortDescription: String {
            let rate = "¥" + SystemMonitorFormatter.formatUnitPrice(baseRatePerKWh)
            switch mode {
            case .residentialTiered: return "民用阶梯(\(rate)起)"
            case .flatRate: return "民用固定(\(rate)/度)"
            }
        }
    }

    struct EnergyBillingSummary: Equatable, Sendable {
        let todayWh: Double
        let monthWh: Double
        let estimatedMonthWh: Double
        let recordedDaysInMonth: Int
        let billingPlan: ElectricityBillingPlan

        var todayKWh: Double { max(0, todayWh) / 1000.0 }
        var monthKWh: Double { max(0, monthWh) / 1000.0 }
        var estimatedMonthKWh: Double { max(0, estimatedMonthWh) / 1000.0 }
        var todayCost: Double { billingPlan.marginalCost(todayKWh: todayKWh, monthTotalKWh: monthKWh) }
        var monthCost: Double { billingPlan.cost(forKWh: monthKWh) }
        var estimatedMonthCost: Double { billingPlan.cost(forKWh: estimatedMonthKWh) }
        var currentTier: Int { billingPlan.tierIndex(forKWh: monthKWh) }
        var estimatedTier: Int { billingPlan.tierIndex(forKWh: estimatedMonthKWh) }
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
        let monthWh: Double
        let estimatedMonthWh: Double
        let recordedDaysInMonth: Int
        let billingPlan: ElectricityBillingPlan
        let sourceKind: PowerSourceKind

        init(
            systemWatts: Double?,
            cpuWatts: Double?,
            gpuWatts: Double?,
            aneWatts: Double?,
            adapterInputWatts: Double?,
            adapterRatedWatts: Int?,
            batteryPowerWatts: Double?,
            todayWh: Double,
            sessionWh: Double,
            monthWh: Double? = nil,
            estimatedMonthWh: Double? = nil,
            recordedDaysInMonth: Int = 1,
            billingPlan: ElectricityBillingPlan = ElectricityBillingPlan(),
            sourceKind: PowerSourceKind
        ) {
            self.systemWatts = systemWatts
            self.cpuWatts = cpuWatts
            self.gpuWatts = gpuWatts
            self.aneWatts = aneWatts
            self.adapterInputWatts = adapterInputWatts
            self.adapterRatedWatts = adapterRatedWatts
            self.batteryPowerWatts = batteryPowerWatts
            self.todayWh = todayWh
            self.sessionWh = sessionWh
            let resolvedMonthWh = max(todayWh, monthWh ?? todayWh)
            self.monthWh = resolvedMonthWh
            self.estimatedMonthWh = max(resolvedMonthWh, estimatedMonthWh ?? resolvedMonthWh)
            self.recordedDaysInMonth = max(resolvedMonthWh > 0 ? 1 : 0, recordedDaysInMonth)
            self.billingPlan = billingPlan
            self.sourceKind = sourceKind
        }

        var primaryWatts: Double? {
            if let systemWatts { return systemWatts }
            if let adapterInputWatts { return adapterInputWatts }
            if let batteryPowerWatts, batteryPowerWatts < 0 { return abs(batteryPowerWatts) }
            let packageParts = [cpuWatts, gpuWatts, aneWatts].compactMap { $0 }
            return packageParts.isEmpty ? nil : packageParts.reduce(0, +)
        }

        var billingSummary: EnergyBillingSummary {
            EnergyBillingSummary(
                todayWh: todayWh,
                monthWh: monthWh,
                estimatedMonthWh: estimatedMonthWh,
                recordedDaysInMonth: recordedDaysInMonth,
                billingPlan: billingPlan
            )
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
    private static let dailyHistoryKey = "quickToggle.systemMonitor.energyDailyHistoryWh"
    private static let dailyTrackedSecondsKey = "quickToggle.systemMonitor.energyDailyTrackedSeconds"
    private static let monthStartTimestampsKey = "quickToggle.systemMonitor.energyMonthStartTimestamps"
    private static let maxHistoryDays = 400
    /// Gaps longer than this (e.g., sleep, disabled monitoring, or suspended process) reset the
    /// integration baseline instead of crediting phantom energy for unobserved intervals.
    static let maxContinuousGapSeconds: Double = 60.0

    private let lock = NSLock()
    private let writableDefaults: UserDefaults?
    private let dateProvider: () -> Date
    private var currentDayKey: String
    private var currentMonthPrefix: String
    private var dailyHistoryWh: [String: Double]
    private var dailyTrackedSeconds: [String: Double]
    private var monthStartTimestamps: [String: Double]
    private var lastSample: (watts: Double, wallDate: Date, monotonic: CFAbsoluteTime)?
    private var lastPersistedTime: CFAbsoluteTime = 0
    private var lastPersistedWh: Double = 0

    private var _todayWh: Double = 0
    private var _sessionWh: Double = 0
    private var _monthWh: Double = 0
    private var _recordedDaysInMonth: Int = 0

    var todayWh: Double {
        lock.lock()
        defer { lock.unlock() }
        return _todayWh
    }

    var sessionWh: Double {
        lock.lock()
        defer { lock.unlock() }
        return _sessionWh
    }

    var monthWh: Double {
        lock.lock()
        defer { lock.unlock() }
        return _monthWh
    }

    var recordedDaysInMonth: Int {
        lock.lock()
        defer { lock.unlock() }
        return _recordedDaysInMonth
    }

    init(defaults: UserDefaults?, persist: Bool, dateProvider: @escaping () -> Date = Date.init) {
        self.writableDefaults = persist ? defaults : nil
        self.dateProvider = dateProvider
        let now = dateProvider()
        let dayKey = Self.dayString(for: now)
        let monthPrefix = String(dayKey.prefix(8))
        self.currentDayKey = dayKey
        self.currentMonthPrefix = monthPrefix

        var loadedHistory: [String: Double] = [:]
        if let rawHistory = defaults?.dictionary(forKey: Self.dailyHistoryKey) {
            for (key, value) in rawHistory {
                guard Self.isValidDayKey(key), let wh = (value as? NSNumber)?.doubleValue, wh.isFinite, wh >= 0 else { continue }
                loadedHistory[key] = wh
            }
        }

        var loadedSeconds: [String: Double] = [:]
        if let rawSeconds = defaults?.dictionary(forKey: Self.dailyTrackedSecondsKey) {
            for (key, value) in rawSeconds {
                guard Self.isValidDayKey(key), let sec = (value as? NSNumber)?.doubleValue, sec.isFinite, sec >= 0 else { continue }
                loadedSeconds[key] = min(86400.0, sec)
            }
        }

        var loadedMonthStarts: [String: Double] = [:]
        if let rawStarts = defaults?.dictionary(forKey: Self.monthStartTimestampsKey) {
            for (key, value) in rawStarts {
                guard key.count == 8, let ts = (value as? NSNumber)?.doubleValue, ts.isFinite, ts > 0 else { continue }
                loadedMonthStarts[key] = ts
            }
        }

        // Preserve and migrate legacy single-day keys so existing today/previous-day energy is never lost.
        let storedDate = defaults?.string(forKey: Self.dateKey)
        let storedWhRaw = defaults?.double(forKey: Self.todayWhKey) ?? 0
        let storedWh = (storedWhRaw.isFinite && storedWhRaw >= 0) ? storedWhRaw : 0
        if let storedDate, Self.isValidDayKey(storedDate), storedWh > 0 {
            loadedHistory[storedDate] = max(loadedHistory[storedDate] ?? 0, storedWh)
        }

        let resolvedTodayWh = loadedHistory[dayKey] ?? 0
        if resolvedTodayWh > 0 && (loadedSeconds[dayKey] ?? 0) <= 0 {
            let elapsedToday = max(60.0, now.timeIntervalSince(Calendar.current.startOfDay(for: now)))
            loadedSeconds[dayKey] = min(86400.0, elapsedToday)
        }

        // Backfill monthStartTimestamps for migrated histories that predate v4.1.0 build 45.
        if loadedMonthStarts[monthPrefix] == nil {
            let monthDayKeys = loadedHistory.keys.filter { $0.hasPrefix(monthPrefix) && (loadedHistory[$0] ?? 0) > 0 }.sorted()
            if let earliestKey = monthDayKeys.first {
                if earliestKey == dayKey, let sec = loadedSeconds[dayKey], sec > 0 {
                    let startOfDay = Calendar.current.startOfDay(for: now).timeIntervalSince1970
                    loadedMonthStarts[monthPrefix] = max(startOfDay, now.timeIntervalSince1970 - sec)
                } else if let parsedDay = Self.date(forDayKey: earliestKey) {
                    loadedMonthStarts[monthPrefix] = parsedDay.timeIntervalSince1970
                }
            }
        }

        self.dailyHistoryWh = loadedHistory
        self.dailyTrackedSeconds = loadedSeconds
        self.monthStartTimestamps = loadedMonthStarts
        self._todayWh = resolvedTodayWh
        self.lastPersistedWh = resolvedTodayWh
        pruneHistoryLocked()
        recomputeMonthTotalsLocked()
        if persist {
            flushPersistenceLocked(at: CFAbsoluteTimeGetCurrent())
        }
    }

    func clearBaseline() {
        lock.lock()
        defer { lock.unlock() }
        lastSample = nil
        flushPersistenceLocked(at: CFAbsoluteTimeGetCurrent())
    }

    func record(watts: Double, at timestamp: CFAbsoluteTime) {
        lock.lock()
        defer { lock.unlock() }
        guard watts.isFinite, timestamp.isFinite else { return }
        let nowDate = dateProvider()
        let clampedWatts = max(0, min(600, watts))
        let targetDayKey = Self.dayString(for: nowDate)
        let targetMonthPrefix = String(targetDayKey.prefix(8))

        if let prev = lastSample {
            let monoDelta = timestamp - prev.monotonic
            let wallDelta = nowDate.timeIntervalSince(prev.wallDate)
            let isContinuous = monoDelta > 0
                && monoDelta <= Self.maxContinuousGapSeconds
                && wallDelta >= -15.0
                && wallDelta <= (Self.maxContinuousGapSeconds + 15.0)

            if isContinuous {
                let avgWatts = (prev.watts + clampedWatts) * 0.5
                if targetDayKey == currentDayKey {
                    creditLocked(watts: avgWatts, seconds: monoDelta, dayKey: currentDayKey, sampleStart: prev.wallDate)
                } else if nowDate > prev.wallDate {
                    // Split valid short interval cleanly across midnight (and month boundary if applicable).
                    let midnight = Calendar.current.startOfDay(for: nowDate)
                    let secAfter = min(monoDelta, max(0.0, nowDate.timeIntervalSince(midnight)))
                    let secBefore = max(0.0, monoDelta - secAfter)
                    if secBefore > 0 {
                        creditLocked(watts: avgWatts, seconds: secBefore, dayKey: currentDayKey, sampleStart: prev.wallDate)
                    }
                    rolloverToDayLocked(targetDayKey, at: timestamp, clearLastSample: false)
                    if secAfter > 0 {
                        creditLocked(watts: avgWatts, seconds: secAfter, dayKey: targetDayKey, sampleStart: midnight)
                    }
                } else {
                    rolloverToDayLocked(targetDayKey, at: timestamp, clearLastSample: false)
                }
            } else if targetDayKey != currentDayKey {
                rolloverToDayLocked(targetDayKey, at: timestamp, clearLastSample: true)
            }
        } else if targetDayKey != currentDayKey {
            rolloverToDayLocked(targetDayKey, at: timestamp, clearLastSample: true)
        }

        if monthStartTimestamps[targetMonthPrefix] == nil {
            monthStartTimestamps[targetMonthPrefix] = nowDate.timeIntervalSince1970
        }
        lastSample = (clampedWatts, nowDate, timestamp)
        persistIfDueLocked(at: timestamp)
    }

    func resetSession() {
        lock.lock()
        defer { lock.unlock() }
        lastSample = nil
        _sessionWh = 0
        flushPersistenceLocked(at: CFAbsoluteTimeGetCurrent())
    }

    func resetCurrentMonth() {
        lock.lock()
        defer { lock.unlock() }
        rolloverIfNeededLocked(at: CFAbsoluteTimeGetCurrent())
        for key in Array(dailyHistoryWh.keys) where key.hasPrefix(currentMonthPrefix) {
            dailyHistoryWh.removeValue(forKey: key)
        }
        for key in Array(dailyTrackedSeconds.keys) where key.hasPrefix(currentMonthPrefix) {
            dailyTrackedSeconds.removeValue(forKey: key)
        }
        monthStartTimestamps.removeValue(forKey: currentMonthPrefix)
        _todayWh = 0
        _sessionWh = 0
        lastSample = nil
        recomputeMonthTotalsLocked()
        flushPersistenceLocked(at: CFAbsoluteTimeGetCurrent())
    }

    func flush() {
        lock.lock()
        defer { lock.unlock() }
        flushPersistenceLocked(at: CFAbsoluteTimeGetCurrent())
    }

    func estimatedMonthWh(currentWatts: Double? = nil) -> Double {
        lock.lock()
        defer { lock.unlock() }
        rolloverIfNeededLocked(at: CFAbsoluteTimeGetCurrent())
        return estimatedMonthWhLocked(currentWatts: currentWatts)
    }

    func billingSummary(billingPlan: SystemMonitorReadings.ElectricityBillingPlan, currentWatts: Double? = nil) -> SystemMonitorReadings.EnergyBillingSummary {
        lock.lock()
        defer { lock.unlock() }
        rolloverIfNeededLocked(at: CFAbsoluteTimeGetCurrent())
        return SystemMonitorReadings.EnergyBillingSummary(
            todayWh: _todayWh,
            monthWh: _monthWh,
            estimatedMonthWh: estimatedMonthWhLocked(currentWatts: currentWatts),
            recordedDaysInMonth: _recordedDaysInMonth,
            billingPlan: billingPlan
        )
    }

    private func creditLocked(watts: Double, seconds: Double, dayKey: String, sampleStart: Date) {
        let deltaWh = watts * (seconds / 3600.0)
        guard deltaWh.isFinite, deltaWh >= 0, seconds.isFinite, seconds > 0 else { return }
        let monthPrefix = String(dayKey.prefix(8))
        if monthStartTimestamps[monthPrefix] == nil {
            monthStartTimestamps[monthPrefix] = sampleStart.timeIntervalSince1970
        }
        let updatedDayWh = (dailyHistoryWh[dayKey] ?? 0) + deltaWh
        dailyHistoryWh[dayKey] = updatedDayWh
        let updatedSec = min(86400.0, (dailyTrackedSeconds[dayKey] ?? 0) + seconds)
        dailyTrackedSeconds[dayKey] = updatedSec
        if dayKey == currentDayKey {
            _todayWh = updatedDayWh
        }
        _sessionWh += deltaWh
        recomputeMonthTotalsLocked()
    }

    /// Continuous duration-weighted monthly projection with no 6-hour or midnight cliff:
    /// divides current-month recorded Wh by the continuous observed span since the month's first sample
    /// (at least the actual tracked duration, capped by elapsed time in the current calendar month).
    private func estimatedMonthWhLocked(currentWatts: Double?) -> Double {
        let now = dateProvider()
        let calendar = Calendar.current
        let daysInMonth = Double(calendar.range(of: .day, in: .month, for: now)?.count ?? 30)
        let monthStartOfMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: now))
            ?? calendar.startOfDay(for: now)
        let elapsedInMonth = max(60.0, now.timeIntervalSince(monthStartOfMonth))
        let elapsedToday = max(60.0, now.timeIntervalSince(calendar.startOfDay(for: now)))

        var totalTrackedSeconds = 0.0
        for (key, wh) in dailyHistoryWh where key.hasPrefix(currentMonthPrefix) && wh > 0 {
            if let sec = dailyTrackedSeconds[key], sec > 0 {
                totalTrackedSeconds += sec
            } else if key == currentDayKey {
                totalTrackedSeconds += min(86400.0, elapsedToday)
            } else {
                totalTrackedSeconds += 86400.0
            }
        }

        let observedSpanSeconds: Double
        if let startEpoch = monthStartTimestamps[currentMonthPrefix], startEpoch.isFinite {
            let wallSpan = max(0.0, now.timeIntervalSince1970 - startEpoch)
            observedSpanSeconds = min(elapsedInMonth, max(totalTrackedSeconds, wallSpan))
        } else {
            observedSpanSeconds = min(elapsedInMonth, totalTrackedSeconds)
        }

        if _monthWh > 0 && observedSpanSeconds >= 60.0 {
            let avgWatts = _monthWh / (observedSpanSeconds / 3600.0)
            return max(_monthWh, avgWatts * 24.0 * daysInMonth)
        }
        if let watts = currentWatts, watts.isFinite, watts > 0 {
            return max(_monthWh, watts * 24.0 * daysInMonth)
        }
        return _monthWh
    }

    private func rolloverIfNeededLocked(at timestamp: CFAbsoluteTime) {
        let day = Self.dayString(for: dateProvider())
        guard day != currentDayKey else { return }
        rolloverToDayLocked(day, at: timestamp, clearLastSample: true)
    }

    private func rolloverToDayLocked(_ day: String, at timestamp: CFAbsoluteTime, clearLastSample: Bool) {
        guard day != currentDayKey else { return }
        if _todayWh > 0 {
            dailyHistoryWh[currentDayKey] = max(dailyHistoryWh[currentDayKey] ?? 0, _todayWh)
        }
        currentDayKey = day
        currentMonthPrefix = String(day.prefix(8))
        _todayWh = dailyHistoryWh[day] ?? 0
        lastPersistedWh = _todayWh
        if clearLastSample {
            lastSample = nil
        }
        pruneHistoryLocked()
        recomputeMonthTotalsLocked()
        flushPersistenceLocked(at: timestamp)
    }

    private func recomputeMonthTotalsLocked() {
        var total = 0.0
        var days = 0
        for (key, wh) in dailyHistoryWh where key.hasPrefix(currentMonthPrefix) && wh > 0 {
            total += wh
            days += 1
        }
        _monthWh = max(_todayWh, total)
        _recordedDaysInMonth = max(_todayWh > 0 ? 1 : 0, days)
    }

    private func pruneHistoryLocked() {
        guard dailyHistoryWh.count > Self.maxHistoryDays else { return }
        let sortedKeys = dailyHistoryWh.keys.sorted()
        let dropCount = sortedKeys.count - Self.maxHistoryDays
        for key in sortedKeys.prefix(dropCount) {
            dailyHistoryWh.removeValue(forKey: key)
            dailyTrackedSeconds.removeValue(forKey: key)
        }
        let validMonths = Set(dailyHistoryWh.keys.map { String($0.prefix(8)) }).union([currentMonthPrefix])
        for monthKey in Array(monthStartTimestamps.keys) where !validMonths.contains(monthKey) {
            monthStartTimestamps.removeValue(forKey: monthKey)
        }
    }

    private func persistIfDueLocked(at timestamp: CFAbsoluteTime) {
        guard writableDefaults != nil else { return }
        if (timestamp - lastPersistedTime >= 20.0) || (_todayWh - lastPersistedWh >= 0.05) {
            flushPersistenceLocked(at: timestamp)
        }
    }

    private func flushPersistenceLocked(at timestamp: CFAbsoluteTime) {
        guard let writableDefaults else { return }
        if _todayWh > 0 {
            dailyHistoryWh[currentDayKey] = _todayWh
        }
        writableDefaults.set(currentDayKey, forKey: Self.dateKey)
        writableDefaults.set(_todayWh, forKey: Self.todayWhKey)
        writableDefaults.set(dailyHistoryWh, forKey: Self.dailyHistoryKey)
        writableDefaults.set(dailyTrackedSeconds, forKey: Self.dailyTrackedSecondsKey)
        writableDefaults.set(monthStartTimestamps, forKey: Self.monthStartTimestampsKey)
        lastPersistedTime = timestamp
        lastPersistedWh = _todayWh
    }

    private static func isValidDayKey(_ key: String) -> Bool {
        guard key.count == 10 else { return false }
        let bytes = Array(key.utf8)
        return bytes[4] == 45 && bytes[7] == 45
    }

    private static func date(forDayKey key: String) -> Date? {
        guard isValidDayKey(key) else { return nil }
        let parts = key.split(separator: "-")
        guard parts.count == 3,
              let y = Int(parts[0]), let m = Int(parts[1]), let d = Int(parts[2]) else { return nil }
        var comps = DateComponents()
        comps.year = y
        comps.month = m
        comps.day = d
        return Calendar.current.date(from: comps)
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
    private let smcSession = AppleSMCSession()
    private let energyTracker: DailyEnergyTracker
    private(set) var history = SystemMonitorReadings.History()

    init(energyTracker: DailyEnergyTracker = DailyEnergyTracker(defaults: nil, persist: false)) {
        self.energyTracker = energyTracker
    }

    func reset(preserveEnergySession: Bool = false) {
        previousCPUTicks = nil
        previousNetCounters = nil
        ioReportReader.reset()
        if !preserveEnergySession {
            energyTracker.resetSession()
        }
        history = SystemMonitorReadings.History()
    }

    func invalidateForSleepOrWake() {
        previousCPUTicks = nil
        previousNetCounters = nil
        ioReportReader.reset()
        energyTracker.clearBaseline()
        smcSession.invalidateForWake()
    }

    func sample(
        modules: Set<SystemMonitorModule>,
        comparisonTimeZoneID: String = "UTC",
        billingPlan: SystemMonitorReadings.ElectricityBillingPlan = SystemMonitorReadings.ElectricityBillingPlan()
    ) -> (snapshot: SystemMonitorReadings.Snapshot, history: SystemMonitorReadings.History) {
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
            let result = readPower(smartBattery: smartBatteryPower, billingPlan: billingPlan)
            power = result.usage
            if result.needsWarmup { needsWarmup = true }
            if let primaryWatts = power?.primaryWatts {
                history.append(primaryWatts, to: \.powerWatts)
            }
        } else {
            ioReportReader.reset()
            energyTracker.clearBaseline()
        }

        let fansAndSensors: SystemMonitorReadings.FansAndSensors? = modules.contains(.fansAndSensors)
            ? smcSession.sampleFansAndSensors()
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

    /// Ultra-lightweight background power probe used when UI is hidden so monthly electricity billing stays continuous.
    func sampleBackgroundPower() {
        let monotonicNow = ProcessInfo.processInfo.systemUptime
        if let systemWatts = smcSession.readPrimaryPowerWatts() {
            energyTracker.record(watts: systemWatts, at: monotonicNow)
            return
        }
        if let bat = SmartBatteryReader.readPower()?.batteryWatts, bat < -0.05 {
            energyTracker.record(watts: abs(bat), at: monotonicNow)
            return
        }
        let ioReport = ioReportReader.sample()
        let parts = [ioReport.cpuWatts, ioReport.gpuWatts, ioReport.aneWatts, ioReport.dramWatts].compactMap { $0 }
        let total = parts.reduce(0, +)
        if total > 0.01 {
            energyTracker.record(watts: total, at: monotonicNow)
        }
    }

    private func readPower(
        smartBattery: SmartBatteryReader.PowerMetrics?,
        billingPlan: SystemMonitorReadings.ElectricityBillingPlan
    ) -> (usage: SystemMonitorReadings.PowerUsage?, needsWarmup: Bool) {
        let smcPower = smcSession.readPower()
        let ioReport = ioReportReader.sample()
        let monotonicNow = ProcessInfo.processInfo.systemUptime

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
            energyTracker.record(watts: chosenWatts, at: monotonicNow)
        }

        let hasAnyReading = chosenWatts != nil || cpuWatts != nil || gpuWatts != nil || batteryWatts != nil || adapterInputWatts != nil
        if !hasAnyReading {
            return (nil, ioReport.needsWarmup)
        }

        let billingSummary = energyTracker.billingSummary(billingPlan: billingPlan, currentWatts: chosenWatts)
        let usage = SystemMonitorReadings.PowerUsage(
            systemWatts: smcPower.systemTotal ?? chosenWatts,
            cpuWatts: cpuWatts,
            gpuWatts: gpuWatts,
            aneWatts: aneWatts,
            adapterInputWatts: adapterInputWatts,
            adapterRatedWatts: smartBattery?.adapterRatedWatts,
            batteryPowerWatts: batteryWatts,
            todayWh: billingSummary.todayWh,
            sessionWh: energyTracker.sessionWh,
            monthWh: billingSummary.monthWh,
            estimatedMonthWh: billingSummary.estimatedMonthWh,
            recordedDaysInMonth: billingSummary.recordedDaysInMonth,
            billingPlan: billingPlan,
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

final class AppleSMCSession {
    enum ReadCommand: UInt8 {
        case value = 5
        case keyInfo = 9
    }

    private enum KeyMeta {
        case valid(dataType: UInt32, dataSize: UInt32)
        case missing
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
    struct Packet {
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

        static func makeMockResponse(dataType: UInt32 = 0, dataSize: UInt32 = 0, payload: [UInt8] = [], result: UInt8 = 0) -> Packet {
            var p = Packet()
            p.set(dataSize, at: Self.dataSize)
            p.set(dataType, at: Self.dataType)
            p.bytes[Self.result] = result
            for (idx, b) in payload.prefix(32).enumerated() {
                p.bytes[Self.value + idx] = b
            }
            return p
        }

        var keyID: UInt32 { readUInt32(at: Self.key) }
        var commandCode: UInt8 { bytes[Self.command] }

        var succeeded: Bool { bytes[Self.result] == 0 }
        var smcResult: UInt8 { bytes[Self.result] }
        var dataSize: UInt32 { readUInt32(at: Self.dataSize) }
        var dataType: UInt32 { readUInt32(at: Self.dataType) }

        func number(type: UInt32, size: UInt32) -> Double? {
            let start = Self.value
            let decoded: Double
            switch (type, size) {
            case (0x75693820, 1): // ui8
                decoded = Double(bytes[start])
            case (0x75693136, 2): // ui16
                decoded = Double(twoByteValue(at: start))
            case (0x66706532, 2): // fpe2, 14.2 unsigned fixed point
                decoded = Double(twoByteValue(at: start)) / 4.0
            case (0x66703838, 2): // fp88, 8.8 unsigned fixed point
                decoded = Double(twoByteValue(at: start)) / 256.0
            case (0x73703738, 2): // sp78, signed 8.8 fixed point
                decoded = Double(Int16(bitPattern: twoByteValue(at: start))) / 256.0
            case (0x666c7420, 4): // flt, little-endian IEEE float
                decoded = Double(Float(bitPattern: readUInt32(at: start)))
            default:
                return nil
            }
            guard decoded.isFinite, abs(decoded) <= 1_000_000 else { return nil }
            return decoded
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

    enum CallOutcome {
        case success(Packet)
        case keyNotFound
        case smcError(UInt8)
        case transportFailure
    }

    private let lock = NSLock()
    private let openHandler: () -> io_connect_t?
    private let closeHandler: (io_connect_t) -> Void
    private let callHandler: (io_connect_t, Packet) -> CallOutcome
    private let monotonicNowProvider: () -> TimeInterval

    private var connection: io_connect_t = 0
    private var openFailureStreak = 0
    private var nextOpenRetryMonotonic: TimeInterval = 0
    private var keyMetaCache: [UInt32: KeyMeta] = [:]
    private var cachedFanCount: Int?
    private var cachedFanLimits: [Int: (minRPM: Int?, maxRPM: Int?)] = [:]

    init(
        openHandler: @escaping () -> io_connect_t? = AppleSMCSession.defaultOpen,
        closeHandler: @escaping (io_connect_t) -> Void = { IOServiceClose($0) },
        callHandler: @escaping (io_connect_t, Packet) -> CallOutcome = AppleSMCSession.defaultCall,
        monotonicNowProvider: @escaping () -> TimeInterval = { ProcessInfo.processInfo.systemUptime }
    ) {
        self.openHandler = openHandler
        self.closeHandler = closeHandler
        self.callHandler = callHandler
        self.monotonicNowProvider = monotonicNowProvider
    }

    deinit {
        if connection != 0 {
            closeHandler(connection)
            connection = 0
        }
    }

    func invalidateForWake() {
        lock.lock()
        defer { lock.unlock() }
        resetConnectionLocked(applyBackoff: false)
        openFailureStreak = 0
        nextOpenRetryMonotonic = 0
    }

    private static func defaultOpen() -> io_connect_t? {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        var conn: io_connect_t = 0
        guard IOServiceOpen(service, mach_task_self_, 0, &conn) == KERN_SUCCESS else {
            return nil
        }
        return conn
    }

    private static func defaultCall(connection: io_connect_t, input: Packet) -> CallOutcome {
        var output = Packet()
        var outputSize = Packet.size
        let result = input.bytes.withUnsafeBytes { inputBytes in
            output.bytes.withUnsafeMutableBytes { outputBytes in
                IOConnectCallStructMethod(connection, Self.callSelector, inputBytes.baseAddress, inputBytes.count,
                                          outputBytes.baseAddress, &outputSize)
            }
        }
        guard result == KERN_SUCCESS, outputSize == Packet.size else {
            return .transportFailure
        }
        if output.succeeded {
            return .success(output)
        }
        if output.smcResult == 0x84 { // kSMCKeyNotFound
            return .keyNotFound
        }
        return .smcError(output.smcResult)
    }

    private func resetConnectionLocked(applyBackoff: Bool) {
        if connection != 0 {
            closeHandler(connection)
            connection = 0
        }
        keyMetaCache.removeAll()
        cachedFanCount = nil
        cachedFanLimits.removeAll()
        if applyBackoff {
            openFailureStreak = min(openFailureStreak + 1, 5)
            let delay = min(30.0, pow(2.0, Double(openFailureStreak)))
            nextOpenRetryMonotonic = monotonicNowProvider() + delay
        }
    }

    private func ensureConnectionLocked() -> io_connect_t? {
        if connection != 0 { return connection }
        let now = monotonicNowProvider()
        guard now >= nextOpenRetryMonotonic else { return nil }
        guard let conn = openHandler(), conn != 0 else {
            openFailureStreak = min(openFailureStreak + 1, 5)
            let delay = min(30.0, pow(2.0, Double(openFailureStreak)))
            nextOpenRetryMonotonic = now + delay
            return nil
        }
        connection = conn
        openFailureStreak = 0
        nextOpenRetryMonotonic = 0
        return conn
    }

    func sampleFansAndSensors() -> SystemMonitorReadings.FansAndSensors {
        lock.lock()
        defer { lock.unlock() }
        guard ensureConnectionLocked() != nil else {
            return SystemMonitorReadings.FansAndSensors(fans: .unavailable, cpuTemperatureCelsius: nil)
        }

        let fanCount: Int?
        if let cachedFanCount {
            fanCount = cachedFanCount
        } else if let number = readLocked("FNum"), let count = Int(exactly: number), (0...10).contains(count) {
            cachedFanCount = count
            fanCount = count
        } else {
            fanCount = nil
        }

        let fans: SystemMonitorReadings.Fans
        if let count = fanCount {
            if count == 0 {
                fans = .fanless
            } else {
                let readings: [SystemMonitorReadings.FanReading] = (0..<count).map { index in
                    let actual = readLocked("F\(index)Ac").flatMap { ($0 >= 0 && $0 <= 20_000) ? Int(exactly: $0.rounded()) : nil }
                    let limits: (minRPM: Int?, maxRPM: Int?)
                    if let cached = cachedFanLimits[index], cached.minRPM != nil, cached.maxRPM != nil {
                        limits = cached
                    } else {
                        let minRPM = readLocked("F\(index)Mn").flatMap { ($0 > 0 && $0 <= 20_000) ? Int(exactly: $0.rounded()) : nil }
                        let maxRPM = readLocked("F\(index)Mx").flatMap { ($0 > 0 && $0 <= 20_000) ? Int(exactly: $0.rounded()) : nil }
                        limits = (minRPM, maxRPM)
                        if minRPM != nil && maxRPM != nil {
                            cachedFanLimits[index] = limits
                        }
                    }
                    return SystemMonitorReadings.FanReading(actualRPM: actual, minRPM: limits.minRPM, maxRPM: limits.maxRPM)
                }
                fans = readings.contains(where: { $0.actualRPM != nil }) ? .speeds(readings) : .unavailable
            }
        } else {
            fans = .unavailable
        }

        var tempSamples: [Double] = []
        for key in Self.temperatureKeys {
            if let temp = readLocked(key), (15.0...115.0).contains(temp) {
                tempSamples.append(temp)
            }
        }
        let averageTemp = tempSamples.isEmpty ? nil : tempSamples.reduce(0, +) / Double(tempSamples.count)
        return SystemMonitorReadings.FansAndSensors(fans: fans, cpuTemperatureCelsius: averageTemp)
    }

    func readPrimaryPowerWatts() -> Double? {
        lock.lock()
        defer { lock.unlock() }
        guard ensureConnectionLocked() != nil else { return nil }
        if let sys = readLocked("PSTR"), sys.isFinite, (0.05...600.0).contains(sys) {
            return sys
        }
        if let dc = readLocked("PDTR"), dc.isFinite, (0.05...600.0).contains(dc) {
            return dc
        }
        return nil
    }

    func readPower() -> SMCPowerSnapshot {
        lock.lock()
        defer { lock.unlock() }
        guard ensureConnectionLocked() != nil else {
            return SMCPowerSnapshot(systemTotal: nil, dcInput: nil, batteryRail: nil, cpu: nil, gpu: nil)
        }

        func readPositiveWatts(_ keys: [String]) -> Double? {
            for key in keys {
                if let val = readLocked(key), val.isFinite, (0.05...600.0).contains(val) {
                    return val
                }
            }
            return nil
        }

        func readSignedWatts(_ keys: [String]) -> Double? {
            for key in keys {
                if let val = readLocked(key), val.isFinite, abs(val) > 0.05, abs(val) <= 600.0 {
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

    private func readLocked(_ key: String) -> Double? {
        guard connection != 0 else { return nil }
        let id = key.utf8.reduce(UInt32(0)) { ($0 << 8) | UInt32($1) }
        let meta: KeyMeta
        if let cached = keyMetaCache[id] {
            meta = cached
        } else {
            switch callHandler(connection, Packet(key: id, command: .keyInfo)) {
            case .success(let info) where (1...4).contains(info.dataSize):
                meta = .valid(dataType: info.dataType, dataSize: info.dataSize)
                keyMetaCache[id] = meta
            case .keyNotFound:
                // Only cache .missing for genuine SMC kSMCKeyNotFound (0x84), never for transient transport errors.
                keyMetaCache[id] = .missing
                return nil
            case .transportFailure:
                resetConnectionLocked(applyBackoff: true)
                return nil
            case .smcError, .success:
                return nil
            }
        }
        guard case let .valid(dataType, dataSize) = meta, connection != 0 else { return nil }
        switch callHandler(connection, Packet(key: id, command: .value, size: dataSize)) {
        case .success(let value):
            return value.number(type: dataType, size: dataSize)
        case .transportFailure:
            resetConnectionLocked(applyBackoff: true)
            return nil
        case .keyNotFound:
            keyMetaCache[id] = .missing
            return nil
        case .smcError:
            return nil
        }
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
    private static let lock = NSLock()
    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "HH:mm"
        return f
    }()

    static func sample(comparisonTimeZoneID: String) -> SystemMonitorReadings.TimeZoneClocks {
        let now = Date()
        let zone = TimeZone(identifier: comparisonTimeZoneID) ?? TimeZone(secondsFromGMT: 0)!
        let localTime: String
        let comparisonTime: String
        lock.lock()
        formatter.timeZone = .current
        localTime = formatter.string(from: now)
        formatter.timeZone = zone
        comparisonTime = formatter.string(from: now)
        lock.unlock()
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

    static func formatMonthlyKWh(_ wh: Double, compact: Bool = false) -> String {
        let kwh = max(0, wh) / 1000.0
        if kwh >= 100 {
            return String(format: compact ? "%.0f度" : "%.0f 度", kwh)
        }
        if kwh >= 10 {
            return String(format: compact ? "%.1f度" : "%.1f 度", kwh)
        }
        return String(format: compact ? "%.2f度" : "%.2f 度", kwh)
    }

    static func formatCurrency(_ yuan: Double, compact: Bool = false) -> String {
        let clamped = max(0, yuan)
        if compact {
            if clamped >= 100 { return String(format: "¥%.0f", clamped) }
            if clamped >= 10 { return String(format: "¥%.1f", clamped) }
        }
        return String(format: "¥%.2f", clamped)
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

    private static let integerFormatterLock = NSLock()
    private static let integerFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = ","
        return formatter
    }()

    static func formatUnitPrice(_ rate: Double) -> String {
        guard rate.isFinite, rate >= 0 else { return "0.55" }
        let rounded = (rate * 1000.0).rounded() / 1000.0
        let scaled100 = rounded * 100.0
        if abs(scaled100 - scaled100.rounded()) < 1e-6 {
            return String(format: "%.2f", rounded)
        }
        return String(format: "%.3f", rounded)
    }

    static func formatInteger(_ value: Int) -> String {
        integerFormatterLock.lock()
        defer { integerFormatterLock.unlock() }
        return integerFormatter.string(from: NSNumber(value: value)) ?? String(value)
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
