import AppKit
import Foundation

// MARK: - Dashboard Style & Menu Bar Icon Choices

enum SystemMonitorDashboardStyle: String, CaseIterable, Codable, Sendable {
    case bento
    case precision
    case rings

    var title: String {
        switch self {
        case .bento: return "方案 A · Bento 液态玻璃"
        case .precision: return "方案 B · 精密仪器工作站"
        case .rings: return "方案 C · 活力光环控制中心"
        }
    }

    var shortTitle: String {
        switch self {
        case .bento: return "Bento"
        case .precision: return "精密"
        case .rings: return "光环"
        }
    }

    var tagline: String {
        switch self {
        case .bento: return "功耗与阶梯电费主角宽卡 + 环形微仪表 + 底部紧凑胶囊（默认推荐）"
        case .precision: return "发丝线精密分舱 + 分段 LED 电平表 + 账单式电费对照表"
        case .rings: return "Apple Watch 风格三环算力 + 鎏金微光月电费主卡 + 控制中心方块"
        }
    }
}

enum StatusBarIconStyle: String, CaseIterable, Codable, Sendable {
    case pulseRing
    case prismSwitch
    case flame
    case bolt
    case gauge

    var title: String {
        switch self {
        case .pulseRing: return "轻唤光环"
        case .prismSwitch: return "双层棱镜"
        case .flame: return "经典火焰"
        case .bolt: return "闪电功耗"
        case .gauge: return "系统仪表"
        }
    }

    var badgeText: String {
        switch self {
        case .pulseRing: return "新默认"
        case .prismSwitch: return "极简"
        case .flame: return "经典"
        case .bolt: return "电量"
        case .gauge: return "监控"
        }
    }

    func makeTemplateImage(pointSize: CGFloat = 15.5) -> NSImage {
        switch self {
        case .pulseRing:
            return Self.drawPulseRingTemplate(size: NSSize(width: 18, height: 18))
        case .prismSwitch:
            return Self.drawPrismSwitchTemplate(size: NSSize(width: 18, height: 18))
        case .flame:
            return Self.symbolTemplate("flame.fill", pointSize: pointSize)
        case .bolt:
            return Self.symbolTemplate("bolt.fill", pointSize: pointSize)
        case .gauge:
            return Self.symbolTemplate("gauge.medium", pointSize: pointSize)
        }
    }

    private static func symbolTemplate(_ name: String, pointSize: CGFloat) -> NSImage {
        let cfg = NSImage.SymbolConfiguration(pointSize: pointSize, weight: .medium)
        let img = NSImage(systemSymbolName: name, accessibilityDescription: "AiGoodChange")?
            .withSymbolConfiguration(cfg) ?? drawPulseRingTemplate(size: NSSize(width: 18, height: 18))
        img.isTemplate = true
        return img
    }

    private static func drawPulseRingTemplate(size: NSSize) -> NSImage {
        let image = NSImage(size: size, flipped: false) { rect in
            NSColor.black.setStroke()
            NSColor.black.setFill()
            let center = NSPoint(x: rect.midX, y: rect.midY)
            let radius = min(rect.width, rect.height) * 0.39

            // Open geometric ring with crisp gap at top-right.
            let ring = NSBezierPath()
            ring.appendArc(withCenter: center, radius: radius, startAngle: 62, endAngle: 392, clockwise: false)
            ring.lineWidth = 1.9
            ring.lineCapStyle = .round
            ring.stroke()

            // Crisp minimalist lightning pulse inside the ring.
            let bolt = NSBezierPath()
            bolt.move(to: NSPoint(x: center.x + 1.1, y: center.y + 4.3))
            bolt.line(to: NSPoint(x: center.x - 2.6, y: center.y - 0.2))
            bolt.line(to: NSPoint(x: center.x + 0.2, y: center.y - 0.2))
            bolt.line(to: NSPoint(x: center.x - 1.1, y: center.y - 4.3))
            bolt.line(to: NSPoint(x: center.x + 2.7, y: center.y + 0.3))
            bolt.line(to: NSPoint(x: center.x - 0.1, y: center.y + 0.3))
            bolt.close()
            bolt.fill()

            // Accent spark dot at the ring opening.
            let dot = NSBezierPath(ovalIn: NSRect(x: center.x + radius * 0.56, y: center.y + radius * 0.56, width: 2.3, height: 2.3))
            dot.fill()
            return true
        }
        image.isTemplate = true
        return image
    }

    private static func drawPrismSwitchTemplate(size: NSSize) -> NSImage {
        let image = NSImage(size: size, flipped: false) { rect in
            NSColor.black.setStroke()
            NSColor.black.setFill()
            // Back window outline
            let back = NSBezierPath(roundedRect: NSRect(x: rect.minX + 2.2, y: rect.minY + 5.6, width: 9.2, height: 9.2), xRadius: 2.4, yRadius: 2.4)
            back.lineWidth = 1.5
            back.stroke()
            // Front filled glass card
            let front = NSBezierPath(roundedRect: NSRect(x: rect.minX + 6.6, y: rect.minY + 2.4, width: 9.2, height: 9.2), xRadius: 2.4, yRadius: 2.4)
            front.fill()
            return true
        }
        image.isTemplate = true
        return image
    }
}

// MARK: - New Palette & Surface Helpers

extension TokenMonitorPalette {
    static func drawHeroAmberGlassCard(in rect: NSRect, radius: CGFloat, dark: Bool) {
        let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
        if reduceTransparency || highContrast {
            (dark ? color(0x211D15) : color(0xFFFBEB)).setFill()
            path.fill()
            yellow(dark).withAlphaComponent(highContrast ? 0.65 : 0.40).setStroke()
            path.lineWidth = highContrast ? 1.2 : 0.9
            path.stroke()
            return
        }
        NSGraphicsContext.saveGraphicsState()
        path.addClip()
        cardFill(dark, elevated: true).setFill()
        path.fill()

        let amberGlow = yellow(dark).withAlphaComponent(dark ? 0.19 : 0.16)
        let emeraldTint = accent(dark).withAlphaComponent(dark ? 0.09 : 0.08)
        NSGradient(colorsAndLocations:
            (amberGlow, 0.0),
            (.clear, 0.55),
            (emeraldTint, 1.0)
        )?.draw(in: rect, angle: -150)

        let topSheen = NSColor.white.withAlphaComponent(dark ? 0.12 : 0.52)
        NSGradient(colors: [topSheen, .clear])?.draw(in: NSRect(x: rect.minX, y: rect.maxY - min(34, rect.height * 0.4), width: rect.width, height: min(34, rect.height * 0.4)), angle: -90)
        NSGraphicsContext.restoreGraphicsState()

        yellow(dark).withAlphaComponent(dark ? 0.34 : 0.36).setStroke()
        path.lineWidth = 0.95
        path.stroke()
    }

    static func drawSubCellFill(in rect: NSRect, radius: CGFloat, dark: Bool, highlighted: Bool = false) {
        let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
        if highlighted {
            yellow(dark).withAlphaComponent(dark ? 0.16 : 0.13).setFill()
            path.fill()
            yellow(dark).withAlphaComponent(dark ? 0.38 : 0.36).setStroke()
            path.lineWidth = 0.85
            path.stroke()
        } else {
            let fill = dark ? NSColor.black.withAlphaComponent(0.24) : NSColor.white.withAlphaComponent(0.72)
            fill.setFill()
            path.fill()
            hairline(dark, strong: false).withAlphaComponent(dark ? 0.09 : 0.08).setStroke()
            path.lineWidth = 0.65
            path.stroke()
        }
    }

    static func drawPrecisionShell(in rect: NSRect, radius: CGFloat, dark: Bool) {
        let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
        let fill = dark
            ? color(0x0D1119).withAlphaComponent(reduceTransparency ? 1.0 : 0.72)
            : color(0xFCFDFE).withAlphaComponent(reduceTransparency ? 1.0 : 0.82)
        fill.setFill()
        path.fill()
        hairline(dark, strong: true).setStroke()
        path.lineWidth = highContrast ? 1.15 : 0.85
        path.stroke()
    }
}

// MARK: - High-Craft Custom Vector Telemetry Views (Rendered-Value Dirty Checked)

final class TokenMonitorRingGaugeView: NSView {
    var fraction: Double = 0 {
        didSet {
            if abs(fraction - lastRenderedFraction) > 0.004 { needsDisplay = true }
        }
    }
    var ringColor: NSColor? {
        didSet {
            if ringColor != lastRenderedColor { needsDisplay = true }
        }
    }
    var strokeWidth: CGFloat = 4.2
    private var lastRenderedFraction: Double = -1
    private var lastRenderedColor: NSColor?
    private let diameter: CGFloat

    init(diameter: CGFloat = 40, strokeWidth: CGFloat = 4.2) {
        self.diameter = diameter
        self.strokeWidth = strokeWidth
        super.init(frame: NSRect(x: 0, y: 0, width: diameter, height: diameter))
        translatesAutoresizingMaskIntoConstraints = false
    }

    required init?(coder: NSCoder) { nil }
    override var intrinsicContentSize: NSSize { NSSize(width: diameter, height: diameter) }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        lastRenderedFraction = -1
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        lastRenderedFraction = fraction
        lastRenderedColor = ringColor
        let dark = TokenMonitorPalette.isDark(effectiveAppearance)
        let side = min(bounds.width, bounds.height)
        guard side > strokeWidth * 2 else { return }
        let center = NSPoint(x: bounds.midX, y: bounds.midY)
        let radius = (side - strokeWidth) * 0.5 - 0.5

        let track = NSBezierPath()
        track.appendArc(withCenter: center, radius: radius, startAngle: 0, endAngle: 360)
        track.lineWidth = strokeWidth
        TokenMonitorPalette.sunkenTrackFill(dark).setStroke()
        track.stroke()

        let clamped = min(1.0, max(0.0, fraction))
        guard clamped > 0.005 else { return }
        let color = ringColor ?? TokenMonitorPalette.accent(dark)
        let startAngle: CGFloat = 90
        let endAngle: CGFloat = 90 - CGFloat(clamped * 360.0)
        let arc = NSBezierPath()
        arc.appendArc(withCenter: center, radius: radius, startAngle: startAngle, endAngle: endAngle, clockwise: true)
        arc.lineWidth = strokeWidth
        arc.lineCapStyle = .round
        color.setStroke()
        arc.stroke()
    }
}

final class TokenMonitorTripleRingView: NSView {
    var outerFraction: Double = 0 { didSet { invalidateIfNeeded() } }
    var middleFraction: Double = 0 { didSet { invalidateIfNeeded() } }
    var innerFraction: Double = 0 { didSet { invalidateIfNeeded() } }
    var outerVisible = true { didSet { invalidateIfNeeded() } }
    var middleVisible = true { didSet { invalidateIfNeeded() } }
    var innerVisible = true { didSet { invalidateIfNeeded() } }

    private var lastRendered: (Double, Double, Double, Bool, Bool, Bool) = (-1, -1, -1, true, true, true)
    private let diameter: CGFloat

    init(diameter: CGFloat = 86) {
        self.diameter = diameter
        super.init(frame: NSRect(x: 0, y: 0, width: diameter, height: diameter))
        translatesAutoresizingMaskIntoConstraints = false
    }

    required init?(coder: NSCoder) { nil }
    override var intrinsicContentSize: NSSize { NSSize(width: diameter, height: diameter) }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        lastRendered = (-1, -1, -1, outerVisible, middleVisible, innerVisible)
        needsDisplay = true
    }

    private func invalidateIfNeeded() {
        if abs(outerFraction - lastRendered.0) > 0.004
            || abs(middleFraction - lastRendered.1) > 0.004
            || abs(innerFraction - lastRendered.2) > 0.004
            || outerVisible != lastRendered.3
            || middleVisible != lastRendered.4
            || innerVisible != lastRendered.5 {
            needsDisplay = true
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        lastRendered = (outerFraction, middleFraction, innerFraction, outerVisible, middleVisible, innerVisible)
        let dark = TokenMonitorPalette.isDark(effectiveAppearance)
        let side = min(bounds.width, bounds.height)
        guard side > 24 else { return }
        let center = NSPoint(x: bounds.midX, y: bounds.midY)
        let stroke = max(5.0, side * 0.088)
        let gap = stroke + 3.2
        let rings: [(Double, NSColor, CGFloat, Bool)] = [
            (outerFraction, TokenMonitorPalette.blue(dark), side * 0.44, outerVisible),
            (middleFraction, TokenMonitorPalette.purple(dark), side * 0.44 - gap, middleVisible),
            (innerFraction, TokenMonitorPalette.accent(dark), side * 0.44 - gap * 2, innerVisible)
        ]

        let trackColor = TokenMonitorPalette.sunkenTrackFill(dark)
        for (frac, color, radius, visible) in rings where visible && radius > stroke * 0.6 {
            let track = NSBezierPath()
            track.appendArc(withCenter: center, radius: radius, startAngle: 0, endAngle: 360)
            track.lineWidth = stroke
            trackColor.setStroke()
            track.stroke()

            let clamped = min(1.0, max(0.02, frac))
            let arc = NSBezierPath()
            arc.appendArc(withCenter: center, radius: radius, startAngle: 90, endAngle: 90 - CGFloat(clamped * 360.0), clockwise: true)
            arc.lineWidth = stroke
            arc.lineCapStyle = .round
            color.setStroke()
            arc.stroke()
        }
    }
}

