import AppKit
import Foundation

// Visual design tokens adapted from Javis603/token-monitor (MIT License,
// src/electron/renderer/styles.css & themePresets.js): graphite glass shell,
// recessed card surfaces, sunken meter tracks, luminous hairline borders,
// monospaced tabular numbers, and semantic status colors.

enum TokenMonitorPalette {
    static func color(_ hex: UInt32, alpha: CGFloat = 1) -> NSColor {
        NSColor(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255.0,
            green: CGFloat((hex >> 8) & 0xFF) / 255.0,
            blue: CGFloat(hex & 0xFF) / 255.0,
            alpha: alpha
        )
    }

    static func isDark(_ appearance: NSAppearance) -> Bool {
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
    }

    static var reduceTransparency: Bool {
        NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
    }

    static var highContrast: Bool {
        NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
    }

    static var reduceMotion: Bool {
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    static func glassBackground(_ dark: Bool) -> NSColor {
        let base = dark ? color(0x282D34) : color(0xF4F6FA)
        if reduceTransparency { return dark ? color(0x1E2228) : color(0xF4F6FA) }
        return base.withAlphaComponent(dark ? 0.58 : 0.70)
    }

    static func cardFill(_ dark: Bool, elevated: Bool = false) -> NSColor {
        if reduceTransparency {
            return dark ? color(elevated ? 0x1A202B : 0x151A24) : color(elevated ? 0xFFFFFF : 0xF1F3F7)
        }
        let base = dark ? color(0x101620) : color(0xFFFFFF)
        return base.withAlphaComponent(dark ? (elevated ? 0.44 : 0.36) : (elevated ? 0.70 : 0.56))
    }

    static func sunkenTrackFill(_ dark: Bool) -> NSColor {
        if reduceTransparency {
            return dark ? color(0x090D14) : color(0xD3DAE3)
        }
        let base = dark ? color(0x04080D) : color(0xBCC4CE)
        return base.withAlphaComponent(dark ? 0.48 : 0.42)
    }

    static func pillFill(_ dark: Bool, hovered: Bool = false, active: Bool = false) -> NSColor {
        if active {
            return accent(dark).withAlphaComponent(hovered ? (dark ? 0.24 : 0.20) : (dark ? 0.16 : 0.14))
        }
        let overlay = dark ? NSColor.white : color(0x0F1218)
        return overlay.withAlphaComponent(hovered ? (dark ? 0.13 : 0.09) : (dark ? 0.065 : 0.045))
    }

    static func drawSpecularRim(in rect: NSRect, radius: CGFloat, dark: Bool, prominent: Bool = false, hovered: Bool = false) {
        guard rect.width > 4, rect.height > 4 else { return }
        if reduceTransparency || highContrast {
            let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
            hairline(dark, strong: prominent || hovered).setStroke()
            path.lineWidth = highContrast ? 1.2 : 0.85
            path.stroke()
            return
        }
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        let r = min(radius, min(rect.width, rect.height) / 2)
        let cgPath = CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil)
        ctx.saveGState()
        ctx.addPath(cgPath)
        ctx.setLineWidth(prominent ? 1.15 : (hovered ? 1.0 : 0.85))
        ctx.replacePathWithStrokedPath()
        ctx.clip()

        let topAlpha: CGFloat = dark ? (prominent ? 0.36 : (hovered ? 0.30 : 0.22)) : (prominent ? 0.92 : (hovered ? 0.88 : 0.78))
        let midColor = dark ? NSColor.white.withAlphaComponent(prominent ? 0.07 : 0.05) : color(0x181C24).withAlphaComponent(prominent ? 0.08 : 0.06)
        let bottomAlpha: CGFloat = dark ? (prominent ? 0.17 : (hovered ? 0.14 : 0.10)) : (prominent ? 0.34 : 0.24)
        let bottomColor = dark ? NSColor.white.withAlphaComponent(bottomAlpha) : color(0xFFFFFF).withAlphaComponent(bottomAlpha)

        NSGradient(colorsAndLocations:
            (NSColor.white.withAlphaComponent(topAlpha), 0.0),
            (midColor, 0.48),
            (bottomColor, 1.0)
        )?.draw(in: rect.insetBy(dx: -2, dy: -2), angle: -45)
        ctx.restoreGState()
    }

    static func drawLiquidGlassCard(in rect: NSRect, radius: CGFloat, dark: Bool, elevated: Bool = false, hovered: Bool = false) {
        let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
        if reduceTransparency || highContrast {
            cardFill(dark, elevated: elevated).setFill()
            path.fill()
            hairline(dark, strong: hovered).setStroke()
            path.lineWidth = highContrast ? 1.1 : 0.85
            path.stroke()
            return
        }
        NSGraphicsContext.saveGraphicsState()
        path.addClip()
        cardFill(dark, elevated: elevated).setFill()
        path.fill()
        let topSheen = NSColor.white.withAlphaComponent(dark ? (hovered ? 0.14 : 0.10) : (hovered ? 0.58 : 0.45))
        let bottomBounce = NSColor.white.withAlphaComponent(dark ? 0.04 : 0.18)
        NSGradient(colorsAndLocations:
            (topSheen, 0.0),
            (.clear, 0.48),
            (bottomBounce, 1.0)
        )?.draw(in: rect, angle: -45)
        NSGraphicsContext.restoreGraphicsState()
        drawSpecularRim(in: rect, radius: radius, dark: dark, prominent: elevated, hovered: hovered)
    }

    static func hairline(_ dark: Bool, strong: Bool = false) -> NSColor {
        let line = dark ? color(0xE8EEF4) : color(0x181C24)
        let alpha: CGFloat
        if highContrast {
            alpha = strong ? 0.48 : 0.30
        } else {
            alpha = strong ? (dark ? 0.24 : 0.18) : (dark ? 0.14 : 0.11)
        }
        return line.withAlphaComponent(alpha)
    }

    static func text(_ dark: Bool) -> NSColor {
        dark ? color(0xEEF5FB) : color(0x1C1F26)
    }

    static func numberText(_ dark: Bool) -> NSColor {
        dark ? color(0xF3FBF7) : color(0x1C1F26)
    }

    static func muted(_ dark: Bool) -> NSColor {
        dark ? color(0xA3ADBB) : color(0x5B626D)
    }

    static func accent(_ dark: Bool) -> NSColor {
        dark ? color(0xB7EAD4) : color(0x18794E)
    }

    static func blue(_ dark: Bool) -> NSColor {
        dark ? color(0x73BDF5) : color(0x2563EB)
    }

    static func purple(_ dark: Bool) -> NSColor {
        dark ? color(0xB394F4) : color(0x7C3AED)
    }

    static func orange(_ dark: Bool) -> NSColor {
        dark ? color(0xF4A073) : color(0xD97706)
    }

    static func yellow(_ dark: Bool) -> NSColor {
        dark ? color(0xF1D973) : color(0xCA8A04)
    }

    static func red(_ dark: Bool) -> NSColor {
        dark ? color(0xF47788) : color(0xDC2626)
    }

    static func moduleColor(_ module: SystemMonitorModule, dark: Bool) -> NSColor {
        switch module {
        case .cpu: return blue(dark)
        case .gpu: return purple(dark)
        case .memory: return accent(dark)
        case .storage: return yellow(dark)
        case .network: return blue(dark)
        case .power: return yellow(dark)
        case .fansAndSensors: return orange(dark)
        case .battery: return accent(dark)
        case .bluetooth: return blue(dark)
        case .timeZones: return purple(dark)
        }
    }

    static func severityColor(fraction: Double, base: NSColor, dark: Bool) -> NSColor {
        if fraction >= 0.88 { return red(dark) }
        if fraction >= 0.75 { return orange(dark) }
        return base
    }
}

// MARK: - Protocol & Telemetry State Interface

protocol SystemMonitorControlling: AnyObject {
    var isEnabled: Bool { get }
    var showsMenuValues: Bool { get }
    var showsHoverPopover: Bool { get }
    var enabledModules: Set<SystemMonitorModule> { get }
    var comparisonTimeZoneID: String { get }
    var dashboardStyle: SystemMonitorDashboardStyle { get }
    var statusBarIconStyle: StatusBarIconStyle { get }
    var electricityBillingPlan: SystemMonitorReadings.ElectricityBillingPlan { get }
    var energyBillingSummary: SystemMonitorReadings.EnergyBillingSummary { get }
    var snapshot: SystemMonitorReadings.Snapshot? { get }
    var history: SystemMonitorReadings.History { get }
    func setEnabled(_ enabled: Bool)
    func setShowsMenuValues(_ show: Bool)
    func setShowsHoverPopover(_ show: Bool)
    func setModule(_ module: SystemMonitorModule, enabled: Bool)
    func setEnabledModules(_ modules: Set<SystemMonitorModule>)
    func setComparisonTimeZoneID(_ identifier: String)
    func setDashboardStyle(_ style: SystemMonitorDashboardStyle)
    func setStatusBarIconStyle(_ style: StatusBarIconStyle)
    func setElectricityBillingMode(_ mode: SystemMonitorReadings.ElectricityBillingMode)
    func setElectricityBaseRate(_ rate: Double)
    func resetCurrentMonthEnergy()
    func applyRecommendedPreset()
}

