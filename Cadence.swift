import SwiftUI
import Security

enum Vault {
    static let match: [String:Any] = [
        kSecClass as String:kSecClassGenericPassword,
        kSecAttrService as String:"app.cadence.pinyin.deepseek",
        kSecAttrAccount as String:"deepseek-flash"]
    static func read() -> String {
        var result: CFTypeRef?
        var query = match
        query[kSecReturnData as String] = true
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else {return ""}
        return String(decoding:data,as:UTF8.self)
    }
    static func save(_ key:String) -> Bool {
        let fields = [kSecValueData as String:Data(key.utf8)]
        let status = SecItemUpdate(match as CFDictionary,fields as CFDictionary)
        if status == errSecItemNotFound {
            return SecItemAdd(match.merging(fields){_,b in b} as CFDictionary,nil) == errSecSuccess
        }
        return status == errSecSuccess
    }
}
@main enum Entry { static func main() { Worker.start(); Cadence.main() } }
enum Page: String, CaseIterable {
    case appearance = "输入与外观", words = "个人词库", cloud = "DeepSeek"
    var icon: String {
        switch self {
        case .appearance: return "textformat.size"
        case .words: return "character.book.closed"
        case .cloud: return "sparkles"
        }
    }
}

struct Editor: View {
    @State private var page: Page = .appearance
    @State private var saved = Appearance.current()
    @State private var style = Appearance.current()
    @State private var forget = false
    @State private var failure = false
    @State private var keyLoaded = false
    @State private var showingSecret = false
    @State private var words: [(String,String)] = []
    @State private var savedKey = false
    @State private var message = ""
    private func loadWords() {
        guard let data = try? String(contentsOf:Appearance.directory.appendingPathComponent("custom_phrase.txt"),encoding:.utf8) else {return}
        words = data.split(separator:"\n").reversed().compactMap { line in
            let f = line.split(separator:"\t")
            guard !line.hasPrefix("#"), f.count >= 2 else {return nil}
            return (String(f[0]),String(f[1]))
        }
    }
    private func loadKey() {
        if !keyLoaded {
            key = Vault.read()
            savedKey = !key.isEmpty
            keyLoaded = true
        }
    }

    @State private var code = ""
    @State private var term = ""
    @State private var key = ""
    @State private var status = ""
    @State private var busy = false
    var valid: Bool { code.range(of:"^[a-z]{2,64}$",options:.regularExpression) != nil }
    func run(_ lookup:Bool) {
        let request: [Any] = [code, lookup ? NSNull() as Any : term as Any,lookup ? key : ""]
        guard let data = try? JSONSerialization.data(withJSONObject:request) else {return}
        busy = true
        status = lookup ? "正在查询 DeepSeek…" : "正在保存…"
        DispatchQueue.global().async {
            let proc = Process(), input = Pipe(), output = Pipe()
            proc.executableURL = URL(fileURLWithPath:"/usr/bin/python3")
            proc.arguments = ["-I",Bundle.main.resourceURL!.appendingPathComponent("assistant.py").path,"--app"]
            proc.standardInput = input
            proc.standardOutput = output
            do {
                try proc.run()
                try input.fileHandleForWriting.write(contentsOf:data)
                try input.fileHandleForWriting.close()
                let result = String(decoding:output.fileHandleForReading.readDataToEndOfFile(),as:UTF8.self)
                    .trimmingCharacters(in:.whitespacesAndNewlines)
                proc.waitUntilExit()
                DispatchQueue.main.async {
                    busy = false
                    if proc.terminationStatus != 0 {
                        status = result.isEmpty ? "操作失败，请检查本地环境。" : result
                    } else if lookup {
                        term = result
                        status = "建议已填入，确认后再保存。"
                    } else {status = result; loadWords(); code = ""; term = ""}
                }
            } catch { DispatchQueue.main.async {busy = false; status = "无法启动加词工具。"} }
        }
    }
    var sidebar: some View {
        VStack(alignment:.leading,spacing:4) {
            HStack(spacing:10) {
                Image(nsImage:NSApp.applicationIconImage).resizable().frame(width:39,height:39)
                Text("Cadence").font(.system(size:17,weight:.semibold))
            }.padding(.leading,4).padding(.bottom,20)
            ForEach(Page.allCases,id:\.self) { item in
                Button {
                    page = item
                    status = ""
                    message = ""
                    if page == .words {loadWords()}
                    if page == .cloud {loadKey()}
                } label: {
                    HStack(spacing:9) {
                        Image(systemName:item.icon).font(.system(size:15,weight:.medium))
                            .foregroundStyle(page == item ? Color.primary : Color.accentColor)
                            .frame(width:22)
                        Text(item.rawValue).font(.system(size:14,weight:page == item ? .medium : .regular))
                    }.padding(.horizontal,10).frame(maxWidth:.infinity,minHeight:36,alignment:.leading)
                        .background(page == item ? Color.primary.opacity(0.09) : .clear,in:.rect(cornerRadius:10))
                        .contentShape(Rectangle())
                }.buttonStyle(.plain)
            }
            Spacer()
            Button {
                NSWorkspace.shared.open(URL(string:"x-apple.systempreferences:com.apple.Keyboard-Settings.extension")!)
            } label: {
                Label("系统键盘设置",systemImage:"keyboard").font(.callout)
            }.buttonStyle(.plain).foregroundStyle(.secondary).padding(10)
        }.padding(.horizontal,12).padding(.top,42).padding(.bottom,13).frame(width:184)
            .background(.regularMaterial)
    }