final class TokenMonitorSegmentedLEDMeter: NSView {
    var fraction: Double = 0 {
        didSet {
            if litSegmentCount(for: fraction) != lastRenderedLitCount { needsDisplay = true }
        }
    }
    var activeColor: NSColor? {
        didSet {
            if activeColor != lastRenderedColor { needsDisplay = true }
        }
    }
    private let segmentCount: Int
    private var lastRenderedLitCount: Int = -1
    private var lastRenderedColor: NSColor?

    init(segments: Int = 18) {
        self.segmentCount = max(6, segments)
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
    }

    required init?(coder: NSCoder) { nil }
    override var intrinsicContentSize: NSSize { NSSize(width: NSView.noIntrinsicMetric, height: 7.5) }

    private func litSegmentCount(for value: Double) -> Int {
        guard value.isFinite else { return 0 }
        let clamped = min(1.0, max(0.0, value))
        return clamped > 0.005 ? max(1, Int((clamped * Double(segmentCount)).rounded())) : 0
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        lastRenderedLitCount = -1
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        let litCount = litSegmentCount(for: fraction)
        lastRenderedLitCount = litCount
        lastRenderedColor = activeColor
        let dark = TokenMonitorPalette.isDark(effectiveAppearance)
        let gap: CGFloat = 2.5
        let totalGap = gap * CGFloat(segmentCount - 1)
        let segWidth = max(2.0, (bounds.width - totalGap) / CGFloat(segmentCount))
        let litColor = activeColor ?? TokenMonitorPalette.accent(dark)
        let offColor = dark ? NSColor.white.withAlphaComponent(0.085) : NSColor.black.withAlphaComponent(0.09)

        for i in 0..<segmentCount {
            let x = CGFloat(i) * (segWidth + gap)
            let rect = NSRect(x: x, y: 0, width: segWidth, height: bounds.height)
            (i < litCount ? litColor : offColor).setFill()
            NSBezierPath(roundedRect: rect, xRadius: 1.8, yRadius: 1.8).fill()
        }
    }
}

final class TokenMonitorTierBarView: NSView {
    var estimatedKWh: Double = 0 {
        didSet {
            if abs(estimatedKWh - lastRenderedKWh) > 0.25 { needsDisplay = true }
        }
    }
    var isTiered: Bool = true {
        didSet {
            if isTiered != lastRenderedTiered { needsDisplay = true }
        }
    }
    private var lastRenderedKWh: Double = -1
    private var lastRenderedTiered: Bool = true

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        translatesAutoresizingMaskIntoConstraints = false
    }

    required init?(coder: NSCoder) { nil }
    override var intrinsicContentSize: NSSize { NSSize(width: NSView.noIntrinsicMetric, height: 6.5) }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        lastRenderedKWh = -1
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        lastRenderedKWh = estimatedKWh
        lastRenderedTiered = isTiered
        let dark = TokenMonitorPalette.isDark(effectiveAppearance)
        let radius = bounds.height / 2
        let trackPath = NSBezierPath(roundedRect: bounds, xRadius: radius, yRadius: radius)
        TokenMonitorPalette.sunkenTrackFill(dark).setFill()
        trackPath.fill()

        let ceiling = 450.0
        let frac = min(1.0, max(0.02, estimatedKWh / ceiling))
        let fillWidth = max(bounds.height, bounds.width * CGFloat(frac))
        let fillRect = NSRect(x: 0, y: 0, width: min(bounds.width, fillWidth), height: bounds.height)
        let fillPath = NSBezierPath(roundedRect: fillRect, xRadius: radius, yRadius: radius)
        NSGraphicsContext.saveGraphicsState()
        fillPath.addClip()
        NSGradient(colors: [
            TokenMonitorPalette.accent(dark),
            TokenMonitorPalette.yellow(dark),
            TokenMonitorPalette.orange(dark)
        ])?.draw(in: bounds, angle: 0)
        NSGraphicsContext.restoreGraphicsState()

        if isTiered {
            // Tier 1 (220 kWh) & Tier 2 (400 kWh) reference ticks.
            let tickColor = dark ? NSColor.white.withAlphaComponent(0.45) : NSColor.black.withAlphaComponent(0.32)
            tickColor.setFill()
            for mark in [220.0 / ceiling, 400.0 / ceiling] {
                let x = (bounds.width * CGFloat(mark)).rounded()
                NSRect(x: x, y: 0, width: 1.0, height: bounds.height).fill()
            }
        }
    }
}

private final class SurfaceContainerBox: NSView {
    enum SurfaceKind {
        case liquidCard
        case heroAmber
        case subCell(highlighted: Bool)
        case precisionShell
    }

    private let kind: SurfaceKind
    private let radius: CGFloat

    init(kind: SurfaceKind, radius: CGFloat) {
        self.kind = kind
        self.radius = radius
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
    }

    required init?(coder: NSCoder) { nil }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        let dark = TokenMonitorPalette.isDark(effectiveAppearance)
        let rect = bounds.insetBy(dx: 0.5, dy: 0.5)
        switch kind {
        case .liquidCard:
            TokenMonitorPalette.drawLiquidGlassCard(in: rect, radius: radius, dark: dark, elevated: false, hovered: false)
        case .heroAmber:
            TokenMonitorPalette.drawHeroAmberGlassCard(in: rect, radius: radius, dark: dark)
        case .subCell(let highlighted):
            TokenMonitorPalette.drawSubCellFill(in: rect, radius: radius, dark: dark, highlighted: highlighted)
        case .precisionShell:
            TokenMonitorPalette.drawPrecisionShell(in: rect, radius: radius, dark: dark)
        }
    }
}

private final class HairlineDividerView: NSView {
    private let vertical: Bool
    init(vertical: Bool = false) {
        self.vertical = vertical
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
    }
    required init?(coder: NSCoder) { nil }
    override var intrinsicContentSize: NSSize {
        vertical ? NSSize(width: 1, height: NSView.noIntrinsicMetric) : NSSize(width: NSView.noIntrinsicMetric, height: 1)
    }
    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }
    override func draw(_ dirtyRect: NSRect) {
        let dark = TokenMonitorPalette.isDark(effectiveAppearance)
        TokenMonitorPalette.hairline(dark, strong: false).setFill()
        bounds.fill()
    }
}

// MARK: - Shared Formatting Helpers for Styled Dashboards

private struct FormattedModuleSummary {
    let title: String
    let primary: String
    let secondary: String
    let fraction: Double
    let color: NSColor
    let tooltip: String
}

private func tmFormatModuleSummary(
    _ module: SystemMonitorModule,
    snapshot: SystemMonitorReadings.Snapshot?,
    dark: Bool
) -> FormattedModuleSummary {
    let base = TokenMonitorPalette.moduleColor(module, dark: dark)
    let pending = snapshot == nil ? "读取中…" : "不可用"
    switch module {
    case .cpu:
        guard let cpu = snapshot?.cpu else {
            return FormattedModuleSummary(title: "CPU", primary: snapshot?.needsWarmup == true ? "采样中" : pending, secondary: "负载", fraction: 0, color: base, tooltip: "CPU 负载")
        }
        let total = Int((cpu.totalFraction * 100).rounded())
        let sys = Int((cpu.systemFraction * 100).rounded())
        let user = Int((cpu.userFraction * 100).rounded())
        return FormattedModuleSummary(
            title: "CPU",
            primary: "\(total)%",
            secondary: "用 \(user)% · 系 \(sys)%",
            fraction: cpu.totalFraction,
            color: TokenMonitorPalette.severityColor(fraction: cpu.totalFraction, base: base, dark: dark),
            tooltip: "CPU 总负载 \(total)%（用户 \(user)%，系统 \(sys)%）"
        )
    case .gpu:
        guard let gpu = snapshot?.gpu else {
            return FormattedModuleSummary(title: "GPU", primary: pending, secondary: "图形核心", fraction: 0, color: base, tooltip: "GPU 利用率")
        }
        let pct = Int((gpu.utilizationFraction * 100).rounded())
        let sub = gpu.tilerFraction.map { "Tiler \(Int(($0 * 100).rounded()))%" } ?? "图形核心"
        return FormattedModuleSummary(
            title: "GPU",
            primary: "\(pct)%",
            secondary: sub,
            fraction: gpu.utilizationFraction,
            color: TokenMonitorPalette.severityColor(fraction: gpu.utilizationFraction, base: base, dark: dark),
            tooltip: "GPU 利用率 \(pct)%"
        )
    case .memory:
        guard let mem = snapshot?.memory else {
            return FormattedModuleSummary(title: "内存", primary: pending, secondary: "物理内存", fraction: 0, color: base, tooltip: "物理内存")
        }
        let usedGB = Double(mem.usedBytes) / 1_073_741_824.0
        let totalGB = Double(mem.totalBytes) / 1_073_741_824.0
        let pct = Int((mem.fractionUsed * 100).rounded())
        return FormattedModuleSummary(
            title: "内存",
            primary: String(format: "%.1fG", usedGB),
            secondary: String(format: "共 %.0fG · %d%%", totalGB, pct),
            fraction: mem.fractionUsed,
            color: TokenMonitorPalette.severityColor(fraction: mem.fractionUsed, base: base, dark: dark),
            tooltip: "内存已用 \(SystemMonitorFormatter.formatMemory(used: mem.usedBytes, total: mem.totalBytes))（\(pct)%）"
        )
    case .fansAndSensors:
        guard let sensors = snapshot?.fansAndSensors else {
            return FormattedModuleSummary(title: "散热", primary: pending, secondary: "风扇/温度", fraction: 0, color: base, tooltip: "风扇转速与温度")
        }
        let tempText = sensors.cpuTemperatureCelsius.map(SystemMonitorFormatter.formatTemperature)
        let tempFrac = sensors.cpuTemperatureCelsius.map { min(1, max(0.05, ($0 - 28.0) / 72.0)) } ?? 0
        switch sensors.fans {
        case .speeds(let readings):
            let maxRPM = readings.compactMap(\.actualRPM).max()
            let rpmStr = maxRPM.map { "\(SystemMonitorFormatter.formatInteger($0)) RPM" } ?? "—"
            let fanFrac = readings.compactMap(\.fraction).max() ?? tempFrac
            let primary = tempText ?? rpmStr
            let secondary = tempText != nil ? rpmStr : (readings.count > 1 ? "\(readings.count) 把风扇" : "单风扇")
            return FormattedModuleSummary(
                title: "散热",
                primary: primary,
                secondary: secondary,
                fraction: max(fanFrac, tempFrac),
                color: TokenMonitorPalette.severityColor(fraction: max(fanFrac, tempFrac), base: base, dark: dark),
                tooltip: "\(SystemMonitorFormatter.formatRPM(readings))\(tempText.map { " · CPU \($0)" } ?? "")"
            )
        case .fanless:
            return FormattedModuleSummary(title: "散热", primary: tempText ?? "无风扇", secondary: "被动散热", fraction: tempFrac, color: base, tooltip: "无风扇设备")
        case .unavailable:
            return FormattedModuleSummary(title: "散热", primary: tempText ?? "不可用", secondary: "传感器", fraction: tempFrac, color: base, tooltip: "未能读取风扇传感器")
        }
    case .storage:
        guard let storage = snapshot?.storage else {
            return FormattedModuleSummary(title: "储存", primary: pending, secondary: "启动盘", fraction: 0, color: base, tooltip: "启动盘储存")
        }
        let avail = SystemMonitorFormatter.formatBytes(storage.availableBytes, style: .file)
        let usedPct = Int((storage.fractionUsed * 100).rounded())
        return FormattedModuleSummary(
            title: "储存",
            primary: "余 \(avail)",
            secondary: "已用 \(usedPct)% · \(SystemMonitorFormatter.formatStorageTotal(storage.totalBytes))",
            fraction: storage.fractionUsed,
            color: TokenMonitorPalette.severityColor(fraction: storage.fractionUsed, base: base, dark: dark),
            tooltip: "\(avail) 可用 · \(SystemMonitorFormatter.formatStorageTotal(storage.totalBytes))（已用 \(usedPct)%）"
        )
    case .network:
        guard let net = snapshot?.network else {
            return FormattedModuleSummary(title: "网络", primary: snapshot?.needsWarmup == true ? "采样中" : pending, secondary: "实时速率", fraction: 0, color: base, tooltip: "实时网络")
        }
        let down = SystemMonitorFormatter.formatRate(net.downloadBytesPerSecond, compact: true)
        let up = SystemMonitorFormatter.formatRate(net.uploadBytesPerSecond, compact: true)
        return FormattedModuleSummary(
            title: net.interfaceName ?? "网络",
            primary: "↓ \(down)",
            secondary: "↑ \(up)",
            fraction: net.downloadBytesPerSecond > 128 ? 0.45 : 0,
            color: base,
            tooltip: "下行 \(down) · 上行 \(up)"
        )
    case .battery:
        guard let bat = snapshot?.battery else {
            return FormattedModuleSummary(title: "电池", primary: pending, secondary: "电源", fraction: 0, color: base, tooltip: "电源与电池")
        }
        let f = SystemMonitorFormatter.formatBattery(bat)
        let frac: Double
        if case let .present(info) = bat { frac = Double(info.percentage) / 100.0 } else { frac = 1.0 }
        return FormattedModuleSummary(title: "电池", primary: f.primary, secondary: f.badge, fraction: frac, color: base, tooltip: "电池：\(f.primary)（\(f.badge)）")
    case .bluetooth:
        switch snapshot?.bluetooth {
        case .connected(let names):
            let primary = names.isEmpty ? "无设备" : "已连 \(names.count) 台"
            let secondary = names.isEmpty ? "蓝牙" : names.joined(separator: "、")
            return FormattedModuleSummary(title: "蓝牙", primary: primary, secondary: secondary, fraction: 0, color: base, tooltip: secondary)
        case .unavailable:
            return FormattedModuleSummary(title: "蓝牙", primary: "不可用", secondary: "蓝牙", fraction: 0, color: base, tooltip: "蓝牙不可用")
        case nil:
            return FormattedModuleSummary(title: "蓝牙", primary: pending, secondary: "蓝牙", fraction: 0, color: base, tooltip: "蓝牙")
        }
    case .timeZones:
        guard let tz = snapshot?.timeZones else {
            return FormattedModuleSummary(title: "时区", primary: pending, secondary: "对比时钟", fraction: 0, color: base, tooltip: "多时区")
        }
        return FormattedModuleSummary(title: "时区", primary: tz.localTime, secondary: "\(tz.comparisonName) \(tz.comparisonTime)", fraction: 0, color: base, tooltip: "本地 \(tz.localTime) · \(tz.comparisonName) \(tz.comparisonTime)")
    case .power:
        guard let p = snapshot?.power else {
            return FormattedModuleSummary(title: "功耗", primary: pending, secondary: "用电", fraction: 0, color: base, tooltip: "功耗与电费")
        }
        let w = p.primaryWatts.map { SystemMonitorFormatter.formatWatts($0) } ?? "—"
        let b = p.billingSummary
        return FormattedModuleSummary(
            title: "功耗",
            primary: w,
            secondary: "预计 \(SystemMonitorFormatter.formatMonthlyKWh(b.estimatedMonthWh, compact: true))·\(SystemMonitorFormatter.formatCurrency(b.estimatedMonthCost, compact: true))",
            fraction: min(1.0, (p.primaryWatts ?? 0) / 150.0),
            color: base,
            tooltip: "实时功耗 \(w)"
        )
    }
}