// MARK: - Shared TokenMonitor Primitives

func tmObserveDisplayOptions(onUpdate: @escaping () -> Void) -> NSObjectProtocol {
    NSWorkspace.shared.notificationCenter.addObserver(
        forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,
        object: nil,
        queue: .main
    ) { _ in onUpdate() }
}

func tmMakeLabel(_ text: String = "", size: CGFloat, weight: NSFont.Weight = .regular, monospaced: Bool = false) -> NSTextField {
    let label = NSTextField(labelWithString: text)
    label.font = monospaced ? .monospacedDigitSystemFont(ofSize: size, weight: weight) : .systemFont(ofSize: size, weight: weight)
    label.lineBreakMode = .byTruncatingTail
    label.isSelectable = false
    return label
}

func tmMakeIconView(symbolName: String, pointSize: CGFloat = 11.5) -> NSImageView {
    let view = NSImageView()
    view.translatesAutoresizingMaskIntoConstraints = false
    let config = NSImage.SymbolConfiguration(pointSize: pointSize, weight: .medium)
    view.image = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil)?.withSymbolConfiguration(config)
    view.imageScaling = .scaleProportionallyDown
    return view
}

private final class TokenMonitorLiveDotView: NSView {
    var active = false {
        didSet {
            if active != oldValue { needsDisplay = true }
        }
    }
    private var observer: NSObjectProtocol?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        observer = tmObserveDisplayOptions { [weak self] in self?.needsDisplay = true }
    }

    required init?(coder: NSCoder) { nil }
    deinit { if let observer { NSWorkspace.shared.notificationCenter.removeObserver(observer) } }

    override var intrinsicContentSize: NSSize { NSSize(width: 8, height: 8) }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        let dark = TokenMonitorPalette.isDark(effectiveAppearance)
        let color = active ? TokenMonitorPalette.accent(dark) : TokenMonitorPalette.muted(dark).withAlphaComponent(0.55)
        let dotRect = bounds.insetBy(dx: 1.5, dy: 1.5)
        if active && !TokenMonitorPalette.reduceTransparency {
            color.withAlphaComponent(0.32).setFill()
            NSBezierPath(ovalIn: bounds).fill()
        }
        color.setFill()
        NSBezierPath(ovalIn: dotRect).fill()
    }
}

final class TokenMonitorSparklineView: NSView {
    var values: [Double] = [] {
        didSet {
            if values != lastRenderedValues { needsDisplay = true }
        }
    }
    var maxValue: Double = 1.0 {
        didSet {
            if abs(maxValue - lastRenderedMaxValue) > 0.0001 { needsDisplay = true }
        }
    }
    var lineColor: NSColor? = nil {
        didSet {
            if lineColor != lastRenderedColor { needsDisplay = true }
        }
    }
    private var lastRenderedValues: [Double] = []
    private var lastRenderedMaxValue: Double = -1
    private var lastRenderedColor: NSColor?

    override var intrinsicContentSize: NSSize { NSSize(width: 50, height: 18) }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        lastRenderedMaxValue = -1
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        lastRenderedValues = values
        lastRenderedMaxValue = maxValue
        lastRenderedColor = lineColor
        guard values.count >= 2 else { return }
        let dark = TokenMonitorPalette.isDark(effectiveAppearance)
        let color = lineColor ?? TokenMonitorPalette.accent(dark)
        let ceiling = max(maxValue, values.max() ?? 1.0, 0.0001)
        let insetRect = bounds.insetBy(dx: 1, dy: 2)
        guard insetRect.width > 4, insetRect.height > 4 else { return }

        let linePath = NSBezierPath()
        let areaPath = NSBezierPath()
        let step = insetRect.width / CGFloat(max(1, values.count - 1))

        for (index, val) in values.enumerated() {
            let normalized = min(1, max(0, val / ceiling))
            let x = insetRect.minX + CGFloat(index) * step
            let y = insetRect.minY + CGFloat(normalized) * insetRect.height
            let point = NSPoint(x: x, y: y)
            if index == 0 {
                linePath.move(to: point)
                areaPath.move(to: NSPoint(x: x, y: insetRect.minY))
                areaPath.line(to: point)
            } else {
                linePath.line(to: point)
                areaPath.line(to: point)
            }
        }

        if let lastX = values.indices.last.map({ insetRect.minX + CGFloat($0) * step }) {
            areaPath.line(to: NSPoint(x: lastX, y: insetRect.minY))
            areaPath.close()
            NSGraphicsContext.saveGraphicsState()
            areaPath.addClip()
            NSGradient(colors: [color.withAlphaComponent(0.26), color.withAlphaComponent(0.0)])?.draw(in: insetRect, angle: -90)
            NSGraphicsContext.restoreGraphicsState()
        }

        linePath.lineWidth = 1.35
        linePath.lineJoinStyle = .round
        linePath.lineCapStyle = .round
        color.setStroke()
        linePath.stroke()
    }
}

final class TokenMonitorPillButton: NSButton {
    var isEmphasizedPill = false { didSet { needsDisplay = true } }
    private var hovered = false
    private var tracking: NSTrackingArea?
    private var observer: NSObjectProtocol?

    convenience init(title: String, symbolName: String? = nil, target: AnyObject?, action: Selector?) {
        self.init(frame: .zero)
        self.title = title
        self.target = target
        self.action = action
        isBordered = false
        bezelStyle = .inline
        font = .systemFont(ofSize: 11, weight: .medium)
        setButtonType(.momentaryPushIn)
        translatesAutoresizingMaskIntoConstraints = false
        if let symbolName {
            let config = NSImage.SymbolConfiguration(pointSize: 10.5, weight: .medium)
            image = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil)?.withSymbolConfiguration(config)
            imagePosition = title.isEmpty ? .imageOnly : .imageLeading
            imageHugsTitle = true
        }
        observer = tmObserveDisplayOptions { [weak self] in self?.updateStyling() }
        updateStyling()
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
    }

    required init?(coder: NSCoder) { nil }
    deinit { if let observer { NSWorkspace.shared.notificationCenter.removeObserver(observer) } }

    override var intrinsicContentSize: NSSize {
        let textWidth = (title as NSString).size(withAttributes: [.font: font ?? NSFont.systemFont(ofSize: 11)]).width
        let imageWidth: CGFloat = image == nil ? 0 : (title.isEmpty ? 14 : 17)
        let horizontalPadding: CGFloat = title.isEmpty ? 10 : 18
        return NSSize(width: ceil(textWidth + imageWidth + horizontalPadding), height: 22)
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self)
        addTrackingArea(area)
        tracking = area
    }

    override func mouseEntered(with event: NSEvent) {
        hovered = true
        updateStyling()
    }

    override func mouseExited(with event: NSEvent) {
        hovered = false
        updateStyling()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateStyling()
    }

    private struct StyleKey: Equatable {
        let title: String
        let dark: Bool
        let enabled: Bool
        let emphasized: Bool
        let hovered: Bool
        let reduceTransparency: Bool
        let highContrast: Bool
    }
    private var lastStyleKey: StyleKey?

    func updateStyling(force: Bool = false) {
        let dark = TokenMonitorPalette.isDark(effectiveAppearance)
        let key = StyleKey(
            title: title,
            dark: dark,
            enabled: isEnabled,
            emphasized: isEmphasizedPill,
            hovered: hovered,
            reduceTransparency: TokenMonitorPalette.reduceTransparency,
            highContrast: TokenMonitorPalette.highContrast
        )
        guard force || key != lastStyleKey else { return }
        lastStyleKey = key
        let fg = isEmphasizedPill ? TokenMonitorPalette.accent(dark) : TokenMonitorPalette.text(dark)
        let effectiveFg = isEnabled ? fg : fg.withAlphaComponent(0.45)
        contentTintColor = effectiveFg
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        attributedTitle = NSAttributedString(
            string: title,
            attributes: [
                .font: font ?? NSFont.systemFont(ofSize: 11, weight: .medium),
                .foregroundColor: effectiveFg,
                .paragraphStyle: paragraph
            ]
        )
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        let dark = TokenMonitorPalette.isDark(effectiveAppearance)
        let rect = bounds.insetBy(dx: 0.5, dy: 0.5)
        let radius = rect.height / 2
        let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
        NSGraphicsContext.saveGraphicsState()
        path.addClip()
        TokenMonitorPalette.pillFill(dark, hovered: hovered || isHighlighted, active: isEmphasizedPill).setFill()
        path.fill()
        if !TokenMonitorPalette.reduceTransparency {
            let topGlow = NSColor.white.withAlphaComponent(dark ? (hovered ? 0.16 : 0.10) : (hovered ? 0.65 : 0.45))
            NSGradient(colors: [topGlow, .clear])?.draw(in: rect, angle: -90)
        }
        NSGraphicsContext.restoreGraphicsState()
        if isEmphasizedPill {
            TokenMonitorPalette.accent(dark).withAlphaComponent(dark ? 0.44 : 0.38).setStroke()
            path.lineWidth = 0.9
            path.stroke()
        } else {
            TokenMonitorPalette.drawSpecularRim(in: rect, radius: radius, dark: dark, prominent: false, hovered: hovered || isHighlighted)
        }
        super.draw(dirtyRect)
    }
}

