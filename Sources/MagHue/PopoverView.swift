import MagHueCore
import SwiftUI

/// The popover's interface state — what would normally be `@State` properties
/// on the view. On the macOS 27 SDK `@State` is a compiler macro whose plugin
/// (SwiftUIMacros) ships with Xcode but not with the Command Line Tools, so a
/// CLT-only build fails to expand it: `$tab` vanishes and every assignment
/// reads as mutating the view (#1). `ObservableObject`/`@Published` are plain
/// property wrappers on every toolchain, so the state lives here instead.
/// Deliberately no `@State` anywhere in this app.
final class PopoverModel: ObservableObject {
    @Published var tab: PopoverView.Tab
    @Published var systemChargeStatus: String?

    init(tab: PopoverView.Tab = .light) {
        self.tab = tab
    }
}

struct PopoverView: View {
    /// PayPal donation link. The account (`DHQUELMQRQW46`) is Peter Levi's,
    /// the same one Variety collects donations through; only the item name
    /// differs, so a donation made here is recorded against MagHue.
    private static let donateURL = URL(string:
        "https://www.paypal.com/donate/?business=DHQUELMQRQW46&no_recurring=0"
        + "&item_name=MagHue&currency_code=EUR")!

    @ObservedObject var codexLight = CodexLight.shared
    @ObservedObject var strings = UIStrings.shared
    @ObservedObject var settings: Settings
    @ObservedObject var helper: HelperManager
    @ObservedObject var monitor: BatteryMonitor
    @ObservedObject var location: LocationProvider
    /// Class reference, so it survives the view struct being copied. Both
    /// construction sites use PopoverView as the root of a hosting
    /// controller, which keeps the struct — and this default instance —
    /// alive for the popover's lifetime.
    @ObservedObject var model: PopoverModel = PopoverModel()

    enum Tab: Hashable { case light, automation, codex, caps }

    // Spelled out rather than inferred from the binding: Swift 6.4 resolves
    // the picker's generic to `any Hashable` when these are written inline,
    // and then `.light` and `.automation` don't exist on it.
    private static var tabOptions: [SegmentOption<Tab>] { [
        SegmentOption(Tab.light, tr("Light", "灯光")),
        SegmentOption(Tab.automation, tr("Automation", "自动化")),
        SegmentOption(Tab.codex, "Codex"),
        SegmentOption(Tab.caps, "Caps Lock"),
    ] }

    private static var modeOptions: [SegmentOption<LEDMode>] { [
        SegmentOption(LEDMode.auto, tr("Custom", "自定义")),
        SegmentOption(LEDMode.off, tr("Off", "熄灭")),
        SegmentOption(LEDMode.system, tr("System", "跟随系统")),
    ] }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            header

            if helper.isInstalled {
                SegmentedPicker(selection: $model.tab, options: Self.tabOptions)

                switch model.tab {
                case .light:
                    controls
                    Divider()
                    options
                case .codex: CodexPanel()
                case .caps: CapsLockPanel()
                case .automation:
                    automation
                }

                if helper.needsUpdate && !ScreenshotMode.isActive {
                    updatePrompt
                }
            } else {
                installPrompt
            }