private func tmSetText(_ label: NSTextField, _ value: String) {
    if label.stringValue != value {
        label.stringValue = value
    }
}

// MARK: - Unified Multi-Style Dashboard Content Renderer (A: Bento / B: Precision / C: Rings)

final class StyledMonitorBoardView: NSView {
    enum Presentation {
        case dashboard
        case hoverHUD
    }

    private let presentation: Presentation
    private var currentStyle: SystemMonitorDashboardStyle = .bento
    private var currentModules: [SystemMonitorModule] = []
    private var lastSnapshot: SystemMonitorReadings.Snapshot?
    private var lastHistory = SystemMonitorReadings.History()
    private var lastFallbackBilling: SystemMonitorReadings.EnergyBillingSummary?
    private let rootStack = NSStackView()

    // Live updatable bindings (rebuilt only when style or enabled module list changes)
    private var updateHandlers: [(SystemMonitorReadings.Snapshot?, SystemMonitorReadings.History, SystemMonitorReadings.EnergyBillingSummary?, Bool) -> Void] = []
    private var appearanceRefreshHandlers: [(Bool) -> Void] = []

    init(presentation: Presentation) {
        self.presentation = presentation
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        rootStack.orientation = .vertical
        rootStack.alignment = .leading
        rootStack.spacing = presentation == .dashboard ? 4 : 6
        rootStack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(rootStack)
        NSLayoutConstraint.activate([
            rootStack.leadingAnchor.constraint(equalTo: leadingAnchor),
            rootStack.trailingAnchor.constraint(equalTo: trailingAnchor),
            rootStack.topAnchor.constraint(equalTo: topAnchor),
            rootStack.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
    }

    required init?(coder: NSCoder) { nil }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        refreshAppearance()
    }

    func refreshAppearance() {
        let dark = TokenMonitorPalette.isDark(effectiveAppearance)
        for handler in appearanceRefreshHandlers {
            handler(dark)
        }
        // Re-apply snapshot-driven gauge/icon colors so severity-colored rings and LED meters
        // immediately pick up the new dark/light RGB palette without waiting for the next sample.
        for handler in updateHandlers {
            handler(lastSnapshot, lastHistory, lastFallbackBilling, dark)
        }
        needsDisplay = true
    }

    @discardableResult
    func update(
        style: SystemMonitorDashboardStyle,
        modules: [SystemMonitorModule],
        snapshot: SystemMonitorReadings.Snapshot?,
        history: SystemMonitorReadings.History,
        fallbackBilling: SystemMonitorReadings.EnergyBillingSummary? = nil
    ) -> Bool {
        let structureChanged = (style != currentStyle) || (modules != currentModules)
        if structureChanged {
            currentStyle = style
            currentModules = modules
            rebuild(style: style, modules: modules)
        }
        lastSnapshot = snapshot
        lastHistory = history
        lastFallbackBilling = fallbackBilling
        let dark = TokenMonitorPalette.isDark(effectiveAppearance)
        if structureChanged {
            for handler in appearanceRefreshHandlers {
                handler(dark)
            }
        }
        for handler in updateHandlers {
            handler(snapshot, history, fallbackBilling, dark)
        }
        return structureChanged
    }

    private func rebuild(style: SystemMonitorDashboardStyle, modules: [SystemMonitorModule]) {
        for view in rootStack.arrangedSubviews {
            rootStack.removeArrangedSubview(view)
            view.removeFromSuperview()
        }
        updateHandlers.removeAll()
        appearanceRefreshHandlers.removeAll()
        guard !modules.isEmpty else { return }

        switch style {
        case .bento:
            buildBento(modules: modules)
        case .precision:
            buildPrecision(modules: modules)
        case .rings:
            buildRings(modules: modules)
        }
    }

    // MARK: Scheme A · Apple Bento Liquid Glass

    private func buildBento(modules: [SystemMonitorModule]) {
        let moduleSet = Set(modules)
        if moduleSet.contains(.power) {
            let hero = presentation == .dashboard ? makeBentoPowerHeroDashboard() : makeBentoPowerHeroHUD()
            rootStack.addArrangedSubview(hero)
            hero.widthAnchor.constraint(equalTo: rootStack.widthAnchor).isActive = true
        }

        let nonPower = modules.filter { $0 != .power }
        if presentation == .dashboard && nonPower.count <= 4 {
            if !nonPower.isEmpty {
                addBalancedRows(items: nonPower, columns: nonPower.count, spacing: 6) { module in
                    makeBentoRingCard(module: module)
                }
            }
            return
        }

        let coreOrdered: [SystemMonitorModule] = [.cpu, .gpu, .memory, .fansAndSensors].filter { moduleSet.contains($0) }
        if !coreOrdered.isEmpty {
            let cols = presentation == .dashboard ? coreOrdered.count : min(2, coreOrdered.count)
            addBalancedRows(items: coreOrdered, columns: cols, spacing: 6) { module in
                makeBentoRingCard(module: module)
            }
        }

        let secondaryOrdered: [SystemMonitorModule] = [.storage, .network, .battery, .bluetooth, .timeZones].filter { moduleSet.contains($0) }
        if !secondaryOrdered.isEmpty {
            if presentation == .dashboard {
                let cols = min(3, secondaryOrdered.count)
                addBalancedRows(items: secondaryOrdered, columns: cols, spacing: 6) { module in
                    makeCompactCapsuleRow(module: module)
                }
            } else {
                let listBox = makeGroupedCompactList(modules: secondaryOrdered)
                rootStack.addArrangedSubview(listBox)
                listBox.widthAnchor.constraint(equalTo: rootStack.widthAnchor).isActive = true
            }
        }
    }

    private func makeBentoPowerHeroDashboard() -> NSView {
        let box = SurfaceContainerBox(kind: .heroAmber, radius: 11)

        let wattsLabel = tmMakeLabel("⚡ —", size: 14.5, weight: .bold, monospaced: true)
        wattsLabel.translatesAutoresizingMaskIntoConstraints = false
        wattsLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        wattsLabel.setContentHuggingPriority(.required, for: .horizontal)
        let spark = TokenMonitorSparklineView()
        spark.translatesAutoresizingMaskIntoConstraints = false
        spark.setContentHuggingPriority(.required, for: .horizontal)

        let todayCell = makeInlineBillPill(prefix: "今日", highlighted: false)
        let monthCell = makeInlineBillPill(prefix: "本月", highlighted: false)
        let estCell = makeInlineBillPill(prefix: "预计", highlighted: true)

        let billRow = NSStackView(views: [todayCell.view, monthCell.view, estCell.view])
        billRow.orientation = .horizontal
        billRow.distribution = .fillEqually
        billRow.spacing = 5
        billRow.setHuggingPriority(.required, for: .horizontal)
        billRow.translatesAutoresizingMaskIntoConstraints = false

        let topSplit = NSView()
        topSplit.translatesAutoresizingMaskIntoConstraints = false
        topSplit.addSubview(wattsLabel)
        topSplit.addSubview(spark)
        topSplit.addSubview(billRow)

        let tierBar = TokenMonitorTierBarView()

        let stack = NSStackView(views: [topSplit, tierBar])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 4
        stack.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(stack)

        NSLayoutConstraint.activate([
            spark.widthAnchor.constraint(equalToConstant: 40),
            spark.heightAnchor.constraint(equalToConstant: 14),
            wattsLabel.leadingAnchor.constraint(equalTo: topSplit.leadingAnchor),
            wattsLabel.centerYAnchor.constraint(equalTo: topSplit.centerYAnchor),
            spark.leadingAnchor.constraint(equalTo: wattsLabel.trailingAnchor, constant: 7),
            spark.centerYAnchor.constraint(equalTo: topSplit.centerYAnchor),
            billRow.leadingAnchor.constraint(greaterThanOrEqualTo: spark.trailingAnchor, constant: 8),
            billRow.trailingAnchor.constraint(equalTo: topSplit.trailingAnchor),
            billRow.topAnchor.constraint(equalTo: topSplit.topAnchor),
            billRow.bottomAnchor.constraint(equalTo: topSplit.bottomAnchor),
            tierBar.heightAnchor.constraint(equalToConstant: 4),
            stack.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 9),
            stack.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -9),
            stack.topAnchor.constraint(equalTo: box.topAnchor, constant: 5),
            stack.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -5),
            topSplit.widthAnchor.constraint(equalTo: stack.widthAnchor),
            tierBar.widthAnchor.constraint(equalTo: stack.widthAnchor)
        ])

        appearanceRefreshHandlers.append { dark in
            wattsLabel.textColor = TokenMonitorPalette.yellow(dark)
            todayCell.refreshColor(dark, TokenMonitorPalette.accent(dark))
            monthCell.refreshColor(dark, TokenMonitorPalette.blue(dark))
            estCell.refreshColor(dark, TokenMonitorPalette.yellow(dark))
        }

        updateHandlers.append { snapshot, history, fallbackBilling, dark in
            let power = snapshot?.power
            let billing = power?.billingSummary ?? fallbackBilling
            let wStr = power?.primaryWatts.map { SystemMonitorFormatter.formatWatts($0) }
            if let wStr {
                tmSetText(wattsLabel, "⚡ \(wStr)")
            } else {
                tmSetText(wattsLabel, snapshot?.needsWarmup == true ? "⚡ 采样中" : "⚡ —")
            }

            if power != nil && history.powerWatts.count >= 2 {
                spark.values = history.powerWatts
                spark.maxValue = max(history.powerWatts.max() ?? 65.0, 65.0)
                spark.lineColor = TokenMonitorPalette.yellow(dark)
                if spark.isHidden { spark.isHidden = false }
            } else {
                spark.values = []
                if !spark.isHidden { spark.isHidden = true }
            }

            if let b = billing {
                let isTiered = b.billingPlan.mode == .residentialTiered
                tmSetText(todayCell.valueLabel, "今日 \(SystemMonitorFormatter.formatMonthlyKWh(b.todayWh, compact: true)) \(SystemMonitorFormatter.formatCurrency(b.todayCost, compact: true))")
                tmSetText(monthCell.valueLabel, "本月 \(SystemMonitorFormatter.formatMonthlyKWh(b.monthWh, compact: true)) \(SystemMonitorFormatter.formatCurrency(b.monthCost, compact: true))")
                tmSetText(estCell.valueLabel, "预计 \(SystemMonitorFormatter.formatMonthlyKWh(b.estimatedMonthWh, compact: true)) \(SystemMonitorFormatter.formatCurrency(b.estimatedMonthCost, compact: true))")
                tierBar.isTiered = isTiered
                tierBar.estimatedKWh = b.estimatedMonthKWh
                let tierInfo = isTiered ? "民用阶梯（一档 220° / 二档 400° / 预计第\(b.estimatedTier)档）" : b.billingPlan.shortDescription
                box.toolTip = "实时功耗 \(wStr ?? "—") · 今日 \(SystemMonitorFormatter.formatEnergyKWh(b.todayWh)) (\(SystemMonitorFormatter.formatCurrency(b.todayCost))) · 本月 \(SystemMonitorFormatter.formatMonthlyKWh(b.monthWh)) (\(SystemMonitorFormatter.formatCurrency(b.monthCost))) · 预计月用 \(SystemMonitorFormatter.formatMonthlyKWh(b.estimatedMonthWh)) (\(SystemMonitorFormatter.formatCurrency(b.estimatedMonthCost))) · \(tierInfo)"
            } else {
                tmSetText(todayCell.valueLabel, "今日 —")
                tmSetText(monthCell.valueLabel, "本月 —")
                tmSetText(estCell.valueLabel, "预计 —")
                tierBar.isTiered = true
                tierBar.estimatedKWh = 0
                box.toolTip = "功耗与电费"
            }
        }

        return box
    }

    private func makeInlineBillPill(prefix: String, highlighted: Bool) -> (view: NSView, valueLabel: NSTextField, refreshColor: (Bool, NSColor) -> Void) {
        let cell = SurfaceContainerBox(kind: .subCell(highlighted: highlighted), radius: 7)
        cell.setContentHuggingPriority(.init(rawValue: 100), for: .horizontal)
        let valueLabel = tmMakeLabel("\(prefix) —", size: 9.5, weight: highlighted ? .bold : .semibold, monospaced: true)
        valueLabel.alignment = .center
        valueLabel.setContentHuggingPriority(.init(rawValue: 100), for: .horizontal)
        valueLabel.translatesAutoresizingMaskIntoConstraints = false
        cell.addSubview(valueLabel)
        NSLayoutConstraint.activate([
            valueLabel.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 5),
            valueLabel.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -5),
            valueLabel.topAnchor.constraint(equalTo: cell.topAnchor, constant: 3.5),
            valueLabel.bottomAnchor.constraint(equalTo: cell.bottomAnchor, constant: -3.5)
        ])
        let refresh: (Bool, NSColor) -> Void = { dark, accentColor in
            valueLabel.textColor = highlighted ? accentColor : TokenMonitorPalette.numberText(dark)
        }
        return (cell, valueLabel, refresh)
    }

    private func makeCompactBillCell(title: String, highlighted: Bool) -> (view: NSView, valueLabel: NSTextField, refreshColor: (Bool, NSColor) -> Void) {
        let cell = SurfaceContainerBox(kind: .subCell(highlighted: highlighted), radius: 8)
        let titleLabel = tmMakeLabel(title, size: 9.5, weight: highlighted ? .semibold : .regular)
        let valueLabel = tmMakeLabel("—", size: 10.5, weight: highlighted ? .bold : .semibold, monospaced: true)
        let stack = NSStackView(views: [titleLabel, valueLabel])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 1
        stack.translatesAutoresizingMaskIntoConstraints = false
        cell.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 7),
            stack.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -7),
            stack.topAnchor.constraint(equalTo: cell.topAnchor, constant: 4.5),
            stack.bottomAnchor.constraint(equalTo: cell.bottomAnchor, constant: -4.5)
        ])
        let refresh: (Bool, NSColor) -> Void = { dark, accentColor in
            titleLabel.textColor = highlighted ? TokenMonitorPalette.yellow(dark) : TokenMonitorPalette.muted(dark)
            valueLabel.textColor = highlighted ? accentColor : TokenMonitorPalette.numberText(dark)
        }
        return (cell, valueLabel, refresh)
    }

    private func makeBentoPowerHeroHUD() -> NSView {
        let box = SurfaceContainerBox(kind: .heroAmber, radius: 14)
        let titleLabel = tmMakeLabel("⚡ 功耗与民用电费", size: 11, weight: .semibold)
        let wattsLabel = tmMakeLabel("—", size: 20, weight: .bold, monospaced: true)
        let spark = TokenMonitorSparklineView()
        spark.translatesAutoresizingMaskIntoConstraints = false

        let topRow = NSStackView(views: [wattsLabel, NSView(), spark])
        topRow.orientation = .horizontal
        topRow.alignment = .centerY

        let monthCell = makeBillMetricCell(title: "本月已用", highlighted: false)
        let estCell = makeBillMetricCell(title: "本月预计", highlighted: true)
        let billRow = NSStackView(views: [monthCell.view, estCell.view])
        billRow.orientation = .horizontal
        billRow.distribution = .fillEqually
        billRow.spacing = 6

        let todayFoot = tmMakeLabel("今日 —", size: 10, weight: .regular, monospaced: true)

        let stack = NSStackView(views: [titleLabel, topRow, billRow, todayFoot])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 6
        stack.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(stack)

        NSLayoutConstraint.activate([
            spark.widthAnchor.constraint(equalToConstant: 72),
            spark.heightAnchor.constraint(equalToConstant: 20),
            stack.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 11),
            stack.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -11),
            stack.topAnchor.constraint(equalTo: box.topAnchor, constant: 9),
            stack.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -9),
            topRow.widthAnchor.constraint(equalTo: stack.widthAnchor),
            billRow.widthAnchor.constraint(equalTo: stack.widthAnchor)
        ])

        appearanceRefreshHandlers.append { dark in
            titleLabel.textColor = TokenMonitorPalette.yellow(dark)
            wattsLabel.textColor = TokenMonitorPalette.numberText(dark)
            todayFoot.textColor = TokenMonitorPalette.muted(dark)
            monthCell.refreshColor(dark, TokenMonitorPalette.blue(dark))
            estCell.refreshColor(dark, TokenMonitorPalette.yellow(dark))
        }

        updateHandlers.append { snapshot, history, fallbackBilling, dark in
            let power = snapshot?.power
            let billing = power?.billingSummary ?? fallbackBilling
            if let w = power?.primaryWatts {
                tmSetText(wattsLabel, SystemMonitorFormatter.formatWatts(w))
            } else {
                tmSetText(wattsLabel, snapshot?.needsWarmup == true ? "采样中…" : "—")
            }

            if power != nil && history.powerWatts.count >= 2 {
                spark.values = history.powerWatts
                spark.maxValue = max(history.powerWatts.max() ?? 65.0, 65.0)
                spark.lineColor = TokenMonitorPalette.yellow(dark)
                if spark.isHidden { spark.isHidden = false }
            } else {
                spark.values = []
                if !spark.isHidden { spark.isHidden = true }
            }

            if let b = billing {
                tmSetText(titleLabel, "⚡ 功耗 · \(b.billingPlan.mode.title)")
                tmSetText(monthCell.kwhLabel, SystemMonitorFormatter.formatMonthlyKWh(b.monthWh, compact: true))
                tmSetText(monthCell.costLabel, SystemMonitorFormatter.formatCurrency(b.monthCost))
                tmSetText(estCell.kwhLabel, SystemMonitorFormatter.formatMonthlyKWh(b.estimatedMonthWh, compact: true))
                tmSetText(estCell.costLabel, SystemMonitorFormatter.formatCurrency(b.estimatedMonthCost))
                tmSetText(todayFoot, "今日 \(SystemMonitorFormatter.formatEnergyShort(b.todayWh)) (\(SystemMonitorFormatter.formatCurrency(b.todayCost))) · 预计第\(b.estimatedTier)档")
            } else {
                tmSetText(titleLabel, "⚡ 功耗与民用电")
                tmSetText(monthCell.kwhLabel, "—")
                tmSetText(monthCell.costLabel, "¥0.00")
                tmSetText(estCell.kwhLabel, "—")
                tmSetText(estCell.costLabel, "¥0.00")
                tmSetText(todayFoot, "今日 —")
            }
        }

        return box
    }

    private func makeBillMetricCell(title: String, highlighted: Bool) -> (view: NSView, kwhLabel: NSTextField, costLabel: NSTextField, refreshColor: (Bool, NSColor) -> Void) {
        let cell = SurfaceContainerBox(kind: .subCell(highlighted: highlighted), radius: 10)
        let titleLabel = tmMakeLabel(title, size: 9.5, weight: highlighted ? .semibold : .regular)
        let kwhLabel = tmMakeLabel("—", size: 12, weight: .bold, monospaced: true)
        let costLabel = tmMakeLabel("¥0.00", size: 10.5, weight: highlighted ? .bold : .semibold, monospaced: true)
        let stack = NSStackView(views: [titleLabel, kwhLabel, costLabel])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 1.5
        stack.translatesAutoresizingMaskIntoConstraints = false
        cell.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 8),
            stack.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -8),
            stack.topAnchor.constraint(equalTo: cell.topAnchor, constant: 6),
            stack.bottomAnchor.constraint(equalTo: cell.bottomAnchor, constant: -6)
        ])
        let refresh: (Bool, NSColor) -> Void = { dark, costColor in
            titleLabel.textColor = highlighted ? TokenMonitorPalette.yellow(dark) : TokenMonitorPalette.muted(dark)
            kwhLabel.textColor = TokenMonitorPalette.numberText(dark)
            costLabel.textColor = costColor
        }
        return (cell, kwhLabel, costLabel, refresh)
    }

    private func makeBentoRingCard(module: SystemMonitorModule) -> NSView {
        let box = SurfaceContainerBox(kind: .liquidCard, radius: 10)
        let titleLabel = tmMakeLabel(module.shortTitle, size: 9.5, weight: .medium)
        titleLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        titleLabel.setContentHuggingPriority(.required, for: .horizontal)
        let valLabel = tmMakeLabel("—", size: presentation == .dashboard ? 12 : 12, weight: .bold, monospaced: true)
        valLabel.setContentCompressionResistancePriority(.defaultHigh, for: .horizontal)
        let subLabel = tmMakeLabel("", size: 9, weight: .regular, monospaced: true)
        let ring = TokenMonitorRingGaugeView(diameter: 24, strokeWidth: 2.8)
        let showsRing = (module == .cpu || module == .gpu || module == .memory || module == .fansAndSensors || module == .storage || module == .battery)
        ring.isHidden = !showsRing

        let headlineRow = NSStackView(views: [titleLabel, valLabel, NSView()])
        headlineRow.orientation = .horizontal
        headlineRow.alignment = .lastBaseline
        headlineRow.spacing = 4

        let leftStack = NSStackView(views: [headlineRow, subLabel])
        leftStack.orientation = .vertical
        leftStack.alignment = .leading
        leftStack.spacing = 1.5

        let row = NSStackView(views: showsRing ? [leftStack, NSView(), ring] : [leftStack, NSView()])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 4
        row.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(row)

        NSLayoutConstraint.activate([
            row.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 8),
            row.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -8),
            row.topAnchor.constraint(equalTo: box.topAnchor, constant: 4.5),
            row.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -4.5),
            headlineRow.widthAnchor.constraint(equalTo: leftStack.widthAnchor),
            subLabel.widthAnchor.constraint(equalTo: leftStack.widthAnchor)
        ])

        appearanceRefreshHandlers.append { dark in
            titleLabel.textColor = TokenMonitorPalette.muted(dark)
            valLabel.textColor = TokenMonitorPalette.numberText(dark)
            subLabel.textColor = TokenMonitorPalette.muted(dark)
        }

        updateHandlers.append { snapshot, _, _, dark in
            let s = tmFormatModuleSummary(module, snapshot: snapshot, dark: dark)
            tmSetText(titleLabel, s.title)
            tmSetText(valLabel, s.primary)
            tmSetText(subLabel, s.secondary)
            ring.fraction = s.fraction
            ring.ringColor = s.color
            if box.toolTip != s.tooltip { box.toolTip = s.tooltip }
        }
        return box
    }

    private func makeCompactCapsuleRow(module: SystemMonitorModule) -> NSView {
        let box = SurfaceContainerBox(kind: .liquidCard, radius: 10)
        let icon = tmMakeIconView(symbolName: module.symbolName, pointSize: 10.5)
        let titleLabel = tmMakeLabel(module.shortTitle, size: 10.5, weight: .medium)
        let valLabel = tmMakeLabel("—", size: 11, weight: .semibold, monospaced: true)
        valLabel.alignment = .right
        valLabel.setContentCompressionResistancePriority(.defaultHigh, for: .horizontal)

        let row = NSStackView(views: [icon, titleLabel, NSView(), valLabel])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 5
        row.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(row)

        NSLayoutConstraint.activate([
            icon.widthAnchor.constraint(equalToConstant: 12),
            icon.heightAnchor.constraint(equalToConstant: 12),
            row.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 9),
            row.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -9),
            row.topAnchor.constraint(equalTo: box.topAnchor, constant: 6),
            row.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -6)
        ])

        appearanceRefreshHandlers.append { dark in
            titleLabel.textColor = TokenMonitorPalette.muted(dark)
            valLabel.textColor = TokenMonitorPalette.numberText(dark)
            icon.contentTintColor = TokenMonitorPalette.moduleColor(module, dark: dark)
        }

        updateHandlers.append { snapshot, _, _, dark in
            let s = tmFormatModuleSummary(module, snapshot: snapshot, dark: dark)
            tmSetText(titleLabel, s.title)
            let compactVal = (module == .network && !s.secondary.isEmpty && s.primary.hasPrefix("↓"))
                ? "\(s.primary) · \(s.secondary)"
                : s.primary
            tmSetText(valLabel, compactVal)
            if box.toolTip != s.tooltip { box.toolTip = s.tooltip }
        }
        return box
    }

    private func makeGroupedCompactList(modules: [SystemMonitorModule]) -> NSView {
        let box = SurfaceContainerBox(kind: .liquidCard, radius: 12)
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 5
        stack.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 10),
            stack.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -10),
            stack.topAnchor.constraint(equalTo: box.topAnchor, constant: 8),
            stack.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -8)
        ])

        for module in modules {
            let left = tmMakeLabel(module.title, size: 10.5, weight: .medium)
            let right = tmMakeLabel("—", size: 10.5, weight: .semibold, monospaced: true)
            right.alignment = .right
            let row = NSStackView(views: [left, NSView(), right])
            row.orientation = .horizontal
            row.alignment = .centerY
            stack.addArrangedSubview(row)
            row.widthAnchor.constraint(equalTo: stack.widthAnchor).isActive = true

            appearanceRefreshHandlers.append { dark in
                left.textColor = TokenMonitorPalette.muted(dark)
                right.textColor = TokenMonitorPalette.numberText(dark)
            }
            updateHandlers.append { snapshot, _, _, dark in
                let s = tmFormatModuleSummary(module, snapshot: snapshot, dark: dark)
                tmSetText(left, s.title)
                let val = (module == .network && s.primary.hasPrefix("↓")) ? "\(s.primary) · \(s.secondary)" : (module == .timeZones ? "\(s.primary) · \(s.secondary)" : s.primary)
                tmSetText(right, val)
                if row.toolTip != s.tooltip { row.toolTip = s.tooltip }
            }
        }
        return box
    }

    // MARK: Scheme B · Precision Studio Telemetry (Hairline Grid + Segmented LEDs)

    private func buildPrecision(modules: [SystemMonitorModule]) {
        let moduleSet = Set(modules)
        let shell = SurfaceContainerBox(kind: .precisionShell, radius: 14)
        let mainVert = NSStackView()
        mainVert.orientation = .vertical
        mainVert.alignment = .leading
        mainVert.spacing = 0
        mainVert.translatesAutoresizingMaskIntoConstraints = false
        shell.addSubview(mainVert)
        NSLayoutConstraint.activate([
            mainVert.leadingAnchor.constraint(equalTo: shell.leadingAnchor),
            mainVert.trailingAnchor.constraint(equalTo: shell.trailingAnchor),
            mainVert.topAnchor.constraint(equalTo: shell.topAnchor),
            mainVert.bottomAnchor.constraint(equalTo: shell.bottomAnchor)
        ])

        let coreOrdered: [SystemMonitorModule] = [.cpu, .gpu, .memory, .fansAndSensors].filter { moduleSet.contains($0) }
        let hasPower = moduleSet.contains(.power)

        if presentation == .dashboard {
            if !coreOrdered.isEmpty && hasPower {
                let leftChamber = makePrecisionComputeChamber(modules: coreOrdered, segments: 18)
                let divider = HairlineDividerView(vertical: true)
                let rightChamber = makePrecisionEnergyChamber()
                let split = NSStackView(views: [leftChamber, divider, rightChamber])
                split.orientation = .horizontal
                split.alignment = .top
                split.spacing = 0
                mainVert.addArrangedSubview(split)
                NSLayoutConstraint.activate([
                    split.widthAnchor.constraint(equalTo: mainVert.widthAnchor),
                    leftChamber.widthAnchor.constraint(equalTo: rightChamber.widthAnchor, multiplier: 1.18),
                    divider.heightAnchor.constraint(equalTo: split.heightAnchor)
                ])
            } else if !coreOrdered.isEmpty {
                let leftChamber = makePrecisionComputeChamber(modules: coreOrdered, segments: 24)
                mainVert.addArrangedSubview(leftChamber)
                leftChamber.widthAnchor.constraint(equalTo: mainVert.widthAnchor).isActive = true
            } else if hasPower {
                let rightChamber = makePrecisionEnergyChamber()
                mainVert.addArrangedSubview(rightChamber)
                rightChamber.widthAnchor.constraint(equalTo: mainVert.widthAnchor).isActive = true
            }
        } else {
            // Hover HUD vertical precision chambers
            if hasPower {
                let energyTop = makePrecisionEnergyHUDHeader()
                mainVert.addArrangedSubview(energyTop)
                energyTop.widthAnchor.constraint(equalTo: mainVert.widthAnchor).isActive = true
            }
            if !coreOrdered.isEmpty {
                if hasPower {
                    let h = HairlineDividerView(vertical: false)
                    mainVert.addArrangedSubview(h)
                    h.widthAnchor.constraint(equalTo: mainVert.widthAnchor).isActive = true
                }
                let compute = makePrecisionComputeChamber(modules: coreOrdered, segments: 16)
                mainVert.addArrangedSubview(compute)
                compute.widthAnchor.constraint(equalTo: mainVert.widthAnchor).isActive = true
            }
        }

        let secondaryOrdered: [SystemMonitorModule] = [.storage, .network, .battery, .bluetooth, .timeZones].filter { moduleSet.contains($0) }
        if !secondaryOrdered.isEmpty {
            if !coreOrdered.isEmpty || hasPower {
                let h = HairlineDividerView(vertical: false)
                mainVert.addArrangedSubview(h)
                h.widthAnchor.constraint(equalTo: mainVert.widthAnchor).isActive = true
            }
            let footer = makePrecisionFooterStrip(modules: secondaryOrdered)
            mainVert.addArrangedSubview(footer)
            footer.widthAnchor.constraint(equalTo: mainVert.widthAnchor).isActive = true
        }

        rootStack.addArrangedSubview(shell)
        shell.widthAnchor.constraint(equalTo: rootStack.widthAnchor).isActive = true
    }

    private func makePrecisionComputeChamber(modules: [SystemMonitorModule], segments: Int) -> NSView {
        let container = NSView()
        container.translatesAutoresizingMaskIntoConstraints = false
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 7
        stack.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(stack)

        let sectionHeader = tmMakeLabel("COMPUTE & THERMAL", size: 9.5, weight: .semibold, monospaced: true)
        stack.addArrangedSubview(sectionHeader)
        appearanceRefreshHandlers.append { dark in
            sectionHeader.textColor = TokenMonitorPalette.muted(dark)
        }

        for module in modules {
            let nameLabel = tmMakeLabel(module.title, size: 10.5, weight: .medium)
            let valLabel = tmMakeLabel("—", size: 11, weight: .semibold, monospaced: true)
            valLabel.alignment = .right
            let top = NSStackView(views: [nameLabel, NSView(), valLabel])
            top.orientation = .horizontal
            top.alignment = .centerY

            let led = TokenMonitorSegmentedLEDMeter(segments: segments)
            let item = NSStackView(views: [top, led])
            item.orientation = .vertical
            item.alignment = .leading
            item.spacing = 3
            stack.addArrangedSubview(item)
            NSLayoutConstraint.activate([
                item.widthAnchor.constraint(equalTo: stack.widthAnchor),
                top.widthAnchor.constraint(equalTo: item.widthAnchor),
                led.widthAnchor.constraint(equalTo: item.widthAnchor)
            ])

            appearanceRefreshHandlers.append { dark in
                nameLabel.textColor = TokenMonitorPalette.text(dark)
                valLabel.textColor = TokenMonitorPalette.numberText(dark)
            }
            updateHandlers.append { snapshot, _, _, dark in
                let s = tmFormatModuleSummary(module, snapshot: snapshot, dark: dark)
                tmSetText(nameLabel, s.title)
                let combined = s.secondary.isEmpty ? s.primary : "\(s.primary) · \(s.secondary)"
                tmSetText(valLabel, combined)
                led.fraction = s.fraction
                led.activeColor = s.color
                if item.toolTip != s.tooltip { item.toolTip = s.tooltip }
            }
        }

        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -12),
            stack.topAnchor.constraint(equalTo: container.topAnchor, constant: 10),
            stack.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -10)
        ])
        return container
    }

    private func makePrecisionEnergyChamber() -> NSView {
        let container = NSView()
        container.translatesAutoresizingMaskIntoConstraints = false

        let header = tmMakeLabel("ENERGY LEDGER", size: 9.5, weight: .semibold, monospaced: true)
        let modeBadge = tmMakeLabel("民用阶梯", size: 9.5, weight: .medium)
        let headRow = NSStackView(views: [header, NSView(), modeBadge])
        headRow.orientation = .horizontal
        headRow.alignment = .centerY

        let wattsLabel = tmMakeLabel("—", size: 22, weight: .bold, monospaced: true)
        let spark = TokenMonitorSparklineView()
        spark.translatesAutoresizingMaskIntoConstraints = false
        let wattRow = NSStackView(views: [wattsLabel, NSView(), spark])
        wattRow.orientation = .horizontal
        wattRow.alignment = .centerY

        let divider1 = HairlineDividerView(vertical: false)
        let todayL = tmMakeLabel("今日累计", size: 10.5)
        let todayR = tmMakeLabel("—", size: 11, weight: .semibold, monospaced: true)
        let todayRow = NSStackView(views: [todayL, NSView(), todayR])
        todayRow.orientation = .horizontal

        let monthL = tmMakeLabel("本月已用", size: 10.5)
        let monthR = tmMakeLabel("—", size: 11, weight: .semibold, monospaced: true)
        let monthRow = NSStackView(views: [monthL, NSView(), monthR])
        monthRow.orientation = .horizontal

        let divider2 = HairlineDividerView(vertical: false)
        let estL = tmMakeLabel("预计月电费", size: 11, weight: .semibold)
        let estR = tmMakeLabel("—", size: 12.5, weight: .bold, monospaced: true)
        let estRow = NSStackView(views: [estL, NSView(), estR])
        estRow.orientation = .horizontal

        let stack = NSStackView(views: [headRow, wattRow, divider1, todayRow, monthRow, divider2, estRow])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 6
        stack.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(stack)

        NSLayoutConstraint.activate([
            spark.widthAnchor.constraint(equalToConstant: 58),
            spark.heightAnchor.constraint(equalToConstant: 18),
            stack.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -12),
            stack.topAnchor.constraint(equalTo: container.topAnchor, constant: 10),
            stack.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -10),
            headRow.widthAnchor.constraint(equalTo: stack.widthAnchor),
            wattRow.widthAnchor.constraint(equalTo: stack.widthAnchor),
            divider1.widthAnchor.constraint(equalTo: stack.widthAnchor),
            todayRow.widthAnchor.constraint(equalTo: stack.widthAnchor),
            monthRow.widthAnchor.constraint(equalTo: stack.widthAnchor),
            divider2.widthAnchor.constraint(equalTo: stack.widthAnchor),
            estRow.widthAnchor.constraint(equalTo: stack.widthAnchor)
        ])

        appearanceRefreshHandlers.append { dark in
            header.textColor = TokenMonitorPalette.muted(dark)
            modeBadge.textColor = TokenMonitorPalette.yellow(dark)
            wattsLabel.textColor = TokenMonitorPalette.yellow(dark)
            todayL.textColor = TokenMonitorPalette.muted(dark)
            todayR.textColor = TokenMonitorPalette.accent(dark)
            monthL.textColor = TokenMonitorPalette.muted(dark)
            monthR.textColor = TokenMonitorPalette.numberText(dark)
            estL.textColor = TokenMonitorPalette.text(dark)
            estR.textColor = TokenMonitorPalette.yellow(dark)
        }

        updateHandlers.append { snapshot, history, fallbackBilling, dark in
            let p = snapshot?.power
            let billing = p?.billingSummary ?? fallbackBilling
            if let w = p?.primaryWatts {
                tmSetText(wattsLabel, SystemMonitorFormatter.formatWatts(w))
            } else {
                tmSetText(wattsLabel, snapshot?.needsWarmup == true ? "采样中" : "—")
            }

            if p != nil && history.powerWatts.count >= 2 {
                spark.values = history.powerWatts
                spark.maxValue = max(history.powerWatts.max() ?? 65.0, 65.0)
                spark.lineColor = TokenMonitorPalette.yellow(dark)
                if spark.isHidden { spark.isHidden = false }
            } else {
                spark.values = []
                if !spark.isHidden { spark.isHidden = true }
            }

            if let b = billing {
                tmSetText(modeBadge, b.billingPlan.mode == .residentialTiered ? "阶梯 第\(b.estimatedTier)档" : "固定单价")
                tmSetText(todayR, "\(SystemMonitorFormatter.formatMonthlyKWh(b.todayWh, compact: true)) · \(SystemMonitorFormatter.formatCurrency(b.todayCost))")
                tmSetText(monthR, "\(SystemMonitorFormatter.formatMonthlyKWh(b.monthWh, compact: true)) · \(SystemMonitorFormatter.formatCurrency(b.monthCost))")
                tmSetText(estR, "\(SystemMonitorFormatter.formatMonthlyKWh(b.estimatedMonthWh, compact: true)) · \(SystemMonitorFormatter.formatCurrency(b.estimatedMonthCost))")
            } else {
                tmSetText(modeBadge, "民用阶梯")
                tmSetText(todayR, "—")
                tmSetText(monthR, "—")
                tmSetText(estR, "—")
            }
        }
        return container
    }

    private func makePrecisionEnergyHUDHeader() -> NSView {
        let container = NSView()
        container.translatesAutoresizingMaskIntoConstraints = false
        let wattHeader = tmMakeLabel("⚡ —", size: 13.5, weight: .bold, monospaced: true)
        let modeHeader = tmMakeLabel("民用阶梯", size: 10, weight: .medium)
        let top = NSStackView(views: [wattHeader, NSView(), modeHeader])
        top.orientation = .horizontal

        func makeCol(_ title: String) -> (NSStackView, NSTextField, NSTextField, NSTextField) {
            let t = tmMakeLabel(title, size: 9.5)
            let k = tmMakeLabel("—", size: 11, weight: .bold, monospaced: true)
            let c = tmMakeLabel("¥0.00", size: 10.5, weight: .semibold, monospaced: true)
            let s = NSStackView(views: [t, k, c])
            s.orientation = .vertical
            s.alignment = .centerX
            s.spacing = 1.5
            return (s, t, k, c)
        }
        let c1 = makeCol("今日")
        let c2 = makeCol("本月")
        let c3 = makeCol("预计月")
        let cols = NSStackView(views: [c1.0, c2.0, c3.0])
        cols.orientation = .horizontal
        cols.distribution = .fillEqually
        cols.spacing = 6

        let stack = NSStackView(views: [top, cols])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 7
        stack.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -12),
            stack.topAnchor.constraint(equalTo: container.topAnchor, constant: 9),
            stack.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -9),
            top.widthAnchor.constraint(equalTo: stack.widthAnchor),
            cols.widthAnchor.constraint(equalTo: stack.widthAnchor)
        ])

        appearanceRefreshHandlers.append { dark in
            wattHeader.textColor = TokenMonitorPalette.yellow(dark)
            modeHeader.textColor = TokenMonitorPalette.muted(dark)
            c1.1.textColor = TokenMonitorPalette.muted(dark)
            c2.1.textColor = TokenMonitorPalette.muted(dark)
            c3.1.textColor = TokenMonitorPalette.yellow(dark)
            c1.2.textColor = TokenMonitorPalette.numberText(dark)
            c2.2.textColor = TokenMonitorPalette.numberText(dark)
            c3.2.textColor = TokenMonitorPalette.numberText(dark)
            c1.3.textColor = TokenMonitorPalette.accent(dark)
            c2.3.textColor = TokenMonitorPalette.blue(dark)
            c3.3.textColor = TokenMonitorPalette.yellow(dark)
        }
        updateHandlers.append { snapshot, _, fallbackBilling, _ in
            let p = snapshot?.power
            let billing = p?.billingSummary ?? fallbackBilling
            if let w = p?.primaryWatts {
                tmSetText(wattHeader, "⚡ \(SystemMonitorFormatter.formatWatts(w))")
            } else {
                tmSetText(wattHeader, snapshot?.needsWarmup == true ? "⚡ 采样中" : "⚡ —")
            }
            if let b = billing {
                tmSetText(modeHeader, b.billingPlan.shortDescription)
                tmSetText(c1.2, SystemMonitorFormatter.formatMonthlyKWh(b.todayWh, compact: true))
                tmSetText(c1.3, SystemMonitorFormatter.formatCurrency(b.todayCost))
                tmSetText(c2.2, SystemMonitorFormatter.formatMonthlyKWh(b.monthWh, compact: true))
                tmSetText(c2.3, SystemMonitorFormatter.formatCurrency(b.monthCost))
                tmSetText(c3.2, SystemMonitorFormatter.formatMonthlyKWh(b.estimatedMonthWh, compact: true))
                tmSetText(c3.3, SystemMonitorFormatter.formatCurrency(b.estimatedMonthCost))
            } else {
                tmSetText(modeHeader, "民用阶梯")
                tmSetText(c1.2, "—")
                tmSetText(c1.3, "¥0.00")
                tmSetText(c2.2, "—")
                tmSetText(c2.3, "¥0.00")
                tmSetText(c3.2, "—")
                tmSetText(c3.3, "¥0.00")
            }
        }
        return container
    }

    private func makePrecisionFooterStrip(modules: [SystemMonitorModule]) -> NSView {
        let container = NSView()
        container.translatesAutoresizingMaskIntoConstraints = false
        let rowsStack = NSStackView()
        rowsStack.orientation = .vertical
        rowsStack.alignment = .leading
        rowsStack.spacing = 4
        rowsStack.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(rowsStack)

        let maxPerRow = presentation == .dashboard ? 3 : 2
        var idx = 0
        while idx < modules.count {
            let slice = Array(modules[idx..<min(modules.count, idx + maxPerRow)])
            idx += maxPerRow
            var labels: [NSTextField] = []
            for module in slice {
                let lbl = tmMakeLabel("\(module.shortTitle) —", size: 10.5, weight: .medium, monospaced: true)
                labels.append(lbl)
                appearanceRefreshHandlers.append { dark in
                    lbl.textColor = TokenMonitorPalette.muted(dark)
                }
                updateHandlers.append { snapshot, _, _, dark in
                    let s = tmFormatModuleSummary(module, snapshot: snapshot, dark: dark)
                    let text: String
                    if module == .network && s.primary.hasPrefix("↓") {
                        text = "\(s.primary) \(s.secondary)"
                    } else if module == .timeZones {
                        text = "\(s.secondary)"
                    } else {
                        text = "\(s.title) \(s.primary)"
                    }
                    tmSetText(lbl, text)
                    if lbl.toolTip != s.tooltip { lbl.toolTip = s.tooltip }
                }
            }
            let row = NSStackView(views: labels)
            row.orientation = .horizontal
            row.distribution = .fillEqually
            row.spacing = 8
            rowsStack.addArrangedSubview(row)
            row.widthAnchor.constraint(equalTo: rowsStack.widthAnchor).isActive = true
        }

        NSLayoutConstraint.activate([
            rowsStack.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 12),
            rowsStack.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -12),
            rowsStack.topAnchor.constraint(equalTo: container.topAnchor, constant: 7),
            rowsStack.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -7)
        ])
        return container
    }

    // MARK: Scheme C · Ambient Rings & Control Center

    private func buildRings(modules: [SystemMonitorModule]) {
        let moduleSet = Set(modules)
        let ringModules: [SystemMonitorModule] = [.cpu, .gpu, .memory].filter { moduleSet.contains($0) }
        let hasPower = moduleSet.contains(.power)

        if presentation == .dashboard {
            var topCards: [NSView] = []
            if !ringModules.isEmpty {
                topCards.append(makeTripleRingHeroCard(hasCPU: moduleSet.contains(.cpu), hasGPU: moduleSet.contains(.gpu), hasMemory: moduleSet.contains(.memory)))
            }
            if hasPower {
                topCards.append(makeAmbientElectricityHeroCard())
            }
            if !topCards.isEmpty {
                let topRow = NSStackView(views: topCards)
                topRow.orientation = .horizontal
                topRow.distribution = .fillEqually
                topRow.alignment = .top
                topRow.spacing = 8
                rootStack.addArrangedSubview(topRow)
                topRow.widthAnchor.constraint(equalTo: rootStack.widthAnchor).isActive = true
            }
        } else {
            if hasPower {
                let powerCard = makeAmbientElectricityHeroCard()
                rootStack.addArrangedSubview(powerCard)
                powerCard.widthAnchor.constraint(equalTo: rootStack.widthAnchor).isActive = true
            }
            if !ringModules.isEmpty {
                let ringCard = makeTripleRingHeroCard(hasCPU: moduleSet.contains(.cpu), hasGPU: moduleSet.contains(.gpu), hasMemory: moduleSet.contains(.memory))
                rootStack.addArrangedSubview(ringCard)
                ringCard.widthAnchor.constraint(equalTo: rootStack.widthAnchor).isActive = true
            }
        }

        let controlCenterModules: [SystemMonitorModule] = [.network, .storage, .fansAndSensors, .battery, .bluetooth, .timeZones].filter { moduleSet.contains($0) }
        if !controlCenterModules.isEmpty {
            let cols = presentation == .dashboard ? min(4, controlCenterModules.count) : min(2, controlCenterModules.count)
            addBalancedRows(items: controlCenterModules, columns: cols, spacing: 7) { module in
                makeControlCenterTile(module: module)
            }
        }
    }

    private func makeTripleRingHeroCard(hasCPU: Bool, hasGPU: Bool, hasMemory: Bool) -> NSView {
        let box = SurfaceContainerBox(kind: .liquidCard, radius: 12)
        let tripleRing = TokenMonitorTripleRingView(diameter: presentation == .dashboard ? 66 : 72)
        tripleRing.outerVisible = hasCPU
        tripleRing.middleVisible = hasGPU
        tripleRing.innerVisible = hasMemory

        let heading = tmMakeLabel("核心算力光环", size: 11.5, weight: .semibold)
        var legendViews: [NSView] = [heading]

        let cpuVal = tmMakeLabel("—", size: 11.5, weight: .bold, monospaced: true)
        let gpuVal = tmMakeLabel("—", size: 11.5, weight: .bold, monospaced: true)
        let memVal = tmMakeLabel("—", size: 11.5, weight: .bold, monospaced: true)

        func addLegendRow(_ name: String, valueLabel: NSTextField, colorProvider: @escaping (Bool) -> NSColor) {
            let dot = NSView()
            dot.translatesAutoresizingMaskIntoConstraints = false
            dot.wantsLayer = true
            dot.layer?.cornerRadius = 3.5
            let title = tmMakeLabel(name, size: 10.5, weight: .medium)
            valueLabel.alignment = .right
            let row = NSStackView(views: [dot, title, NSView(), valueLabel])
            row.orientation = .horizontal
            row.alignment = .centerY
            row.spacing = 5
            NSLayoutConstraint.activate([
                dot.widthAnchor.constraint(equalToConstant: 7),
                dot.heightAnchor.constraint(equalToConstant: 7)
            ])
            legendViews.append(row)
            appearanceRefreshHandlers.append { dark in
                dot.layer?.backgroundColor = colorProvider(dark).cgColor
                title.textColor = TokenMonitorPalette.muted(dark)
                valueLabel.textColor = TokenMonitorPalette.numberText(dark)
            }
        }

        if hasCPU { addLegendRow("CPU", valueLabel: cpuVal) { TokenMonitorPalette.blue($0) } }
        if hasGPU { addLegendRow("GPU", valueLabel: gpuVal) { TokenMonitorPalette.purple($0) } }
        if hasMemory { addLegendRow("内存", valueLabel: memVal) { TokenMonitorPalette.accent($0) } }

        let legendStack = NSStackView(views: legendViews)
        legendStack.orientation = .vertical
        legendStack.alignment = .leading
        legendStack.spacing = 5
        for v in legendViews {
            v.widthAnchor.constraint(equalTo: legendStack.widthAnchor).isActive = true
        }

        let content = NSStackView(views: [tripleRing, legendStack])
        content.orientation = .horizontal
        content.alignment = .centerY
        content.spacing = 12
        content.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(content)
        NSLayoutConstraint.activate([
            content.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 12),
            content.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -12),
            content.topAnchor.constraint(equalTo: box.topAnchor, constant: 10),
            content.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -10)
        ])

        appearanceRefreshHandlers.append { dark in
            heading.textColor = TokenMonitorPalette.text(dark)
        }
        updateHandlers.append { snapshot, _, _, dark in
            if hasCPU {
                let s = tmFormatModuleSummary(.cpu, snapshot: snapshot, dark: dark)
                tmSetText(cpuVal, s.primary)
                tripleRing.outerFraction = s.fraction
            }
            if hasGPU {
                let s = tmFormatModuleSummary(.gpu, snapshot: snapshot, dark: dark)
                tmSetText(gpuVal, s.primary)
                tripleRing.middleFraction = s.fraction
            }
            if hasMemory {
                let s = tmFormatModuleSummary(.memory, snapshot: snapshot, dark: dark)
                tmSetText(memVal, s.primary)
                tripleRing.innerFraction = s.fraction
            }
        }
        return box
    }

    private func makeAmbientElectricityHeroCard() -> NSView {
        let box = SurfaceContainerBox(kind: .heroAmber, radius: 12)
        let titleLabel = tmMakeLabel("本月预计民用电费", size: 10, weight: .semibold)
        let liveWattBadge = tmMakeLabel("⚡ —", size: 10.5, weight: .bold, monospaced: true)
        let topRow = NSStackView(views: [titleLabel, NSView(), liveWattBadge])
        topRow.orientation = .horizontal
        topRow.alignment = .centerY

        let costBig = tmMakeLabel("¥0.00", size: 18, weight: .bold, monospaced: true)
        let estKWhBadge = tmMakeLabel("0.0 度", size: 11, weight: .semibold, monospaced: true)
        let mainRow = NSStackView(views: [costBig, estKWhBadge, NSView()])
        mainRow.orientation = .horizontal
        mainRow.alignment = .lastBaseline
        mainRow.spacing = 6

        let todayCell = makeCompactBillCell(title: "今日已用", highlighted: false)
        let monthCell = makeCompactBillCell(title: "本月累计", highlighted: false)
        let subRow = NSStackView(views: [todayCell.view, monthCell.view])
        subRow.orientation = .horizontal
        subRow.distribution = .fillEqually
        subRow.spacing = 5

        let stack = NSStackView(views: [topRow, mainRow, subRow])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 4
        stack.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 10),
            stack.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -10),
            stack.topAnchor.constraint(equalTo: box.topAnchor, constant: 7),
            stack.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -7),
            topRow.widthAnchor.constraint(equalTo: stack.widthAnchor),
            mainRow.widthAnchor.constraint(equalTo: stack.widthAnchor),
            subRow.widthAnchor.constraint(equalTo: stack.widthAnchor)
        ])

        appearanceRefreshHandlers.append { dark in
            titleLabel.textColor = TokenMonitorPalette.yellow(dark)
            liveWattBadge.textColor = TokenMonitorPalette.yellow(dark)
            costBig.textColor = TokenMonitorPalette.numberText(dark)
            estKWhBadge.textColor = TokenMonitorPalette.yellow(dark)
            todayCell.refreshColor(dark, TokenMonitorPalette.accent(dark))
            monthCell.refreshColor(dark, TokenMonitorPalette.blue(dark))
        }
        updateHandlers.append { snapshot, _, fallbackBilling, _ in
            let p = snapshot?.power
            let billing = p?.billingSummary ?? fallbackBilling
            let wStr = p?.primaryWatts.map { SystemMonitorFormatter.formatWatts($0).replacingOccurrences(of: " ", with: "") }
            if let wStr {
                tmSetText(liveWattBadge, "⚡ \(wStr)")
            } else {
                tmSetText(liveWattBadge, snapshot?.needsWarmup == true ? "采样中" : "⚡ —")
            }
            if let b = billing {
                tmSetText(costBig, SystemMonitorFormatter.formatCurrency(b.estimatedMonthCost))
                tmSetText(estKWhBadge, SystemMonitorFormatter.formatMonthlyKWh(b.estimatedMonthWh))
                tmSetText(todayCell.valueLabel, "\(SystemMonitorFormatter.formatMonthlyKWh(b.todayWh, compact: true)) · \(SystemMonitorFormatter.formatCurrency(b.todayCost, compact: true))")
                tmSetText(monthCell.valueLabel, "\(SystemMonitorFormatter.formatMonthlyKWh(b.monthWh, compact: true)) · \(SystemMonitorFormatter.formatCurrency(b.monthCost, compact: true))")
                box.toolTip = "实时 \(wStr ?? "—") · 今日 \(SystemMonitorFormatter.formatEnergyKWh(b.todayWh)) · 本月 \(SystemMonitorFormatter.formatMonthlyKWh(b.monthWh)) (\(SystemMonitorFormatter.formatCurrency(b.monthCost))) · 预计 \(SystemMonitorFormatter.formatMonthlyKWh(b.estimatedMonthWh)) (\(SystemMonitorFormatter.formatCurrency(b.estimatedMonthCost)))"
            } else {
                tmSetText(costBig, "¥0.00")
                tmSetText(estKWhBadge, "0.0 度")
                tmSetText(todayCell.valueLabel, "—")
                tmSetText(monthCell.valueLabel, "—")
                box.toolTip = "本月预计民用电费"
            }
        }
        return box
    }

    private func makeControlCenterTile(module: SystemMonitorModule) -> NSView {
        let box = SurfaceContainerBox(kind: .liquidCard, radius: 13)
        let icon = tmMakeIconView(symbolName: module.symbolName, pointSize: 11)
        let titleLabel = tmMakeLabel(module.shortTitle, size: 10.5, weight: .medium)
        let head = NSStackView(views: [icon, titleLabel, NSView()])
        head.orientation = .horizontal
        head.alignment = .centerY
        head.spacing = 4

        let valLabel = tmMakeLabel("—", size: 13, weight: .bold, monospaced: true)
        let subLabel = tmMakeLabel("", size: 9.5, weight: .regular, monospaced: true)

        let stack = NSStackView(views: [head, valLabel, subLabel])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 2.5
        stack.translatesAutoresizingMaskIntoConstraints = false
        box.addSubview(stack)
        NSLayoutConstraint.activate([
            icon.widthAnchor.constraint(equalToConstant: 12),
            icon.heightAnchor.constraint(equalToConstant: 12),
            stack.leadingAnchor.constraint(equalTo: box.leadingAnchor, constant: 10),
            stack.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: -10),
            stack.topAnchor.constraint(equalTo: box.topAnchor, constant: 8),
            stack.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: -8),
            head.widthAnchor.constraint(equalTo: stack.widthAnchor)
        ])

        appearanceRefreshHandlers.append { dark in
            titleLabel.textColor = TokenMonitorPalette.muted(dark)
            valLabel.textColor = TokenMonitorPalette.numberText(dark)
            subLabel.textColor = TokenMonitorPalette.muted(dark)
            icon.contentTintColor = TokenMonitorPalette.moduleColor(module, dark: dark)
        }
        updateHandlers.append { snapshot, _, _, dark in
            let s = tmFormatModuleSummary(module, snapshot: snapshot, dark: dark)
            tmSetText(titleLabel, s.title)
            tmSetText(valLabel, s.primary)
            tmSetText(subLabel, s.secondary)
            if icon.contentTintColor != s.color { icon.contentTintColor = s.color }
            if box.toolTip != s.tooltip { box.toolTip = s.tooltip }
        }
        return box
    }

    // MARK: Balanced Grid Helper (Zero trailing empty holes)

    private func addBalancedRows(items: [SystemMonitorModule], columns: Int, spacing: CGFloat, makeView: (SystemMonitorModule) -> NSView) {
        guard columns > 0 else { return }
        var index = 0
        while index < items.count {
            let end = min(items.count, index + columns)
            let rowViews = items[index..<end].map(makeView)
            index = end
            let row = NSStackView(views: rowViews)
            row.orientation = .horizontal
            row.distribution = .fillEqually
            row.alignment = .top
            row.spacing = spacing
            row.translatesAutoresizingMaskIntoConstraints = false
            rootStack.addArrangedSubview(row)
            row.widthAnchor.constraint(equalTo: rootStack.widthAnchor).isActive = true
        }
    }
}