// MARK: - Main Window System Monitor Dashboard

final class SystemMonitorDashboardView: NSView {
    var onOpenFanSettings: (() -> Void)?
    var onOpenPreferences: (() -> Void)?
    var onToggleModule: ((SystemMonitorModule, Bool) -> Void)?
    var onApplyRecommendedPreset: (() -> Void)?

    private let liveDot = TokenMonitorLiveDotView(frame: .zero)
    private let headerTitle = tmMakeLabel("系统监控", size: 12, weight: .semibold)
    private let headerSummary = tmMakeLabel("", size: 10.5, weight: .regular)
    private let fanButton = TokenMonitorPillButton(title: "风扇调速", symbolName: "fanblades", target: nil, action: nil)
    private let prefsButton = TokenMonitorPillButton(title: "模块设置", symbolName: "slider.horizontal.3", target: nil, action: nil)

    private let boardView = StyledMonitorBoardView(presentation: .dashboard)
    private let emptyPromptRow = NSStackView()
    private var observer: NSObjectProtocol?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        translatesAutoresizingMaskIntoConstraints = false
        setContentHuggingPriority(.required, for: .vertical)
        setupUI()
        observer = tmObserveDisplayOptions { [weak self] in self?.refreshColors() }
    }

    required init?(coder: NSCoder) { nil }
    deinit { if let observer { NSWorkspace.shared.notificationCenter.removeObserver(observer) } }

    private func setupUI() {
        fanButton.target = self
        fanButton.action = #selector(fanButtonClicked)
        fanButton.toolTip = "打开内置 AppleSMC 风扇调速"

        prefsButton.target = self
        prefsButton.action = #selector(prefsButtonClicked)
        prefsButton.toolTip = "选择看板风格、监控模块、菜单栏图标与民用电价"

        let header = NSStackView(views: [liveDot, headerTitle, headerSummary, NSView(), fanButton, prefsButton])
        header.orientation = .horizontal
        header.alignment = .centerY
        header.spacing = 6

        buildEmptyPromptRow()

        let root = NSStackView(views: [header, boardView, emptyPromptRow])
        root.orientation = .vertical
        root.alignment = .leading
        root.spacing = 4
        root.translatesAutoresizingMaskIntoConstraints = false
        addSubview(root)

        NSLayoutConstraint.activate([
            liveDot.widthAnchor.constraint(equalToConstant: 8),
            liveDot.heightAnchor.constraint(equalToConstant: 8),
            root.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            root.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            root.topAnchor.constraint(equalTo: topAnchor, constant: 6),
            root.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -6),
            header.widthAnchor.constraint(equalTo: root.widthAnchor),
            boardView.widthAnchor.constraint(equalTo: root.widthAnchor),
            emptyPromptRow.widthAnchor.constraint(equalTo: root.widthAnchor)
        ])
        refreshColors()
    }

    private func buildEmptyPromptRow() {
        emptyPromptRow.orientation = .vertical
        emptyPromptRow.alignment = .leading
        emptyPromptRow.spacing = 5
        emptyPromptRow.translatesAutoresizingMaskIntoConstraints = false

        let recommendBtn = TokenMonitorPillButton(title: "推荐五项", symbolName: "sparkles", target: self, action: #selector(recommendedClicked))
        recommendBtn.toolTip = "内存 · 储存 · 网络 · 功耗与用电 · 风扇"
        recommendBtn.isEmphasizedPill = true
        recommendBtn.setContentCompressionResistancePriority(.required, for: .horizontal)

        let allModules = SystemMonitorModule.allCases
        let splitIdx = min(5, allModules.count)
        let firstRow = NSStackView()
        firstRow.orientation = .horizontal
        firstRow.alignment = .centerY
        firstRow.spacing = 5
        firstRow.addArrangedSubview(recommendBtn)
        for idx in 0..<splitIdx {
            let chip = TokenMonitorPillButton(title: allModules[idx].shortTitle, symbolName: nil, target: self, action: #selector(quickModuleChipClicked(_:)))
            chip.tag = idx
            chip.setContentCompressionResistancePriority(.required, for: .horizontal)
            firstRow.addArrangedSubview(chip)
        }
        firstRow.addArrangedSubview(NSView())
        emptyPromptRow.addArrangedSubview(firstRow)

        if splitIdx < allModules.count {
            let secondRow = NSStackView()
            secondRow.orientation = .horizontal
            secondRow.alignment = .centerY
            secondRow.spacing = 5
            for idx in splitIdx..<allModules.count {
                let chip = TokenMonitorPillButton(title: allModules[idx].shortTitle, symbolName: nil, target: self, action: #selector(quickModuleChipClicked(_:)))
                chip.tag = idx
                chip.setContentCompressionResistancePriority(.required, for: .horizontal)
                secondRow.addArrangedSubview(chip)
            }
            secondRow.addArrangedSubview(NSView())
            emptyPromptRow.addArrangedSubview(secondRow)
        }
    }

    @objc private func fanButtonClicked() { onOpenFanSettings?() }
    @objc private func prefsButtonClicked() { onOpenPreferences?() }
    @objc private func recommendedClicked() { onApplyRecommendedPreset?() }

    @objc private func quickModuleChipClicked(_ sender: NSButton) {
        let all = SystemMonitorModule.allCases
        guard sender.tag >= 0, sender.tag < all.count else { return }
        onToggleModule?(all[sender.tag], true)
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        refreshColors()
    }

    func refreshColors() {
        let dark = TokenMonitorPalette.isDark(effectiveAppearance)
        headerTitle.textColor = TokenMonitorPalette.text(dark)
        headerSummary.textColor = TokenMonitorPalette.muted(dark)
        fanButton.updateStyling()
        prefsButton.updateStyling()
        boardView.refreshAppearance()
        needsDisplay = true
    }

    func refresh(monitor: SystemMonitorControlling) {
        let ordered = SystemMonitorModule.allCases.filter { monitor.enabledModules.contains($0) }
        liveDot.active = monitor.isEnabled && !ordered.isEmpty
        if ordered.isEmpty {
            let emptySummary = "未开启任何监控项，点击右侧或下方选择"
            if headerSummary.stringValue != emptySummary { headerSummary.stringValue = emptySummary }
            if !boardView.isHidden { boardView.isHidden = true }
            if emptyPromptRow.isHidden { emptyPromptRow.isHidden = false }
        } else {
            let activeSummary = "\(monitor.dashboardStyle.shortTitle) · 已启用 \(ordered.count) 项"
            if headerSummary.stringValue != activeSummary { headerSummary.stringValue = activeSummary }
            if boardView.isHidden { boardView.isHidden = false }
            if !emptyPromptRow.isHidden { emptyPromptRow.isHidden = true }
            let fallbackBilling: SystemMonitorReadings.EnergyBillingSummary? =
                (monitor.snapshot != nil && monitor.snapshot?.power == nil && monitor.energyBillingSummary.monthWh > 0)
                ? monitor.energyBillingSummary
                : nil
            boardView.update(
                style: monitor.dashboardStyle,
                modules: ordered,
                snapshot: monitor.snapshot,
                history: monitor.history,
                fallbackBilling: fallbackBilling
            )
        }
    }

    func applyPreviewData(
        modules: Set<SystemMonitorModule>,
        snapshot: SystemMonitorReadings.Snapshot,
        history: SystemMonitorReadings.History,
        style: SystemMonitorDashboardStyle = .bento
    ) {
        let ordered = SystemMonitorModule.allCases.filter { modules.contains($0) }
        liveDot.active = !ordered.isEmpty
        headerSummary.stringValue = ordered.isEmpty ? "未开启任何监控项" : "\(style.shortTitle) · 已启用 \(ordered.count) 项"
        boardView.isHidden = ordered.isEmpty
        emptyPromptRow.isHidden = !ordered.isEmpty
        if !ordered.isEmpty {
            boardView.update(style: style, modules: ordered, snapshot: snapshot, history: history)
        }
        refreshColors()
    }

    override func draw(_ dirtyRect: NSRect) {
        let dark = TokenMonitorPalette.isDark(effectiveAppearance)
        let rect = bounds.insetBy(dx: 0.5, dy: 0.5)
        TokenMonitorPalette.drawLiquidGlassCard(in: rect, radius: 14, dark: dark, elevated: false, hovered: false)
    }
}

// MARK: - Preferences Settings Card

final class SystemMonitorPreferencesView: NSView, NSTextFieldDelegate {
    var onMasterToggle: ((Bool) -> Void)?
    var onMenuModeChanged: ((Bool) -> Void)?
    var onHoverToggle: ((Bool) -> Void)?
    var onModuleToggle: ((SystemMonitorModule, Bool) -> Void)?
    var onApplyRecommendedPreset: (() -> Void)?
    var onApplyAllModules: ((Bool) -> Void)?
    var onOpenFanSettings: (() -> Void)?
    var onComparisonTimeZoneChanged: ((String) -> Void)?
    var onDashboardStyleChanged: ((SystemMonitorDashboardStyle) -> Void)?
    var onStatusBarIconChanged: ((StatusBarIconStyle) -> Void)?
    var onElectricityModeChanged: ((SystemMonitorReadings.ElectricityBillingMode) -> Void)?
    var onElectricityBaseRateChanged: ((Double) -> Void)?
    var onResetMonthlyEnergy: (() -> Void)?

    private let masterSwitch = NSSwitch()
    private let dashboardStyleControl = NSSegmentedControl(labels: SystemMonitorDashboardStyle.allCases.map(\.shortTitle), trackingMode: .selectOne, target: nil, action: nil)
    private let statusIconPicker = NSPopUpButton()
    private let menuModeControl = NSSegmentedControl(labels: ["仅图标", "显示数值"], trackingMode: .selectOne, target: nil, action: nil)
    private let hoverSwitch = NSSwitch()
    private let comparisonZonePicker = NSPopUpButton()
    private let comparisonZoneRow = NSStackView()
    private let electricityModeControl = NSSegmentedControl(labels: ["民用阶梯", "固定单价"], trackingMode: .selectOne, target: nil, action: nil)
    private let electricityRateField = NSTextField()
    private let electricityRow = NSStackView()
    private let electricitySummaryLabel = tmMakeLabel("", size: 10.5, weight: .regular, monospaced: true)
    private let electricitySummaryRow = NSStackView()
    private var moduleSwitches: [SystemMonitorModule: NSSwitch] = [:]
    private var moduleIcons: [SystemMonitorModule: NSImageView] = [:]
    private var titleLabels: [NSTextField] = []
    private var mutedLabels: [NSTextField] = []
    private var presetButtons: [TokenMonitorPillButton] = []
    private var observer: NSObjectProtocol?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        translatesAutoresizingMaskIntoConstraints = false
        setupUI()
        observer = tmObserveDisplayOptions { [weak self] in self?.refreshColors() }
    }

    required init?(coder: NSCoder) { nil }
    deinit { if let observer { NSWorkspace.shared.notificationCenter.removeObserver(observer) } }

    private func setupUI() {
        let title = tmMakeLabel("系统监控", size: 13, weight: .semibold)
        let subtitle = tmMakeLabel("默认显示内存、储存、实时网速、功耗与风扇", size: 11)
        titleLabels.append(title)
        mutedLabels.append(subtitle)
        let headerLeft = NSStackView(views: [title, subtitle])
        headerLeft.orientation = .vertical
        headerLeft.alignment = .leading
        headerLeft.spacing = 2

        masterSwitch.controlSize = .small
        masterSwitch.target = self
        masterSwitch.action = #selector(masterChanged)
        masterSwitch.setAccessibilityLabel("启用系统监控")

        let headerRow = NSStackView(views: [headerLeft, NSView(), masterSwitch])
        headerRow.orientation = .horizontal
        headerRow.alignment = .centerY

        let styleLabel = tmMakeLabel("看板风格", size: 12)
        titleLabels.append(styleLabel)
        dashboardStyleControl.controlSize = .small
        dashboardStyleControl.target = self
        dashboardStyleControl.action = #selector(dashboardStyleChanged)
        dashboardStyleControl.setAccessibilityLabel("看板风格")
        dashboardStyleControl.toolTip = "方案 A Bento（默认）/ 方案 B 精密仪器 / 方案 C 活力光环"
        let styleRow = NSStackView(views: [styleLabel, NSView(), dashboardStyleControl])
        styleRow.orientation = .horizontal
        styleRow.alignment = .centerY

        let iconLabel = tmMakeLabel("菜单栏图标", size: 12)
        titleLabels.append(iconLabel)
        statusIconPicker.controlSize = .small
        statusIconPicker.target = self
        statusIconPicker.action = #selector(statusIconChanged)
        statusIconPicker.setAccessibilityLabel("菜单栏图标")
        statusIconPicker.widthAnchor.constraint(equalToConstant: 168).isActive = true
        for iconStyle in StatusBarIconStyle.allCases {
            statusIconPicker.addItem(withTitle: "\(iconStyle.title)（\(iconStyle.badgeText)）")
            if let item = statusIconPicker.lastItem {
                let img = iconStyle.makeTemplateImage(pointSize: 13)
                img.size = NSSize(width: 15, height: 15)
                item.image = img
                item.representedObject = iconStyle.rawValue
            }
        }
        let iconRow = NSStackView(views: [iconLabel, NSView(), statusIconPicker])
        iconRow.orientation = .horizontal
        iconRow.alignment = .centerY

        let menuLabel = tmMakeLabel("菜单栏显示", size: 12)
        titleLabels.append(menuLabel)
        menuModeControl.controlSize = .small
        menuModeControl.target = self
        menuModeControl.action = #selector(menuModeChanged)
        menuModeControl.setAccessibilityLabel("菜单栏显示模式")
        let menuRow = NSStackView(views: [menuLabel, NSView(), menuModeControl])
        menuRow.orientation = .horizontal
        menuRow.alignment = .centerY

        let hoverLabel = tmMakeLabel("菜单栏悬停显示悬浮窗", size: 12)
        let hoverDesc = tmMakeLabel("鼠标移至状态栏图标自动展示，移开收起", size: 10.5)
        titleLabels.append(hoverLabel)
        mutedLabels.append(hoverDesc)
        let hoverLeft = NSStackView(views: [hoverLabel, hoverDesc])
        hoverLeft.orientation = .vertical
        hoverLeft.alignment = .leading
        hoverLeft.spacing = 1

        hoverSwitch.controlSize = .small
        hoverSwitch.target = self
        hoverSwitch.action = #selector(hoverChanged)
        hoverSwitch.setAccessibilityLabel("菜单栏悬停显示悬浮窗")
        let hoverRow = NSStackView(views: [hoverLeft, NSView(), hoverSwitch])
        hoverRow.orientation = .horizontal
        hoverRow.alignment = .centerY

        let modulesTitle = tmMakeLabel("监控模块", size: 11, weight: .medium)
        mutedLabels.append(modulesTitle)

        let recommendBtn = TokenMonitorPillButton(title: "推荐五项", symbolName: "sparkles", target: self, action: #selector(recommendClicked))
        recommendBtn.toolTip = "内存 · 储存 · 网络 · 功耗与用电 · 风扇"
        let allOnBtn = TokenMonitorPillButton(title: "全开", symbolName: nil, target: self, action: #selector(allOnClicked))
        let allOffBtn = TokenMonitorPillButton(title: "全关", symbolName: nil, target: self, action: #selector(allOffClicked))
        let fanAppBtn = TokenMonitorPillButton(title: "内置风扇调速…", symbolName: "fanblades", target: self, action: #selector(fanAppClicked))
        let resetEnergyBtn = TokenMonitorPillButton(title: "重置本月", symbolName: "arrow.counterclockwise", target: self, action: #selector(resetMonthlyEnergyClicked))
        resetEnergyBtn.toolTip = "清空本月累计电量与电费统计"
        presetButtons = [recommendBtn, allOnBtn, allOffBtn, fanAppBtn, resetEnergyBtn]

        let actionsRow = NSStackView(views: [recommendBtn, allOnBtn, allOffBtn, NSView(), fanAppBtn])
        actionsRow.orientation = .horizontal
        actionsRow.alignment = .centerY
        actionsRow.spacing = 6

        let gridRows = NSStackView()
        gridRows.orientation = .vertical
        gridRows.alignment = .leading
        gridRows.spacing = 6

        let all = SystemMonitorModule.allCases
        var pair: [NSView] = []
        for (idx, module) in all.enumerated() {
            let cell = makeModuleToggleRow(module: module, tag: idx)
            pair.append(cell)
            if pair.count == 2 {
                let row = NSStackView(views: pair)
                row.orientation = .horizontal
                row.distribution = .fillEqually
                row.spacing = 8
                gridRows.addArrangedSubview(row)
                row.widthAnchor.constraint(equalTo: gridRows.widthAnchor).isActive = true
                pair.removeAll()
            }
        }
        if !pair.isEmpty {
            pair.append(NSView())
            let row = NSStackView(views: pair)
            row.orientation = .horizontal
            row.distribution = .fillEqually
            row.spacing = 8
            gridRows.addArrangedSubview(row)
            row.widthAnchor.constraint(equalTo: gridRows.widthAnchor).isActive = true
        }

        let electricityLabel = tmMakeLabel("民用电计费", size: 12)
        titleLabels.append(electricityLabel)
        electricityModeControl.controlSize = .small
        electricityModeControl.target = self
        electricityModeControl.action = #selector(electricityModeChanged)
        electricityModeControl.setAccessibilityLabel("民用电计费模式")
        electricityModeControl.toolTip = "民用阶梯：0-220度基础价，220-400度+0.05元，400度以上+0.30元"

        electricityRateField.controlSize = .small
        electricityRateField.font = .monospacedDigitSystemFont(ofSize: 11.5, weight: .medium)
        electricityRateField.alignment = .right
        electricityRateField.placeholderString = "0.55"
        electricityRateField.delegate = self
        electricityRateField.target = self
        electricityRateField.action = #selector(electricityRateCommitted)
        electricityRateField.setAccessibilityLabel("电价单价（元/度）")
        electricityRateField.toolTip = "输入民用一档或固定电价（元/度），按回车生效"
        electricityRateField.translatesAutoresizingMaskIntoConstraints = false
        electricityRateField.widthAnchor.constraint(equalToConstant: 56).isActive = true

        let rateUnitLabel = tmMakeLabel("元/度", size: 11)
        mutedLabels.append(rateUnitLabel)
        electricityRow.orientation = .horizontal
        electricityRow.alignment = .centerY
        electricityRow.spacing = 6
        [electricityLabel, NSView(), electricityModeControl, electricityRateField, rateUnitLabel].forEach(electricityRow.addArrangedSubview(_:))
        electricityRow.isHidden = true

        electricitySummaryLabel.maximumNumberOfLines = 2
        electricitySummaryLabel.lineBreakMode = .byWordWrapping
        electricitySummaryLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        mutedLabels.append(electricitySummaryLabel)
        electricitySummaryRow.orientation = .horizontal
        electricitySummaryRow.alignment = .centerY
        electricitySummaryRow.spacing = 8
        [electricitySummaryLabel, NSView(), resetEnergyBtn].forEach(electricitySummaryRow.addArrangedSubview(_:))
        electricitySummaryRow.isHidden = true

        let comparisonLabel = tmMakeLabel("对比时区", size: 12)
        titleLabels.append(comparisonLabel)
        comparisonZonePicker.controlSize = .small
        comparisonZonePicker.target = self
        comparisonZonePicker.action = #selector(comparisonZoneChanged)
        comparisonZonePicker.setAccessibilityLabel("对比时区")
        comparisonZonePicker.widthAnchor.constraint(equalToConstant: 226).isActive = true
        comparisonZoneRow.orientation = .horizontal
        comparisonZoneRow.alignment = .centerY
        [comparisonLabel, NSView(), comparisonZonePicker].forEach(comparisonZoneRow.addArrangedSubview(_:))
        comparisonZoneRow.isHidden = true

        let content = NSStackView(views: [headerRow, styleRow, iconRow, menuRow, hoverRow, modulesTitle, gridRows, electricityRow, electricitySummaryRow, comparisonZoneRow, actionsRow])
        content.orientation = .vertical
        content.alignment = .leading
        content.spacing = 9
        content.translatesAutoresizingMaskIntoConstraints = false
        addSubview(content)

        NSLayoutConstraint.activate([
            content.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            content.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
            content.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            content.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12),
            headerRow.widthAnchor.constraint(equalTo: content.widthAnchor),
            styleRow.widthAnchor.constraint(equalTo: content.widthAnchor),
            iconRow.widthAnchor.constraint(equalTo: content.widthAnchor),
            menuRow.widthAnchor.constraint(equalTo: content.widthAnchor),
            hoverRow.widthAnchor.constraint(equalTo: content.widthAnchor),
            gridRows.widthAnchor.constraint(equalTo: content.widthAnchor),
            electricityRow.widthAnchor.constraint(equalTo: content.widthAnchor),
            electricitySummaryRow.widthAnchor.constraint(equalTo: content.widthAnchor),
            comparisonZoneRow.widthAnchor.constraint(equalTo: content.widthAnchor),
            actionsRow.widthAnchor.constraint(equalTo: content.widthAnchor)
        ])
        refreshColors()
    }

    private func makeModuleToggleRow(module: SystemMonitorModule, tag: Int) -> NSView {
        let icon = tmMakeIconView(symbolName: module.symbolName, pointSize: 12)
        moduleIcons[module] = icon
        let label = tmMakeLabel(module.title, size: 11.5, weight: .medium)
        label.toolTip = module.subtitle
        titleLabels.append(label)

        let toggle = NSSwitch()
        toggle.controlSize = .mini
        toggle.tag = tag
        toggle.target = self
        toggle.action = #selector(moduleSwitchChanged(_:))
        toggle.setAccessibilityLabel("监控 \(module.title)")
        moduleSwitches[module] = toggle

        let row = NSStackView(views: [icon, label, NSView(), toggle])
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 6
        row.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            icon.widthAnchor.constraint(equalToConstant: 14),
            icon.heightAnchor.constraint(equalToConstant: 14)
        ])
        return row
    }

    @objc private func masterChanged() { onMasterToggle?(masterSwitch.state == .on) }
    @objc private func dashboardStyleChanged() {
        let all = SystemMonitorDashboardStyle.allCases
        let idx = dashboardStyleControl.selectedSegment
        guard idx >= 0, idx < all.count else { return }
        onDashboardStyleChanged?(all[idx])
    }
    @objc private func statusIconChanged() {
        guard let raw = statusIconPicker.selectedItem?.representedObject as? String,
              let style = StatusBarIconStyle(rawValue: raw) else { return }
        onStatusBarIconChanged?(style)
    }
    @objc private func menuModeChanged() { onMenuModeChanged?(menuModeControl.selectedSegment == 1) }
    @objc private func hoverChanged() { onHoverToggle?(hoverSwitch.state == .on) }
    @objc private func recommendClicked() { onApplyRecommendedPreset?() }
    @objc private func allOnClicked() { onApplyAllModules?(true) }
    @objc private func allOffClicked() { onApplyAllModules?(false) }
    @objc private func fanAppClicked() { onOpenFanSettings?() }

    @objc private func comparisonZoneChanged() {
        if let identifier = comparisonZonePicker.selectedItem?.title {
            onComparisonTimeZoneChanged?(identifier)
        }
    }

    @objc private func electricityModeChanged() {
        let mode: SystemMonitorReadings.ElectricityBillingMode = electricityModeControl.selectedSegment == 1 ? .flatRate : .residentialTiered
        onElectricityModeChanged?(mode)
    }

    @objc private func electricityRateCommitted() {
        commitElectricityRateField()
    }

    @objc private func resetMonthlyEnergyClicked() {
        onResetMonthlyEnergy?()
    }

    func controlTextDidEndEditing(_ obj: Notification) {
        guard obj.object as? NSTextField === electricityRateField else { return }
        commitElectricityRateField()
    }

    private func commitElectricityRateField() {
        let trimmed = electricityRateField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let parsed = Double(trimmed), parsed.isFinite, parsed >= 0.05, parsed <= 10.0 else {
            return
        }
        onElectricityBaseRateChanged?(parsed)
    }

    @objc private func moduleSwitchChanged(_ sender: NSSwitch) {
        let all = SystemMonitorModule.allCases
        guard sender.tag >= 0, sender.tag < all.count else { return }
        onModuleToggle?(all[sender.tag], sender.state == .on)
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        refreshColors()
    }

    func refreshColors() {
        let dark = TokenMonitorPalette.isDark(effectiveAppearance)
        for label in titleLabels { label.textColor = TokenMonitorPalette.text(dark) }
        for label in mutedLabels { label.textColor = TokenMonitorPalette.muted(dark) }
        for (module, icon) in moduleIcons {
            icon.contentTintColor = TokenMonitorPalette.moduleColor(module, dark: dark)
        }
        for button in presetButtons { button.updateStyling() }
        needsDisplay = true
    }

    func refresh(monitor: SystemMonitorControlling) {
        let masterState: NSControl.StateValue = monitor.isEnabled ? .on : .off
        if masterSwitch.state != masterState { masterSwitch.state = masterState }
        if let styleIdx = SystemMonitorDashboardStyle.allCases.firstIndex(of: monitor.dashboardStyle),
           dashboardStyleControl.selectedSegment != styleIdx {
            dashboardStyleControl.selectedSegment = styleIdx
        }
        if dashboardStyleControl.isEnabled != monitor.isEnabled { dashboardStyleControl.isEnabled = monitor.isEnabled }
        if let iconIdx = StatusBarIconStyle.allCases.firstIndex(of: monitor.statusBarIconStyle),
           statusIconPicker.indexOfSelectedItem != iconIdx {
            statusIconPicker.selectItem(at: iconIdx)
        }
        let menuSeg = monitor.showsMenuValues ? 1 : 0
        if menuModeControl.selectedSegment != menuSeg { menuModeControl.selectedSegment = menuSeg }
        if menuModeControl.isEnabled != monitor.isEnabled { menuModeControl.isEnabled = monitor.isEnabled }
        let hoverState: NSControl.StateValue = monitor.showsHoverPopover ? .on : .off
        if hoverSwitch.state != hoverState { hoverSwitch.state = hoverState }
        if hoverSwitch.isEnabled != monitor.isEnabled { hoverSwitch.isEnabled = monitor.isEnabled }
        for (module, toggle) in moduleSwitches {
            let state: NSControl.StateValue = monitor.enabledModules.contains(module) ? .on : .off
            if toggle.state != state { toggle.state = state }
        }

        let showsElectricity = monitor.isEnabled && monitor.enabledModules.contains(.power)
        if electricityRow.isHidden == showsElectricity { electricityRow.isHidden = !showsElectricity }
        if electricitySummaryRow.isHidden == showsElectricity { electricitySummaryRow.isHidden = !showsElectricity }
        if showsElectricity {
            let plan = monitor.electricityBillingPlan
            let modeSeg = plan.mode == .flatRate ? 1 : 0
            if electricityModeControl.selectedSegment != modeSeg {
                electricityModeControl.selectedSegment = modeSeg
            }
            let isEditingRate = electricityRateField.currentEditor() != nil
            let formattedRate = SystemMonitorFormatter.formatUnitPrice(plan.baseRatePerKWh)
            if !isEditingRate && electricityRateField.stringValue != formattedRate {
                electricityRateField.stringValue = formattedRate
            }
            let summary = monitor.energyBillingSummary
            let todayText = SystemMonitorFormatter.formatEnergyKWh(summary.todayWh)
            let monthText = SystemMonitorFormatter.formatMonthlyKWh(summary.monthWh)
            let monthCost = SystemMonitorFormatter.formatCurrency(summary.monthCost)
            let estText = SystemMonitorFormatter.formatMonthlyKWh(summary.estimatedMonthWh)
            let estCost = SystemMonitorFormatter.formatCurrency(summary.estimatedMonthCost)
            let summaryText = "今日 \(todayText) · 本月 \(monthText) (\(monthCost)) · 预计月用 \(estText) (\(estCost))"
            if electricitySummaryLabel.stringValue != summaryText {
                electricitySummaryLabel.stringValue = summaryText
            }
        }

        let showsComparisonZone = monitor.isEnabled && monitor.enabledModules.contains(.timeZones)
        if comparisonZoneRow.isHidden == showsComparisonZone { comparisonZoneRow.isHidden = !showsComparisonZone }
        if showsComparisonZone {
            if comparisonZonePicker.numberOfItems == 0 {
                comparisonZonePicker.addItems(withTitles: ["UTC"] + TimeZone.knownTimeZoneIdentifiers.filter { $0 != "UTC" })
            }
            let identifier = monitor.comparisonTimeZoneID
            if comparisonZonePicker.item(withTitle: identifier) == nil {
                comparisonZonePicker.addItem(withTitle: identifier)
            }
            if comparisonZonePicker.selectedItem?.title != identifier {
                comparisonZonePicker.selectItem(withTitle: identifier)
            }
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        let dark = TokenMonitorPalette.isDark(effectiveAppearance)
        let rect = bounds.insetBy(dx: 0.5, dy: 0.5)
        TokenMonitorPalette.drawLiquidGlassCard(in: rect, radius: 14, dark: dark, elevated: true, hovered: false)
    }
}

// MARK: - Menu Bar Hover Floating HUD Geometry & Controller

enum StatusHoverGeometry {
    static func panelFrame(anchorRect: NSRect, panelSize: NSSize, visibleScreenFrame: NSRect, verticalGap: CGFloat = 6) -> NSRect {
        let rawX = anchorRect.midX - panelSize.width / 2.0
        let minX = visibleScreenFrame.minX + 8
        let maxX = max(minX, visibleScreenFrame.maxX - panelSize.width - 8)
        let clampedX = min(maxX, max(minX, rawX))
        let y = max(visibleScreenFrame.minY + 8, anchorRect.minY - verticalGap - panelSize.height)
        return NSRect(x: clampedX.rounded(), y: y.rounded(), width: panelSize.width, height: panelSize.height)
    }

    static func isPointInHoverRegion(_ point: NSPoint, anchorRect: NSRect, panelFrame: NSRect) -> Bool {
        let paddedAnchor = anchorRect.insetBy(dx: -4, dy: -4)
        if paddedAnchor.contains(point) { return true }
        let paddedPanel = panelFrame.insetBy(dx: -6, dy: -6)
        if paddedPanel.contains(point) { return true }
        let bridgeMinX = min(paddedAnchor.minX, paddedPanel.minX)
        let bridgeMaxX = max(paddedAnchor.maxX, paddedPanel.maxX)
        let bridgeMinY = min(paddedPanel.maxY, paddedAnchor.minY)
        let bridgeMaxY = max(paddedPanel.maxY, paddedAnchor.minY)
        let bridge = NSRect(x: bridgeMinX, y: bridgeMinY, width: max(1, bridgeMaxX - bridgeMinX), height: max(1, bridgeMaxY - bridgeMinY))
        return bridge.contains(point)
    }
}

final class StatusBarHoverOverlayView: NSView {
    var onMouseEntered: (() -> Void)?
    var onMouseExited: (() -> Void)?
    private var tracking: NSTrackingArea?

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self)
        addTrackingArea(area)
        tracking = area
    }

    override func mouseEntered(with event: NSEvent) {
        onMouseEntered?()
    }

    override func mouseExited(with event: NSEvent) {
        onMouseExited?()
    }
}

enum NativeLiquidGlass {
    static func makeView(frame: NSRect, cornerRadius: CGFloat, contentView: NSView) -> NSView? {
        guard #available(macOS 26.0, *),
              let glassClass = NSClassFromString("NSGlassEffectView") as? NSView.Type else {
            return nil
        }
        let view = glassClass.init(frame: frame)
        guard view.responds(to: NSSelectorFromString("setContentView:")) else { return nil }
        if view.responds(to: NSSelectorFromString("setStyle:")) {
            view.setValue(0, forKey: "style")
        }
        if view.responds(to: NSSelectorFromString("setCornerRadius:")) {
            view.setValue(cornerRadius, forKey: "cornerRadius")
        }
        view.setValue(contentView, forKey: "contentView")
        return view
    }

    static func setTintColor(_ color: NSColor?, on view: NSView) {
        guard view.responds(to: NSSelectorFromString("setTintColor:")) else { return }
        view.setValue(color, forKey: "tintColor")
    }

    static func setContentView(_ contentView: NSView?, on view: NSView) {
        guard view.responds(to: NSSelectorFromString("setContentView:")) else { return }
        view.setValue(contentView, forKey: "contentView")
    }

    static func contentView(of view: NSView) -> NSView? {
        guard view.responds(to: NSSelectorFromString("contentView")) else { return nil }
        return view.value(forKey: "contentView") as? NSView
    }
}

private final class LiquidGlassRimOverlayView: NSView {
    private let radius: CGFloat
    private let prominent: Bool

    init(cornerRadius: CGFloat, prominent: Bool = true) {
        self.radius = cornerRadius
        self.prominent = prominent
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
    }

    required init?(coder: NSCoder) { nil }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        let dark = TokenMonitorPalette.isDark(effectiveAppearance)
        let rect = bounds.insetBy(dx: 0.5, dy: 0.5)
        if !TokenMonitorPalette.reduceTransparency && !TokenMonitorPalette.highContrast {
            let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
            NSGraphicsContext.saveGraphicsState()
            path.addClip()
            let sheen = NSColor.white.withAlphaComponent(dark ? 0.08 : 0.24)
            NSGradient(colors: [sheen, .clear])?.draw(in: NSRect(x: rect.minX, y: rect.maxY - min(rect.height * 0.35, 72), width: rect.width, height: min(rect.height * 0.35, 72)), angle: -90)
            NSGraphicsContext.restoreGraphicsState()
        }
        TokenMonitorPalette.drawSpecularRim(in: rect, radius: radius, dark: dark, prominent: prominent)
    }
}

private final class TokenMonitorHUDContainerView: NSView {
    let contentHostView = NSView()
    private var glassBackingView: NSView?
    private let legacyEffectView = NSVisualEffectView()
    private let rimOverlay = LiquidGlassRimOverlayView(cornerRadius: 18, prominent: true)
    private var observer: NSObjectProtocol?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.cornerRadius = 18
        layer?.masksToBounds = true

        contentHostView.translatesAutoresizingMaskIntoConstraints = false

        if let glass = NativeLiquidGlass.makeView(frame: frameRect, cornerRadius: 18, contentView: contentHostView) {
            glass.translatesAutoresizingMaskIntoConstraints = false
            addSubview(glass)
            NSLayoutConstraint.activate([
                glass.leadingAnchor.constraint(equalTo: leadingAnchor),
                glass.trailingAnchor.constraint(equalTo: trailingAnchor),
                glass.topAnchor.constraint(equalTo: topAnchor),
                glass.bottomAnchor.constraint(equalTo: bottomAnchor)
            ])
            glassBackingView = glass
        } else {
            legacyEffectView.material = .hudWindow
            legacyEffectView.blendingMode = .behindWindow
            legacyEffectView.state = .active
            legacyEffectView.wantsLayer = true
            legacyEffectView.layer?.cornerRadius = 18
            legacyEffectView.layer?.masksToBounds = true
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

        addSubview(rimOverlay)
        NSLayoutConstraint.activate([
            rimOverlay.leadingAnchor.constraint(equalTo: leadingAnchor),
            rimOverlay.trailingAnchor.constraint(equalTo: trailingAnchor),
            rimOverlay.topAnchor.constraint(equalTo: topAnchor),
            rimOverlay.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])

        observer = tmObserveDisplayOptions { [weak self] in self?.updateAccessibility() }
        updateAccessibility()
    }

    required init?(coder: NSCoder) { nil }
    deinit { if let observer { NSWorkspace.shared.notificationCenter.removeObserver(observer) } }

    func updateAccessibility() {
        let reduced = TokenMonitorPalette.reduceTransparency
        let dark = TokenMonitorPalette.isDark(effectiveAppearance)
        if let glass = glassBackingView {
            glass.isHidden = reduced
            if !reduced {
                NativeLiquidGlass.setTintColor(
                    TokenMonitorPalette.color(dark ? 0x282D34 : 0xF4F6FA, alpha: dark ? 0.24 : 0.30),
                    on: glass
                )
            }
            if reduced {
                if contentHostView.superview !== self {
                    NativeLiquidGlass.setContentView(nil, on: glass)
                    addSubview(contentHostView, positioned: .below, relativeTo: rimOverlay)
                    NSLayoutConstraint.activate([
                        contentHostView.leadingAnchor.constraint(equalTo: leadingAnchor),
                        contentHostView.trailingAnchor.constraint(equalTo: trailingAnchor),
                        contentHostView.topAnchor.constraint(equalTo: topAnchor),
                        contentHostView.bottomAnchor.constraint(equalTo: bottomAnchor)
                    ])
                }
            } else if NativeLiquidGlass.contentView(of: glass) !== contentHostView {
                contentHostView.removeFromSuperview()
                NativeLiquidGlass.setContentView(contentHostView, on: glass)
            }
        } else {
            legacyEffectView.isHidden = reduced
        }
        rimOverlay.needsDisplay = true
        needsDisplay = true
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateAccessibility()
    }

    override func draw(_ dirtyRect: NSRect) {
        let dark = TokenMonitorPalette.isDark(effectiveAppearance)
        let path = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 18, yRadius: 18)
        if TokenMonitorPalette.reduceTransparency {
            TokenMonitorPalette.glassBackground(dark).setFill()
            path.fill()
        } else if glassBackingView == nil {
            TokenMonitorPalette.glassBackground(dark).setFill()
            path.fill()
        }
    }
}