    var appearance: some View {
        VStack(alignment:.leading,spacing:18) {
            CandidatePreview(style:style)
            VStack(spacing:0) {
                row("强调色") {
                    HStack(spacing:11) {
                        ForEach(Appearance.pigments.indices,id:\.self) { i in
                            Button {
                                style.hue = i
                            } label: {
                                Circle().fill(Color(rgb:Appearance.pigments[i])).frame(width:21,height:21)
                                    .overlay {
                                        if i == style.hue {
                                            Image(systemName:"checkmark").font(.system(size:10,weight:.bold)).foregroundStyle(.white)
                                        }
                                    }
                            }.buttonStyle(.plain).help(Appearance.names[i]).accessibilityLabel(Appearance.names[i])
                        }
                    }
                }
                Divider()
                row("候选字大小") {
                    Picker("候选字大小",selection:$style.size) {
                        Text("小").tag(14)
                        Text("标准").tag(16)
                        Text("大").tag(18)
                    }.labelsHidden().pickerStyle(.segmented).frame(width:182)
                }
                Divider()
                row("显示候选序号") {Toggle("显示候选序号",isOn:$style.labels).labelsHidden()}
                Divider()
                row("左 Shift 切换中英文") {Toggle("左 Shift 切换中英文",isOn:$style.shift).labelsHidden()}
            }.surface()
        }
    }

    func row<Body:View>(_ label:String,@ViewBuilder control:()->Body) -> some View {
        HStack {Text(label); Spacer(); control()}.frame(minHeight:47)
    }

    var dictionary: some View {
        VStack(alignment:.leading,spacing:15) {
            VStack(spacing:0) {
                row("拼音") {
                    TextField("例如 shiguang",text:$code).textFieldStyle(.plain).multilineTextAlignment(.trailing)
                        .onChange(of:code) {_,_ in status = ""}
                }
                Divider()
                row("词条") {
                    TextField("例如 拾光",text:$term).textFieldStyle(.plain).multilineTextAlignment(.trailing)
                }
            }.surface()
            HStack {
                Button {
                    loadKey()
                    if key.isEmpty {page = .cloud; showingSecret = true; return}
                    run(true)
                } label: {Label("查询一次",systemImage:"sparkles")}
                    .disabled(!valid || busy).help("仅发送上方拼音至 DeepSeek，按次计费")
                Text("使用 DeepSeek，按次计费").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("添加词条"){run(false)}.buttonStyle(.borderedProminent)
                    .disabled(!valid || term.isEmpty || busy)
            }
            if !status.isEmpty {Text(status).font(.callout).foregroundStyle(.secondary)}
            HStack {
                Text("已添加").font(.headline)
                Spacer()
                Text("\(words.count) 个词条").foregroundStyle(.secondary).font(.callout)
            }.padding(.top,12)
            if words.isEmpty {
                VStack(spacing:10) {
                    Image(systemName:"text.book.closed").font(.system(size:26,weight:.light))
                    Text("还没有自定义词条").font(.callout)
                }.foregroundStyle(.secondary).frame(maxWidth:.infinity,maxHeight:.infinity)
                    .background(.quaternary.opacity(0.45),in:.rect(cornerRadius:12))
            } else {
                ScrollView {
                    LazyVStack(spacing:0) {
                        ForEach(words.indices,id:\.self) { i in
                            row(words[i].0) {Text(words[i].1).foregroundStyle(.secondary)}
                            if i+1 < words.count {Divider()}
                        }
                    }.padding(.horizontal,14)
                }.background(.quaternary.opacity(0.45),in:.rect(cornerRadius:12))
            }
        }
    }