// MARK: - Post-Update Onboarding Guide (Style + Menu Bar Icon + Electricity Plan)

final class DashboardStyleMiniPreviewView: NSView {
    private let style: SystemMonitorDashboardStyle

    init(style: SystemMonitorDashboardStyle) {
        self.style = style
        super.init(frame: NSRect(x: 0, y: 0, width: 168, height: 84))
        translatesAutoresizingMaskIntoConstraints = false
    }

    required init?(coder: NSCoder) { nil }
    override var intrinsicContentSize: NSSize { NSSize(width: 168, height: 84) }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        let dark = TokenMonitorPalette.isDark(effectiveAppearance)
        let bg = dark ? TokenMonitorPalette.color(0x0E131D) : TokenMonitorPalette.color(0xE9EEF6)
        bg.setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 8, yRadius: 8).fill()

        let amber = TokenMonitorPalette.yellow(dark)
        let blue = TokenMonitorPalette.blue(dark)
        let purple = TokenMonitorPalette.purple(dark)
        let green = TokenMonitorPalette.accent(dark)
        let orange = TokenMonitorPalette.orange(dark)
        let tileBg = dark ? NSColor.white.withAlphaComponent(0.08) : NSColor.white.withAlphaComponent(0.85)

        let pad: CGFloat = 6
        let w = bounds.width - pad * 2

        switch style {
        case .bento:
            // Top amber hero card
            let heroRect = NSRect(x: pad, y: bounds.height - pad - 30, width: w, height: 30)
            amber.withAlphaComponent(dark ? 0.22 : 0.20).setFill()
            NSBezierPath(roundedRect: heroRect, xRadius: 5, yRadius: 5).fill()
            amber.setFill()
            NSBezierPath(roundedRect: NSRect(x: heroRect.minX + 6, y: heroRect.minY + 13, width: 28, height: 7), xRadius: 2, yRadius: 2).fill()
            for i in 0..<3 {
                let cx = heroRect.maxX - 8 - CGFloat(3 - i) * 24
                (i == 2 ? amber.withAlphaComponent(0.45) : tileBg).setFill()
                NSBezierPath(roundedRect: NSRect(x: cx, y: heroRect.minY + 9, width: 20, height: 15), xRadius: 3, yRadius: 3).fill()
            }
            // Mid 4 ring cards
            let midY = heroRect.minY - 24
            let cw = (w - 9) / 4
            let colors = [blue, purple, green, orange]
            for i in 0..<4 {
                let r = NSRect(x: pad + CGFloat(i) * (cw + 3), y: midY, width: cw, height: 20)
                tileBg.setFill()
                NSBezierPath(roundedRect: r, xRadius: 4, yRadius: 4).fill()
                let ring = NSBezierPath(ovalIn: NSRect(x: r.maxX - 13, y: r.midY - 5, width: 10, height: 10))
                colors[i].setStroke()
                ring.lineWidth = 2.0
                ring.stroke()
            }
            // Bottom 3 slim capsules
            let botY = midY - 14
            let bw = (w - 6) / 3
            for i in 0..<3 {
                let r = NSRect(x: pad + CGFloat(i) * (bw + 3), y: botY, width: bw, height: 10)
                tileBg.setFill()
                NSBezierPath(roundedRect: r, xRadius: 3.5, yRadius: 3.5).fill()
            }

        case .precision:
            let shell = NSRect(x: pad, y: pad, width: w, height: bounds.height - pad * 2)
            tileBg.setFill()
            NSBezierPath(roundedRect: shell, xRadius: 6, yRadius: 6).fill()
            let midX = shell.minX + shell.width * 0.54
            TokenMonitorPalette.hairline(dark, strong: true).setFill()
            NSRect(x: midX, y: shell.minY + 14, width: 1, height: shell.height - 14).fill()
            NSRect(x: shell.minX, y: shell.minY + 14, width: shell.width, height: 1).fill()
            // Left LED bars
            let colors = [blue, purple, green, orange]
            for (i, c) in colors.enumerated() {
                let y = shell.maxY - 15 - CGFloat(i) * 12
                for s in 0..<8 {
                    (s < 5 - (i % 2) ? c : TokenMonitorPalette.sunkenTrackFill(dark)).setFill()
                    NSBezierPath(roundedRect: NSRect(x: shell.minX + 6 + CGFloat(s) * 9, y: y, width: 7, height: 4.5), xRadius: 1, yRadius: 1).fill()
                }
            }
            // Right energy ledger lines
            amber.setFill()
            NSBezierPath(roundedRect: NSRect(x: midX + 6, y: shell.maxY - 19, width: 32, height: 9), xRadius: 2, yRadius: 2).fill()
            for i in 0..<3 {
                let y = shell.minY + 20 + CGFloat(i) * 10
                (i == 0 ? amber : TokenMonitorPalette.muted(dark)).withAlphaComponent(0.75).setFill()
                NSBezierPath(roundedRect: NSRect(x: midX + 6, y: y, width: shell.maxX - midX - 12, height: 4), xRadius: 1.5, yRadius: 1.5).fill()
            }

        case .rings:
            let half = (w - 5) / 2
            let topY = bounds.height - pad - 44
            // Left triple ring card
            let leftCard = NSRect(x: pad, y: topY, width: half, height: 44)
            tileBg.setFill()
            NSBezierPath(roundedRect: leftCard, xRadius: 6, yRadius: 6).fill()
            let center = NSPoint(x: leftCard.minX + 20, y: leftCard.midY)
            for (r, c) in [(13.0, blue), (9.0, purple), (5.0, green)] {
                let p = NSBezierPath()
                p.appendArc(withCenter: center, radius: r, startAngle: 90, endAngle: -140, clockwise: true)
                p.lineWidth = 2.6
                p.lineCapStyle = .round
                c.setStroke()
                p.stroke()
            }
            // Right amber glow bill card
            let rightCard = NSRect(x: pad + half + 5, y: topY, width: half, height: 44)
            amber.withAlphaComponent(dark ? 0.24 : 0.22).setFill()
            NSBezierPath(roundedRect: rightCard, xRadius: 6, yRadius: 6).fill()
            amber.setFill()
            NSBezierPath(roundedRect: NSRect(x: rightCard.minX + 6, y: rightCard.maxY - 21, width: 38, height: 9), xRadius: 2.5, yRadius: 2.5).fill()
            // Bottom 4 frosted blocks
            let botY = pad
            let bw = (w - 9) / 4
            for i in 0..<4 {
                tileBg.setFill()
                NSBezierPath(roundedRect: NSRect(x: pad + CGFloat(i) * (bw + 3), y: botY, width: bw, height: 22), xRadius: 5, yRadius: 5).fill()
            }
        }
    }
}