final class SystemMonitorHoverPanelController {
    var shortcutDisplayProvider: (() -> String)?
    var isMenuOpenProvider: (() -> Bool)?
    var onOpenMainWindow: (() -> Void)?
    var onOpenPreferences: (() -> Void)?
    var onOpenFanSettings: (() -> Void)?

    private weak var statusItem: NSStatusItem?
    private let monitor: SystemMonitorControlling

    private let panel: NSPanel
    private let container = TokenMonitorHUDContainerView(frame: .zero)
    private let liveDot = TokenMonitorLiveDotView(frame: .zero)
    private let headerLabel = tmMakeLabel("系统监控", size: 12, weight: .semibold)
    private let shortcutBadge = TokenMonitorPillButton(title: "⌘3", symbolName: nil, target: nil, action: nil)
    private let settingsButton = TokenMonitorPillButton(title: "", symbolName: "gearshape", target: nil, action: nil)
    private let boardView = StyledMonitorBoardView(presentation: .hoverHUD)
    private let emptyPromptBox = NSStackView()
    private let fanButton = TokenMonitorPillButton(title: "风扇调速", symbolName: "fanblades", target: nil, action: nil)
    private let openAppButton = TokenMonitorPillButton(title: "打开轻唤", symbolName: "macwindow", target: nil, action: nil)

