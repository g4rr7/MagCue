import SwiftUI
import MagHueCore

enum Stage: String, Codable, CaseIterable {
    case working = "工作中", attention = "等待授权", done = "已完成", error = "出错", idle = "空闲"
    var initial: Pattern {
        switch self {
        case .working: return Pattern(light: .orange)
        case .attention: return Pattern(light: .orange, hz: 1)
        case .done: return Pattern(light: .green, seconds: 30)
        case .error: return Pattern(light: .both, hz: 1, seconds: 15)
        case .idle: return Pattern(light: .base)
        }
    }
}
enum Light: String, Codable, CaseIterable {
    case base = "跟随 MagHue", dark = "熄灭", orange = "橙色", green = "绿色", both = "橙绿交替"
}
struct Pattern: Codable {
    var light: Light
    var hz = 0.0
    var seconds = 0
    func action(_ elapsed: Double) -> ScheduleAction? {
        if seconds > 0 && elapsed >= Double(seconds) { return nil }
        let rate = min(2, max(light == .both ? 0.1 : 0, hz))
        let second = (elapsed * rate).truncatingRemainder(dividingBy: 1) >= 0.5
        switch light {
        case .base: return nil
        case .dark: return .off
        case .both: return second ? .green : .amber
        case .green: return second ? .off : .green
        case .orange: return second ? .off : .amber
        }
    }
}
struct BeaconRecord: Decodable {
    let agent, status: String
    let at: Double
    let turn: String?
}
final class CodexLight: ObservableObject {
    static let shared = CodexLight()
    static let marker = UUID(uuidString: "13DE82D2-2F31-41F2-9D24-AB09BFFBA209")!
    @Published var enabled = UserDefaults.standard.object(forKey: "codex.enabled") as? Bool ?? true {
        didSet { UserDefaults.standard.set(enabled, forKey: "codex.enabled"); preview = nil; tick() }
    }
    @Published var patterns = (try? JSONDecoder().decode([Stage:Pattern].self, from: UserDefaults.standard.data(forKey: "codex.patterns") ?? Data())) ?? [:] {
        didSet { UserDefaults.standard.set(try? JSONEncoder().encode(patterns), forKey: "codex.patterns"); tick() }
    }
    @Published var selected = Stage.working
    @Published var stage = Stage.idle
    @Published var preview: Date?
    @Published var warning = ""
    private var started = Date()
    private var turn = ""
    private var lastScan = Date.distantPast
    @Published private(set) var applied: ScheduleAction?
    var color: MagSafeLED.Color? {
        switch applied {
        case .green: return .green
        case .amber: return .amber
        case .off: return .off
        default: return nil
        }
    }
    private var renewal = Date.distantPast
    private let folder = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/MagHue/Beacon")
    var pattern: Pattern {
        get { patterns[selected] ?? selected.initial }
        set {
            var value = newValue
            value.seconds = min(86400, max(0, value.seconds))
            if value.light == .both { value.hz = max(0.1, value.hz) }
            patterns[selected] = value
        }
    }
    func start() {
        tick()
        let timer = Timer(timeInterval: 0.125, repeats: true) { _ in self.tick() }
        RunLoop.main.add(timer, forMode: .common)
    }
    func scan(_ now: Date) {
        let stamp = now.timeIntervalSince1970
        do {
            let data = try Data(contentsOf: folder.appendingPathComponent("state.json"))
            let records = try JSONDecoder().decode([String:BeaconRecord].self, from: data)
            let errorDuration = (patterns[.error] ?? Stage.error.initial).seconds
            let valid = records.values.filter { record in
                let lifetime = record.status == "error" && errorDuration > 0 ? Double(errorDuration) : 43200
                return record.agent == "codex" && record.at <= stamp + 2 && stamp - record.at < lifetime
            }
            var next = Stage.idle
            var key = ""
            for (name, value) in [("attention",Stage.attention),("error",.error),("working",.working),("done",.done)] {
                if let r = valid.filter({ $0.status == name }).max(by: { $0.at < $1.at }) {
                    next = value
                    key = r.turn ?? ""
                    break
                }
            }
            if next == .working || next == .attention || next == .error {
                let attrs = try FileManager.default.attributesOfItem(atPath: folder.appendingPathComponent("output.json").path)
                if now.timeIntervalSince(attrs[.modificationDate] as? Date ?? .distantPast) > 20 { next = .idle }
            }
            if warning != "" { warning = "" }
            if next == .idle && stage == .done {
                let duration = (patterns[.done] ?? Stage.done.initial).seconds
                if duration > 0 && now.timeIntervalSince(started) < Double(duration) { return }
            }
            if next != stage || (key != turn && (next == .done || next == .error)) {
                stage = next
                turn = key
                started = now
            }
        } catch {
            if warning.isEmpty { warning = tr("Cannot read Agent Beacon. Using MagHue settings.", "无法读取 Agent Beacon，已恢复原规则") }
        }
    }
    var onLampTick: (() -> Void)?
    func tick() {
        let now = Date()
        if let preview, now.timeIntervalSince(preview) >= 5 { self.preview = nil }
        if enabled && now.timeIntervalSince(lastScan) >= 0.5 {
            lastScan = now
            scan(now)
        }
        let current = patterns[stage] ?? stage.initial
        let action = preview.map { pattern.action(now.timeIntervalSince($0)) }
            ?? (enabled && warning.isEmpty ? current.action(now.timeIntervalSince(started)) : nil)
        apply(action)
        onLampTick?()
    }
    func apply(_ action: ScheduleAction?) {
        guard action != applied || (action != nil && Date() >= renewal) else { return }
        do {
            var config = try JSONDecoder().decode(HelperConfig.self, from: Data(contentsOf: URL(fileURLWithPath: MagHue.configPath)))
            config.schedules.removeAll { $0.id == Self.marker }
            if let action {
                let calendar = Calendar.current
                let now = Date()
                func clock(_ date: Date) -> TimeAnchor {
                    TimeAnchor(hour: calendar.component(.hour, from: date), minute: calendar.component(.minute, from: date))
                }
                config.schedules.insert(Schedule(id: Self.marker, days: [calendar.component(.weekday, from: now)], start: clock(now), end: clock(now.addingTimeInterval(120)), action: action), at: 0)
            }
            try config.save()
            applied = action
            renewal = Date().addingTimeInterval(45)
        } catch {
            if warning.isEmpty { warning = tr("Could not update MagHue settings.", "无法更新 MagHue 配置") }
        }
    }
    func invalidated() { applied = nil; tick() }
}
struct CodexPanel: View {
    @ObservedObject var light = CodexLight.shared
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle(tr("Codex integration", "Codex 联动"), isOn: $light.enabled).toggleStyle(.switch)
            if light.enabled {
                Text(light.warning.isEmpty ? tr("Current state · ", "当前状态 · ") + light.stage.title : light.warning).foregroundStyle(.secondary)
            }
            Divider()
            Picker(tr("State", "设置状态"), selection: $light.selected) {
                ForEach(Stage.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            Picker(tr("Light", "灯光"), selection: $light.pattern.light) {
                ForEach(Light.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            if light.pattern.light != .base {
                HStack {
                    Text(tr("Duration (seconds)", "持续秒数"))
                    Spacer()
                    TextField(tr("sec", "秒"), value: $light.pattern.seconds, format: .number.grouping(.never)).frame(width: 72)
                    Stepper("", value: $light.pattern.seconds, in: 0...86400).labelsHidden()
                }
                Text(tr("0 lasts until the state changes. When time runs out, MagHue resumes.", "0 表示持续到状态改变，超时恢复原规则。")).font(.caption).foregroundStyle(.secondary)
                if light.pattern.light != .dark {
                    HStack {
                        Text(tr("Frequency", "频率"))
                        Slider(value: $light.pattern.hz, in: 0...2, step: 0.1)
                        Text(light.pattern.hz == 0 && light.pattern.light != .both ? tr("Steady", "常亮") : String(format: "%.1f Hz", max(0.1, light.pattern.hz))).monospacedDigit().frame(width: 60)
                    }
                }
            }
            HStack {
                Button(light.preview == nil ? tr("Test for 5 s", "试灯 5 秒") : tr("Stop test", "停止试灯")) {
                    light.preview = light.preview == nil ? Date() : nil
                    light.tick()
                }
                Spacer()
                Button(tr("Reset state", "恢复此项默认值")) { light.pattern = light.selected.initial }
            }
        }.padding(.vertical, 4)
    }
}