private final class SelectableStyleCardView: NSView {
    let style: SystemMonitorDashboardStyle
    var isSelectedCard = false { didSet { needsDisplay = true } }
    var onSelect: ((SystemMonitorDashboardStyle) -> Void)?

    private let preview: DashboardStyleMiniPreviewView
    private let titleLabel: NSTextField
    private let descLabel: NSTextField

    init(style: SystemMonitorDashboardStyle) {
        self.style = style
        self.preview = DashboardStyleMiniPreviewView(style: style)
        self.titleLabel = tmMakeLabel(style.title, size: 11.5, weight: .semibold)
        self.descLabel = tmMakeLabel(style.tagline, size: 10, weight: .regular)
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        descLabel.maximumNumberOfLines = 3
        descLabel.lineBreakMode = .byWordWrapping

        let stack = NSStackView(views: [preview, titleLabel, descLabel])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 6
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 10),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -10),
            preview.widthAnchor.constraint(equalTo: stack.widthAnchor),
            preview.heightAnchor.constraint(equalToConstant: 84),
            titleLabel.widthAnchor.constraint(equalTo: stack.widthAnchor),
            descLabel.widthAnchor.constraint(equalTo: stack.widthAnchor)
        ])
        refreshColors()
    }

    required init?(coder: NSCoder) { nil }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        refreshColors()
    }

    private func refreshColors() {
        let dark = TokenMonitorPalette.isDark(effectiveAppearance)
        titleLabel.textColor = TokenMonitorPalette.text(dark)
        descLabel.textColor = TokenMonitorPalette.muted(dark)
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        let pt = convert(event.locationInWindow, from: nil)
        if bounds.contains(pt) {
            onSelect?(style)
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        let dark = TokenMonitorPalette.isDark(effectiveAppearance)
        let rect = bounds.insetBy(dx: 1, dy: 1)
        TokenMonitorPalette.drawLiquidGlassCard(in: rect, radius: 13, dark: dark, elevated: isSelectedCard, hovered: isSelectedCard)
        if isSelectedCard {
            let rim = NSBezierPath(roundedRect: rect, xRadius: 13, yRadius: 13)
            TokenMonitorPalette.accent(dark).setStroke()
            rim.lineWidth = 2.0
            rim.stroke()
        }
    }
}