    var cloud: some View {
        VStack(alignment:.leading,spacing:14) {
            VStack(spacing:0) {
                row("DeepSeek Flash") {
                    Label(savedKey ? "已存入钥匙串" : "未保存密钥",systemImage:savedKey ? "lock.fill" : "lock.open")
                        .font(.callout).foregroundStyle(.secondary)
                }
                Divider()
                if !savedKey || showingSecret {
                    SecureField("API Key",text:$key).textFieldStyle(.roundedBorder).padding(.top,14)
                    HStack {
                        if savedKey {Button("取消"){key = Vault.read(); showingSecret = false}}
                        Spacer()
                        Button("存入钥匙串"){
                            if Vault.save(key) {savedKey = true; showingSecret = false; status = ""}
                            else {status = "无法保存，请检查钥匙串权限。"}
                        }.disabled(key.isEmpty)
                    }.padding(.vertical,12)
                } else {
                    HStack {
                        Button("更换密钥"){key = ""; showingSecret = true}
                        Spacer()
                        Button("移除密钥",role:.destructive){forget = true}
                    }.frame(height:48)
                }
            }.surface()
            if !status.isEmpty {Text(status).font(.callout).foregroundStyle(.secondary)}
            Text("候选栏查询").font(.headline).padding(.top,9)
            row("启用 ⌃ ;") { Toggle("启用候选栏查询",isOn:$style.inline).labelsHidden() }.surface()
            Text("开启后，输入拼音时按 Control + 分号发送一次付费请求，再按同一组合查看结果。关闭时仍可在个人词库中手动查询。")
                .fixedSize(horizontal:false,vertical:true).foregroundStyle(.secondary).font(.callout).lineSpacing(3)
            Divider().padding(.vertical,3)
            Label("只发送当前拼音，不读取文稿或剪贴板。",systemImage:"hand.raised")
            Label("每天最多 20 次，单次输出上限 48 tokens。",systemImage:"gauge.with.dots.needle.50percent")
        }.confirmationDialog("从钥匙串中移除 DeepSeek 密钥？",isPresented:$forget,titleVisibility:.visible) {
            Button("移除",role:.destructive) {
                let rc = SecItemDelete(Vault.match as CFDictionary)
                if rc == errSecSuccess || rc == errSecItemNotFound {key = ""; savedKey = false}
                else {status = "请检查钥匙串权限。"}
            }
            Button("取消",role:.cancel){}
        }
    }

    var body: some View {
        HStack(spacing:0) {
            sidebar.disabled(busy)
            Divider()
            VStack(alignment:.leading,spacing:19) {
                Text(page.rawValue).font(.system(size:22,weight:.semibold))
                switch page {
                case .appearance: appearance
                case .words: dictionary.disabled(busy)
                case .cloud: cloud
                }
                Spacer(minLength:0)
                if page != .words || style != saved {
                    HStack {
                        if style != saved {Button("撤销更改"){style = saved}}
                        else if !message.isEmpty {Text(message).foregroundStyle(.secondary).font(.callout)}
                        Spacer()
                        Button("应用更改"){
                            do {try style.apply(); saved = style; message = "已请求重新部署"}
                            catch {failure = true}
                        }.buttonStyle(.borderedProminent).disabled(style == saved || busy)
                    }
                }
            }.padding(.horizontal,28).padding(.top,38).padding(.bottom,23)
                .frame(width:508).background(Color(nsColor:.windowBackgroundColor))
        }.frame(width:693,height:560).ignoresSafeArea()
            .toggleStyle(.switch)
            .onAppear {NSApp.activate(ignoringOtherApps:true)}
            .alert("无法应用设置",isPresented:$failure) {Button("好"){}}
                message:{Text("请检查 Cadence 方案和鼠须管是否已安装。已保留原来的设置。")}
    }
}
extension View {
    func surface() -> some View {
        padding(.horizontal,15).background(.quaternary.opacity(0.46),in:.rect(cornerRadius:13))
            .overlay(RoundedRectangle(cornerRadius:13).strokeBorder(.primary.opacity(0.08)))
    }
}
class Delegate:NSObject,NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication)->Bool {true}
}
struct Cadence:App {
    @NSApplicationDelegateAdaptor(Delegate.self) var delegate
    var body:some Scene {
        Window("Cadence",id:"editor"){Editor()}.windowStyle(.hiddenTitleBar).windowResizability(.contentSize)
    }
}
