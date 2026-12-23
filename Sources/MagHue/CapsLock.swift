import SwiftUI
import Combine

enum CapsState:String,CaseIterable {
    case working, attention, done, idle
    var title:String {
        switch self {
        case .working:return tr("Working","处理中")
        case .attention:return tr("Approval or error","待授权或出错")
        case .done:return tr("Completed","已完成")
        case .idle:return tr("Idle","空闲")
        }
    }
}
enum CapsEffect:String,Codable,CaseIterable {
    case on,blink,off,system
    var title:String {
        switch self {
        case .on:return tr("Steady","常亮")
        case .blink:return tr("Blink","闪烁")
        case .off:return tr("Off","熄灭")
        case .system:return tr("Follow Caps Lock","跟随大写锁定")
        }
    }
}
struct CapsRule:Codable {
    var effect:CapsEffect
    var hz:Double = 1
}
struct CapsConfig:Codable {
    var enabled=true
    var rules = ["working":CapsRule(effect:.on), "attention":CapsRule(effect:.blink,hz:2.5),
                 "done":CapsRule(effect:.off), "idle":CapsRule(effect:.off)]
    var testStart:Double?
    var testMode:String?
}
struct CapsOutput:Decodable,Equatable {
    let mode:String
    let command:String
    let simulated:Bool
    struct Backlight:Decodable,Equatable {let enabled:Bool}
    let backlight:Backlight?
}
final class CapsModel:ObservableObject {
    static let shared=CapsModel()
    let root=FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/MagHue/Beacon")
    var file:URL {root.appendingPathComponent("maghue-caps.json")}
    @Published var selected=CapsState.working
    @Published private(set) var config=CapsConfig()
    @Published var output:CapsOutput?
    @Published var connected=false
    @Published var testing=false
    @Published var error=false
    init(){
        if let data=try? Data(contentsOf:file),let stored=try? JSONDecoder().decode(CapsConfig.self,from:data) {
            config=stored
        }
        update()
    }
    var rule:CapsRule {
        get {config.rules[selected.rawValue] ?? CapsRule(effect:.off)}
        set {var c=config;c.rules[selected.rawValue]=newValue;save(c)}
    }
    var enabled:Bool {
        get {config.enabled}
        set {var c=config;c.enabled=newValue;c.testStart=nil;c.testMode=nil;save(c)}
    }
    func save(_ c:CapsConfig) {
        guard !ScreenshotMode.isActive else{return}
        do {
            try JSONEncoder().encode(c).write(to:file,options:.atomic)
            config=c;error=false;update()
        } catch {self.error=true}
    }
    func test(){
        var c=config
        c.testStart=testing ? nil:Date().timeIntervalSince1970
        c.testMode=testing ? nil:selected.rawValue
        save(c)
    }
    func update(){
        func pid(_ path:String)->Int32? {
            guard let s=try? String(contentsOf:root.appendingPathComponent(path),encoding:.utf8) else{return nil}
            return Int32(s.trimmingCharacters(in:.whitespacesAndNewlines))
        }
        let ready=pid("ready")
        let live=ready.map { $0>1 && kill($0,0)==0 } ?? false
        let online=live && ready==pid("maghue-controller.pid")
        if connected != online {connected=online}
        if let data=try? Data(contentsOf:root.appendingPathComponent("output.json")),
           let fresh=try? JSONDecoder().decode(CapsOutput.self,from:data),output != fresh {output=fresh}
        let active=Date().timeIntervalSince1970-(config.testStart ?? 0)<5
        if testing != active {testing=active}
    }
}
struct CapsLockPanel:View {
    @ObservedObject var caps=CapsModel.shared
    private let ticks=Timer.publish(every:0.1,on:.main,in:.common).autoconnect()
    var body:some View {
        VStack(alignment:.leading,spacing:11){
            HStack {
                Image(systemName:"capslock.fill").font(.title3)
                Text(tr("Caps Lock LED","Caps Lock 指示灯")).font(.headline)
                Spacer()
                Toggle("Caps Lock",isOn:$caps.enabled).labelsHidden().toggleStyle(.switch)
                    .disabled(!caps.connected)
            }
            if caps.connected,let out=caps.output {
                HStack {
                    Circle().fill(out.command=="1" ? Color.green:Color.secondary.opacity(0.35)).frame(width:10,height:10)
                    Text(caps.testing ? tr("Testing","试灯中") : (CapsState(rawValue:out.mode)?.title ?? out.mode))
                    Spacer()
                    Text(out.command=="r" ? tr("System","跟随系统") : out.command=="1" ? tr("On","亮") : tr("Off","灭"))
                }.font(.callout).foregroundStyle(.secondary)
            } else {
                Text(tr("MagHue integration is inactive. Check Agent Beacon.","未连接 MagHue 灯效服务，请检查 Agent Beacon。")).foregroundStyle(.secondary).font(.caption)
            }
            Divider()
            Group {
                Picker(tr("State","工作状态"),selection:$caps.selected) {
                    ForEach(CapsState.allCases,id:\.self){Text($0.title).tag($0)}
                }.disabled(caps.testing)
                Picker(tr("LED","灯效"),selection:$caps.rule.effect) {
                    ForEach(CapsEffect.allCases,id:\.self){Text($0.title).tag($0)}
                }
                if caps.rule.effect == .blink {
                    HStack {
                        Text(tr("Frequency","闪烁频率"))
                        Slider(value:$caps.rule.hz,in:0.5...2.5,step:0.5)
                        Text(String(format:"%.1f Hz",caps.rule.hz)).monospacedDigit()
                    }
                }
                HStack {
                    Button(caps.testing ? tr("Stop test","停止试灯"):tr("Test for 5 s","试灯 5 秒")){caps.test()}
                    Spacer()
                    Button(tr("Reset state","恢复此项默认值")){caps.rule=CapsConfig().rules[caps.selected.rawValue]!}
                }
            }.disabled(!caps.connected || !caps.enabled)
            if caps.error { Text(tr("Could not save settings.","无法保存设置。")).foregroundStyle(.red) }
            Text(tr("Only the LED changes. Turn this off to follow the Caps Lock key. Completed lasts 6 seconds.","仅控制指示灯，不改变大小写。关闭联动后跟随大写锁定键。完成状态持续 6 秒。"))
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
        }.padding(.vertical,4).onAppear{caps.update()}.onReceive(ticks){_ in caps.update()}
    }
}