final class DashboardOnboardingController: NSObject, NSWindowDelegate {
    static let shownKey = "quickToggle.onboarding.dashboardStyle.v41"

    var onSelectDashboardStyle: ((SystemMonitorDashboardStyle) -> Void)?
    var onSelectStatusBarIcon: ((StatusBarIconStyle) -> Void)?
    var onComplete: ((Bool) -> Void)?

    private var window: NSPanel?
    private var styleCards: [SystemMonitorDashboardStyle: SelectableStyleCardView] = [:]
    private var iconButtons: [StatusBarIconStyle: TokenMonitorPillButton] = [:]

    private var initialStyle: SystemMonitorDashboardStyle = .bento
    private var initialIcon: StatusBarIconStyle = .pulseRing
    private var selectedStyle: SystemMonitorDashboardStyle = .bento
    private var selectedIcon: StatusBarIconStyle = .pulseRing
    private var defaultsToMark: UserDefaults?
    private var completedExplicitly = false

    @discardableResult
    func presentIfNeeded(
        defaults: UserDefaults?,
        currentStyle: SystemMonitorDashboardStyle,
        currentIcon: StatusBarIconStyle
    ) -> Bool {
        guard let defaults, !defaults.bool(forKey: Self.shownKey) else { return false }
        present(defaults: defaults, currentStyle: currentStyle, currentIcon: currentIcon)
        return true
    }