    private var enterTimer: DispatchWorkItem?
    private var leaveTimer: DispatchWorkItem?
    private var watchdogTimer: Timer?
    private var globalMouseMonitor: Any?
    private var localMouseMonitor: Any?
    private var globalClickMonitor: Any?
    private var isVisibleState = false

    init(statusItem: NSStatusItem?, monitor: SystemMonitorControlling) {
        self.statusItem = statusItem
        self.monitor = monitor
        self.panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 328, height: 220),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.isMovable = false
        panel.contentView = container
        buildContent()
    }

    deinit {
        tearDownTracking()
        enterTimer?.cancel()
        leaveTimer?.cancel()
    }

    private func buildContent() {
        shortcutBadge.target = self
        shortcutBadge.action = #selector(openMainWindowClicked)
        shortcutBadge.toolTip = "快捷键呼出 AiGoodChange 主窗口"

        settingsButton.target = self
        settingsButton.action = #selector(openPreferencesClicked)
        settingsButton.toolTip = "系统监控设置"

        fanButton.target = self
        fanButton.action = #selector(openFanClicked)
        fanButton.toolTip = "打开内置 AppleSMC 风扇调速"

        openAppButton.target = self
        openAppButton.action = #selector(openMainWindowClicked)
        openAppButton.isEmphasizedPill = true

        let header = NSStackView(views: [liveDot, headerLabel, NSView(), shortcutBadge, settingsButton])
        header.orientation = .horizontal
        header.alignment = .centerY
        header.spacing = 6

        buildEmptyPromptBox()

        let footer = NSStackView(views: [fanButton, NSView(), openAppButton])
        footer.orientation = .horizontal
        footer.alignment = .centerY
        footer.spacing = 6

        let root = NSStackView(views: [header, boardView, emptyPromptBox, footer])
        root.orientation = .vertical
        root.alignment = .leading
        root.spacing = 8
        root.translatesAutoresizingMaskIntoConstraints = false
        let host = container.contentHostView
        host.addSubview(root)

        NSLayoutConstraint.activate([
            liveDot.widthAnchor.constraint(equalToConstant: 8),
            liveDot.heightAnchor.constraint(equalToConstant: 8),
            root.leadingAnchor.constraint(equalTo: host.leadingAnchor, constant: 12),
            root.trailingAnchor.constraint(equalTo: host.trailingAnchor, constant: -12),
            root.topAnchor.constraint(equalTo: host.topAnchor, constant: 12),
            root.bottomAnchor.constraint(equalTo: host.bottomAnchor, constant: -12),
            header.widthAnchor.constraint(equalTo: root.widthAnchor),
            boardView.widthAnchor.constraint(equalTo: root.widthAnchor),
            emptyPromptBox.widthAnchor.constraint(equalTo: root.widthAnchor),
            footer.widthAnchor.constraint(equalTo: root.widthAnchor)
        ])
    }

    private func buildEmptyPromptBox() {
        emptyPromptBox.orientation = .vertical
        emptyPromptBox.alignment = .leading
        emptyPromptBox.spacing = 6

        let hint = tmMakeLabel("尚未选择监控模块，点选立即启用：", size: 11)
        hint.tag = 999
        let recommend = TokenMonitorPillButton(title: "推荐五项（内存/储存/网络/功耗/风扇）", symbolName: "sparkles", target: self, action: #selector(recommendClicked))
        recommend.isEmphasizedPill = true

        let row1 = NSStackView()
        let row2 = NSStackView()
        for row in [row1, row2] {
            row.orientation = .horizontal
            row.spacing = 5
            row.alignment = .centerY
        }
        let all = SystemMonitorModule.allCases
        let splitIndex = (all.count + 1) / 2
        for (idx, module) in all.enumerated() {
            let chip = TokenMonitorPillButton(title: module.shortTitle, symbolName: nil, target: self, action: #selector(chipClicked(_:)))
            chip.tag = idx
            if idx < splitIndex { row1.addArrangedSubview(chip) } else { row2.addArrangedSubview(chip) }
        }
        row1.addArrangedSubview(NSView())
        row2.addArrangedSubview(NSView())

        emptyPromptBox.addArrangedSubview(hint)
        emptyPromptBox.addArrangedSubview(recommend)
        emptyPromptBox.addArrangedSubview(row1)
        emptyPromptBox.addArrangedSubview(row2)
    }

    @objc private func openMainWindowClicked() {
        dismissImmediately()
        onOpenMainWindow?()
    }

    @objc private func openPreferencesClicked() {
        dismissImmediately()
        onOpenPreferences?()
    }

    @objc private func openFanClicked() {
        dismissImmediately()
        onOpenFanSettings?()
    }

    @objc private func recommendClicked() {
        monitor.applyRecommendedPreset()
        refresh()
    }

    @objc private func chipClicked(_ sender: NSButton) {
        let all = SystemMonitorModule.allCases
        guard sender.tag >= 0, sender.tag < all.count else { return }
        monitor.setModule(all[sender.tag], enabled: true)
        refresh()
    }

    func handleStatusItemMouseEntered() {
        guard monitor.isEnabled, monitor.showsHoverPopover, isMenuOpenProvider?() != true else { return }
        leaveTimer?.cancel()
        leaveTimer = nil
        guard !isVisibleState, enterTimer == nil else { return }

        let task = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.enterTimer = nil
            guard self.monitor.isEnabled, self.monitor.showsHoverPopover, self.isMenuOpenProvider?() != true else { return }
            guard let anchor = self.anchorScreenRect(), anchor.insetBy(dx: -4, dy: -4).contains(NSEvent.mouseLocation) else { return }
            self.present(anchorRect: anchor)
        }
        enterTimer = task
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12, execute: task)
    }

    func handleStatusItemMouseExited() {
        enterTimer?.cancel()
        enterTimer = nil
        scheduleDismissIfOutside()
    }

    func dismissImmediately() {
        enterTimer?.cancel()
        enterTimer = nil
        leaveTimer?.cancel()
        leaveTimer = nil
        tearDownTracking()
        if isVisibleState {
            isVisibleState = false
            panel.orderOut(nil)
            NotificationCenter.default.post(name: .systemMonitorPopoverVisibilityChanged, object: false)
        }
    }

    func refresh() {
        guard isVisibleState else { return }
        if !monitor.isEnabled || !monitor.showsHoverPopover {
            dismissImmediately()
            return
        }
        let structureChanged = populate(
            modules: monitor.enabledModules,
            snapshot: monitor.snapshot,
            history: monitor.history,
            shortcutLabel: shortcutDisplayProvider?() ?? "⌘3"
        )
        if structureChanged, let anchor = anchorScreenRect() {
            resizeAndPosition(anchorRect: anchor)
        } else if let anchor = anchorScreenRect() {
            let targetSize = fittingPanelSize()
            if abs(targetSize.height - panel.frame.height) > 1.0 {
                resizeAndPosition(anchorRect: anchor)
            }
        }
    }

    func renderPreviewPNG(
        appearance: NSAppearance.Name,
        snapshot: SystemMonitorReadings.Snapshot,
        history: SystemMonitorReadings.History,
        enabledModules: Set<SystemMonitorModule>,
        shortcutLabel: String,
        style: SystemMonitorDashboardStyle? = nil
    ) -> Data? {
        panel.appearance = NSAppearance(named: appearance)
        _ = populate(
            modules: enabledModules,
            snapshot: snapshot,
            history: history,
            shortcutLabel: shortcutLabel,
            styleOverride: style,
            forcePalette: true
        )
        let targetSize = fittingPanelSize()
        panel.setContentSize(targetSize)
        container.layoutSubtreeIfNeeded()
        var pngData: Data?
        panel.effectiveAppearance.performAsCurrentDrawingAppearance {
            guard let bitmap = container.bitmapImageRepForCachingDisplay(in: container.bounds) else { return }
            container.cacheDisplay(in: container.bounds, to: bitmap)
            pngData = bitmap.representation(using: .png, properties: [:])
        }
        return pngData
    }

    @discardableResult
    private func populate(
        modules: Set<SystemMonitorModule>,
        snapshot: SystemMonitorReadings.Snapshot?,
        history: SystemMonitorReadings.History,
        shortcutLabel: String,
        styleOverride: SystemMonitorDashboardStyle? = nil,
        forcePalette: Bool = false
    ) -> Bool {
        if shortcutBadge.title != shortcutLabel {
            shortcutBadge.title = shortcutLabel
            shortcutBadge.updateStyling()
        }
        let ordered = SystemMonitorModule.allCases.filter { modules.contains($0) }
        liveDot.active = !ordered.isEmpty
        var structureChanged = false
        if ordered.isEmpty {
            if !boardView.isHidden { boardView.isHidden = true; structureChanged = true }
            if emptyPromptBox.isHidden { emptyPromptBox.isHidden = false; structureChanged = true }
        } else {
            if boardView.isHidden { boardView.isHidden = false; structureChanged = true }
            if !emptyPromptBox.isHidden { emptyPromptBox.isHidden = true; structureChanged = true }
            let fallbackBilling: SystemMonitorReadings.EnergyBillingSummary? =
                (snapshot != nil && snapshot?.power == nil && monitor.energyBillingSummary.monthWh > 0)
                ? monitor.energyBillingSummary
                : nil
            let changed = boardView.update(
                style: styleOverride ?? monitor.dashboardStyle,
                modules: ordered,
                snapshot: snapshot,
                history: history,
                fallbackBilling: fallbackBilling
            )
            if changed { structureChanged = true }
        }
        if forcePalette || structureChanged {
            applyPaletteColors()
        }
        return structureChanged
    }

    private func applyPaletteColors() {
        let dark = TokenMonitorPalette.isDark(panel.effectiveAppearance)
        headerLabel.textColor = TokenMonitorPalette.text(dark)
        if let hint = emptyPromptBox.viewWithTag(999) as? NSTextField {
            hint.textColor = TokenMonitorPalette.muted(dark)
        }
        for button in [shortcutBadge, settingsButton, fanButton, openAppButton] {
            button.updateStyling()
        }
        boardView.refreshAppearance()
    }

    private func fittingPanelSize() -> NSSize {
        container.layoutSubtreeIfNeeded()
        let fitting = container.fittingSize
        return NSSize(width: 328, height: max(120, fitting.height))
    }

    private func anchorScreenRect() -> NSRect? {
        guard let button = statusItem?.button, let buttonWindow = button.window else { return nil }
        return buttonWindow.convertToScreen(button.convert(button.bounds, to: nil))
    }

    private func resizeAndPosition(anchorRect: NSRect) {
        let size = fittingPanelSize()
        let screenFrame = statusItem?.button?.window?.screen?.visibleFrame
            ?? NSScreen.main?.visibleFrame
            ?? NSRect(x: 0, y: 0, width: 1280, height: 800)
        let frame = StatusHoverGeometry.panelFrame(anchorRect: anchorRect, panelSize: size, visibleScreenFrame: screenFrame)
        panel.setFrame(frame, display: true)
    }

    private func present(anchorRect: NSRect) {
        isVisibleState = true
        NotificationCenter.default.post(name: .systemMonitorPopoverVisibilityChanged, object: true)
        _ = populate(
            modules: monitor.enabledModules,
            snapshot: monitor.snapshot,
            history: monitor.history,
            shortcutLabel: shortcutDisplayProvider?() ?? "⌘3",
            forcePalette: true
        )
        resizeAndPosition(anchorRect: anchorRect)
        panel.alphaValue = TokenMonitorPalette.reduceMotion ? 1.0 : 0.0
        panel.orderFrontRegardless()
        if !TokenMonitorPalette.reduceMotion {
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.14
                ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
                panel.animator().alphaValue = 1.0
            }
        }
        installTracking()
    }

    private func installTracking() {
        tearDownTracking()
        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved]) { [weak self] _ in
            self?.checkMouseLocation()
        }
        localMouseMonitor = NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved]) { [weak self] event in
            self?.checkMouseLocation()
            return event
        }
        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            self?.dismissImmediately()
        }
        let timer = Timer(timeInterval: 0.15, repeats: true) { [weak self] _ in
            self?.checkMouseLocation()
        }
        timer.tolerance = 0.05
        RunLoop.main.add(timer, forMode: .common)
        watchdogTimer = timer
    }

    private func tearDownTracking() {
        if let globalMouseMonitor { NSEvent.removeMonitor(globalMouseMonitor) }
        if let localMouseMonitor { NSEvent.removeMonitor(localMouseMonitor) }
        if let globalClickMonitor { NSEvent.removeMonitor(globalClickMonitor) }
        globalMouseMonitor = nil
        localMouseMonitor = nil
        globalClickMonitor = nil
        watchdogTimer?.invalidate()
        watchdogTimer = nil
    }

    private func checkMouseLocation() {
        guard isVisibleState else { return }
        guard let anchor = anchorScreenRect() else {
            dismissImmediately()
            return
        }
        if StatusHoverGeometry.isPointInHoverRegion(NSEvent.mouseLocation, anchorRect: anchor, panelFrame: panel.frame) {
            leaveTimer?.cancel()
            leaveTimer = nil
        } else {
            scheduleDismissIfOutside()
        }
    }

    private func scheduleDismissIfOutside() {
        guard isVisibleState, leaveTimer == nil else { return }
        let task = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.leaveTimer = nil
            guard self.isVisibleState else { return }
            guard let anchor = self.anchorScreenRect(),
                  StatusHoverGeometry.isPointInHoverRegion(NSEvent.mouseLocation, anchorRect: anchor, panelFrame: self.panel.frame) else {
                self.fadeOutAndHide()
                return
            }
        }
        leaveTimer = task
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18, execute: task)
    }

    private func fadeOutAndHide() {
        tearDownTracking()
        guard isVisibleState else { return }
        isVisibleState = false
        NotificationCenter.default.post(name: .systemMonitorPopoverVisibilityChanged, object: false)
        if TokenMonitorPalette.reduceMotion {
            panel.orderOut(nil)
            return
        }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.12
            panel.animator().alphaValue = 0.0
        }, completionHandler: { [weak self] in
            guard let self, !self.isVisibleState else { return }
            self.panel.orderOut(nil)
            self.panel.alphaValue = 1.0
        })
    }
}

extension Notification.Name {
    static let systemMonitorPopoverVisibilityChanged = Notification.Name("quickToggle.systemMonitorPopoverVisibilityChanged")
}