            if let error = helper.lastError {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            Divider()
            footer
        }
        .padding(12)
        .frame(width: 372)
        .environment(\.locale, Locale(identifier: strings.language.chineseUI ? "zh_CN" : "en_US"))
        .id(strings.language)
    }

    // MARK: - Sections

    private var header: some View {
        HStack(spacing: 8) {
            ledDot
            VStack(alignment: .leading, spacing: 1) {
                Text("MagHue").font(.headline)
                Text(batteryLine)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Menu {
                Picker("Language", selection: $strings.language) {
                    Text("简体中文").tag(Language.chinese)
                    Text("English").tag(Language.english)
                    Text(tr("Follow System", "跟随系统")).tag(Language.system)
                }.pickerStyle(.inline)
            } label: {
                Image(systemName:"globe").font(.system(size:15))
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("语言 / Language")
            .accessibilityLabel("语言 / Language")
            donateButton
        }
    }

    /// Sits across from the title: small enough to ignore, clear enough to
    /// find. Opens the PayPal page in the browser.
    private var donateButton: some View {
        Button {
            NSWorkspace.shared.open(Self.donateURL)
        } label: {
            HStack(spacing: 3) {
                Image(systemName: "heart.fill")
                    .font(.system(size: 9))
                    .foregroundStyle(.pink)
                Text(tr("Donate", "赞助"))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(Capsule().fill(Color.primary.opacity(0.12)))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help(tr("Support MagHue with a donation", "赞助 MagHue"))
    }

    private var installPrompt: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(tr("MagHue needs a small background helper to control the MagSafe LED. Installing it asks for your admin password once.", "MagHue 需要后台辅助服务来控制 MagSafe 指示灯。安装时需进行一次管理员授权。"))
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button(tr("Install Helper…", "安装辅助服务…")) {
                helper.install(initialConfig: settings.helperConfig)
            }
            .keyboardShortcut(.defaultAction)
        }
    }

    private var updatePrompt: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(tr("The background helper is older than the app.", "辅助服务版本较旧，请更新。"))
                .font(.caption)
                .foregroundStyle(.secondary)
            Button(tr("Update Helper…", "更新辅助服务…")) {
                helper.install(initialConfig: settings.helperConfig)
            }
        }
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 6) {
            SegmentedPicker(selection: $settings.mode, options: Self.modeOptions)

            Text(modeExplanation)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if settings.mode == .auto {
                VStack(alignment: .leading, spacing: 2) {
                    Text(tr("Turn green at \(settings.threshold)%", "电量达到 \(settings.threshold)% 时亮绿灯"))
                        .font(.callout)
                    Slider(
                        value: Binding(
                            get: { Double(settings.threshold) },
                            set: { settings.threshold = Int($0.rounded()) }
                        ),
                        in: 10...100,
                        step: 5
                    )
                }
                chargeToFullButton
            }
        }
    }

    /// Plain-language description of whichever LED mode is selected.
    private var modeExplanation: String {
        switch settings.mode {
        case .auto:
            return tr("Shows green once the battery reaches the level you set below, and amber while it's still lower.", "电量达到设定值时亮绿灯，低于设定值时亮橙灯。")
        case .off:
            return tr("Keeps the MagSafe light completely dark while the laptop is plugged in.", "接通电源时，MagSafe 指示灯保持熄灭。")
        case .system:
            return tr("Standard Mac behaviour — amber while charging, green only at a full 100%.", "由 macOS 控制指示灯。充电时亮橙灯，充满后亮绿灯。")
        }
    }

    @ViewBuilder
    private var chargeToFullButton: some View {
        if ChargeLimit.isSupported() {
            // Older firmware: MagHue lifts the limit itself via the helper.
            VStack(alignment: .leading, spacing: 3) {
                Button(settings.chargeToFull ? tr("Cancel Charge to Full", "取消本次充满") : tr("Charge to Full Once", "本次充至 100%")) {
                    settings.chargeToFull.toggle()
                }
                if settings.chargeToFull {
                    Text(tr("The macOS charge limit is lifted until the battery hits 100%, then it comes back on its own. The LED still turns green at \(settings.threshold)%.", "本次暂时解除充电上限，充满后自动恢复。电量达到 \(settings.threshold)% 时仍会亮绿灯。"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        } else if SystemChargeToFull.isAvailableOnThisOS {
            // macOS 26.4+: press Apple's own "Charge to Full Now" for the user.
            VStack(alignment: .leading, spacing: 3) {
                Button(tr("Charge to Full Now", "立即充满")) { triggerSystemChargeToFull() }
                Text(model.systemChargeStatus ?? tr("Fills to 100% this once, then your limit returns on its own.", "本次充至 100%，随后自动恢复充电上限。"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func triggerSystemChargeToFull() {
        model.systemChargeStatus = tr("Asking macOS…", "正在请求 macOS…")
        SystemChargeToFull.trigger { outcome in
            switch outcome {
            case .success:
                model.systemChargeStatus = tr("Told macOS to charge to 100%. It returns to your limit automatically.", "已请求 macOS 充至 100%，充满后自动恢复原上限。")
            case .needsAccessibilityPermission:
                model.systemChargeStatus = tr("Turn on MagHue in System Settings → Privacy & Security → Accessibility, then try again.", "请在“系统设置 → 隐私与安全性 → 辅助功能”中允许 MagHue，然后重试。")
            case .controlCenterUnavailable:
                model.systemChargeStatus = tr("Couldn't reach the system battery menu. Try again in a moment.", "暂时无法打开系统电池菜单，请稍后重试。")
            case .buttonNotFound:
                model.systemChargeStatus = tr("No “Charge to Full Now” right now — this appears only while your Mac is holding at a charge limit on power.", "仅当 Mac 接通电源且已达到充电上限时，才可选择“立即充满”。")
            }
        }
    }

    private var options: some View {
        VStack(alignment: .leading, spacing: 6) {
            Toggle(tr("Launch at login", "登录时启动"), isOn: $settings.launchAtLogin)
            Toggle(tr("Notify when threshold is reached", "达到设定电量时通知我"), isOn: $settings.notifyOnThreshold)
                .onChange(of: settings.notifyOnThreshold) { _, enabled in
                    if enabled { monitor.requestNotificationPermission() }
                }
            graceWindowPicker
            if let error = settings.launchAtLoginError {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
        .toggleStyle(.checkbox)
        .font(.callout)
    }

    /// Brief flash of the real charging colour on connect, so the light still
    /// confirms the magnet seated even when the mode (or a schedule) keeps it
    /// dark. Duration options are coarse on purpose; this is a glance, not a
    /// setting to tune.
    private var graceWindowPicker: some View {
        VStack(alignment: .leading, spacing: 2) {
            Picker(tr("Show charging colour on connect", "接电时显示充电灯色"), selection: $settings.graceSeconds) {
                Text(tr("Never", "不显示")).tag(0)
                Text(tr("5 seconds", "5 秒")).tag(5)
                Text(tr("15 seconds", "15 秒")).tag(15)
                Text(tr("30 seconds", "30 秒")).tag(30)
                Text(tr("1 minute", "1 分钟")).tag(60)
            }
            if settings.graceSeconds > 0 {
                Text(tr("Amber while charging or green when full for \(settings.graceSeconds) seconds after you plug in, then your chosen light takes over.", "接电后的前 \(settings.graceSeconds) 秒显示充电状态（充电橙灯，充满绿灯），随后恢复所选灯效。"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: - Automation

    private var automation: some View {
        VStack(alignment: .leading, spacing: 8) {
            if settings.schedules.isEmpty {
                Text(tr("Schedule the light to change at set times — for example, off from sunset to sunrise every day.", "按时间或电量自动切换灯光。例如，每天日落时熄灯，日出后恢复。"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ForEach($settings.schedules) { $schedule in
                    ScheduleEditor(schedule: $schedule) {
                        settings.deleteSchedule(id: schedule.id)
                    }
                }
            }

            Button {
                settings.addSchedule()
                ensureLocationIfNeeded()
            } label: {
                Label(settings.schedules.isEmpty ? tr("Add Your First Schedule", "添加第一条规则") : tr("Add Schedule", "添加规则"),
                      systemImage: "plus")
            }
            .buttonStyle(FilledButtonStyle())

            if settings.needsLocation {
                locationNote
            }
        }
        .onChange(of: settings.schedules) { _, _ in ensureLocationIfNeeded() }
    }

    @ViewBuilder
    private var locationNote: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(location.lastError ?? tr("Sunrise/sunset schedules need your location to know when the sun rises and sets.", "需要位置信息来计算当地的日出和日落时间。"))
                .font(.caption)
                .foregroundStyle(location.lastError == nil ? Color.secondary : Color.red)
                .fixedSize(horizontal: false, vertical: true)
            Button(tr("Use My Location", "使用我的位置")) { location.request() }
                .font(.caption)
        }
    }

    private func ensureLocationIfNeeded() {
        if settings.needsLocation,
           location.authorization == .authorized
            || location.authorization == .authorizedAlways {
            location.request()
        }
    }

    private var footer: some View {
        HStack(spacing: 8) {
            if helper.isInstalled {
                Button {
                    helper.uninstall()
                } label: {
                    Label(tr("Uninstall Helper", "卸载辅助服务"), systemImage: "trash")
                }
            }
            Spacer()
            Button {
                NSApp.terminate(nil)
            } label: {
                Label(tr("Quit MagHue", "退出 MagHue"), systemImage: "power")
            }
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
        .font(.caption)
    }

    // MARK: - Helpers

    /// A live preview of what the LED should look like right now.
    private var ledDot: some View {
        // The LED's "charging" color: amber, as Apple calls it.
        let ledAmber = Color(red: 1.0, green: 0.55, blue: 0.1)
        let color: Color
        switch codexLight.color ?? settings.helperConfig.resolvedColor(for: monitor.state) {
        case .green: color = .green
        case .amber: color = ledAmber
        case .off: color = Color(nsColor: .darkGray)
        case .system:
            color = (monitor.state?.isCharged ?? false) ? .green
                : (monitor.state?.onACPower ?? false) ? ledAmber
                : Color(nsColor: .darkGray)
        }
        return Circle()
            .fill(color)
            .frame(width: 14, height: 14)
            .shadow(color: color.opacity(0.6), radius: 3)
    }

    private var batteryLine: String {
        guard let state = monitor.state else { return tr("No battery information", "暂无电池信息") }
        var line = "\(state.percent)%"
        if state.isCharged {
            line += tr(" • charged", " · 已充满")
        } else if state.isCharging {
            line += tr(" • charging", " · 充电中")
        } else if state.onACPower {
            line += tr(" • on power", " · 已接电源")
        } else {
            line += tr(" • on battery", " · 使用电池")
        }
        if !helper.isInstalled {
            line += tr(" • helper not installed", " · 未安装辅助服务")
        }
        return line
    }
}