    func present(
        defaults: UserDefaults? = nil,
        currentStyle: SystemMonitorDashboardStyle,
        currentIcon: StatusBarIconStyle,
        activateWindow: Bool = true
    ) {
        if let defaults {
            defaultsToMark = defaults
        }
        initialStyle = currentStyle
        initialIcon = currentIcon
        selectedStyle = currentStyle
        selectedIcon = currentIcon
        completedExplicitly = false
        let panel = ensureWindow()
        updateCardStates()
        updateIconStates()
        if activateWindow {
            NSApp.activate(ignoringOtherApps: true)
            panel.center()
            panel.makeKeyAndOrderFront(nil)
        }
    }

    func windowWillClose(_ notification: Notification) {
        if !completedExplicitly {
            if selectedStyle != initialStyle {
                selectedStyle = initialStyle
                onSelectDashboardStyle?(initialStyle)
            }
            if selectedIcon != initialIcon {
                selectedIcon = initialIcon
                onSelectStatusBarIcon?(initialIcon)
            }
        }
        markShown()
        onComplete?(false)
    }

    private func markShown() {
        defaultsToMark?.set(true, forKey: Self.shownKey)
    }

    private func ensureWindow() -> NSPanel {
        if let window { return window }
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 610, height: 390),
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        panel.title = "定制 AiGoodChange 看板与图标"
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.delegate = self

        let glass = TokenMonitorGlassPanelView(frame: panel.contentRect(forFrameRect: panel.frame), cornerRadius: 18)
        panel.contentView = glass
        buildUI(in: glass.contentHostView)
        window = panel
        return panel
    }

    private func buildUI(in host: NSView) {
        let title = tmMakeLabel("欢迎升级 AiGoodChange · 选择你的看板与图标", size: 16, weight: .semibold)
        let subtitle = tmMakeLabel("内置 3 套轻量化看板（默认方案 A）、新菜单栏图标、原生风扇调速与民用电月电费统计，后续随时可在设置里修改。", size: 11.5)
        subtitle.maximumNumberOfLines = 2
        subtitle.lineBreakMode = .byWordWrapping
        subtitle.textColor = .secondaryLabelColor

        let styleHeader = tmMakeLabel("1. 看板风格（默认方案 A）", size: 12, weight: .semibold)
        let cardsRow = NSStackView()
        cardsRow.orientation = .horizontal
        cardsRow.distribution = .fillEqually
        cardsRow.alignment = .top
        cardsRow.spacing = 10
        for style in SystemMonitorDashboardStyle.allCases {
            let card = SelectableStyleCardView(style: style)
            card.onSelect = { [weak self] chosen in
                self?.selectedStyle = chosen
                self?.onSelectDashboardStyle?(chosen)
                self?.updateCardStates()
            }
            styleCards[style] = card
            cardsRow.addArrangedSubview(card)
        }

        let iconHeader = tmMakeLabel("2. 菜单栏图标（点击顶部实时预览）", size: 12, weight: .semibold)
        let iconRow = NSStackView()
        iconRow.orientation = .horizontal
        iconRow.alignment = .centerY
        iconRow.spacing = 6
        for (idx, iconStyle) in StatusBarIconStyle.allCases.enumerated() {
            let btn = TokenMonitorPillButton(title: iconStyle.title, symbolName: nil, target: self, action: #selector(iconPicked(_:)))
            btn.tag = idx
            btn.toolTip = "\(iconStyle.title)（\(iconStyle.badgeText)）"
            let img = iconStyle.makeTemplateImage(pointSize: 13)
            img.size = NSSize(width: 15, height: 15)
            btn.image = img
            btn.imagePosition = .imageLeading
            btn.imageHugsTitle = true
            iconButtons[iconStyle] = btn
            iconRow.addArrangedSubview(btn)
        }
        iconRow.addArrangedSubview(NSView())

        let laterBtn = TokenMonitorPillButton(title: "保持默认", symbolName: nil, target: self, action: #selector(keepDefaultsClicked))
        let doneBtn = TokenMonitorPillButton(title: "开始使用", symbolName: "checkmark.circle.fill", target: self, action: #selector(applyClicked))
        doneBtn.isEmphasizedPill = true
        let footer = NSStackView(views: [NSView(), laterBtn, doneBtn])
        footer.orientation = .horizontal
        footer.alignment = .centerY
        footer.spacing = 8

        let root = NSStackView(views: [title, subtitle, styleHeader, cardsRow, iconHeader, iconRow, footer])
        root.orientation = .vertical
        root.alignment = .leading
        root.spacing = 11
        root.translatesAutoresizingMaskIntoConstraints = false
        host.addSubview(root)

        NSLayoutConstraint.activate([
            root.leadingAnchor.constraint(equalTo: host.leadingAnchor, constant: 20),
            root.trailingAnchor.constraint(equalTo: host.trailingAnchor, constant: -20),
            root.topAnchor.constraint(equalTo: host.topAnchor, constant: 34),
            root.bottomAnchor.constraint(equalTo: host.bottomAnchor, constant: -18),
            subtitle.widthAnchor.constraint(equalTo: root.widthAnchor),
            cardsRow.widthAnchor.constraint(equalTo: root.widthAnchor),
            iconRow.widthAnchor.constraint(equalTo: root.widthAnchor),
            footer.widthAnchor.constraint(equalTo: root.widthAnchor)
        ])
    }

    private func updateCardStates() {
        for (style, card) in styleCards {
            card.isSelectedCard = (style == selectedStyle)
        }
    }

    private func updateIconStates() {
        for (iconStyle, btn) in iconButtons {
            btn.isEmphasizedPill = (iconStyle == selectedIcon)
            btn.updateStyling(force: true)
        }
    }

    @objc private func iconPicked(_ sender: NSButton) {
        let all = StatusBarIconStyle.allCases
        guard sender.tag >= 0, sender.tag < all.count else { return }
        selectedIcon = all[sender.tag]
        onSelectStatusBarIcon?(selectedIcon)
        updateIconStates()
    }

    @objc func keepDefaultsClicked() {
        completedExplicitly = true
        selectedStyle = .bento
        selectedIcon = .pulseRing
        onSelectDashboardStyle?(.bento)
        onSelectStatusBarIcon?(.pulseRing)
        updateCardStates()
        updateIconStates()
        markShown()
        window?.orderOut(nil)
        onComplete?(false)
    }

    @objc func applyClicked() {
        completedExplicitly = true
        markShown()
        window?.orderOut(nil)
        onComplete?(true)
    }
}
