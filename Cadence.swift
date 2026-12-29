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
}

private actor WordReader {
    private var snapshot: (bytes: Data, rows: [(String, String)])?

    func read(_ url: URL) async throws -> [(String, String)] {
        do {
            for attempt in 0...25 {
                try Task.checkCancellation()
                if let bytes = try Self.readUnlockedFile(url) {
                    if let snapshot, bytes == snapshot.bytes { return snapshot.rows }
                    snapshot = nil
                    guard let data = String(data: bytes, encoding: .utf8) else {
                        throw CocoaError(.fileReadCorruptFile)
                    }
                    let rows: [(String, String)] = data.split(whereSeparator: \.isNewline).reversed().compactMap { line in
                        let f = line.split(separator: "\t")
                        guard !line.hasPrefix("#"), f.count >= 2 else { return nil }
                        return (String(f[0]), String(f[1]))
                    }
                    if bytes.count <= 4 * 1024 * 1024 && rows.count <= 100_000 {
                        snapshot = (bytes, rows)
                    }
                    return rows
                }
                if attempt < 25 { try await Task.sleep(nanoseconds: 20_000_000) }
            }
            throw POSIXError(.EWOULDBLOCK)
        } catch {
            snapshot = nil
            throw error
        }
    }

    // Cooperate with assistant.py's exclusive lock without blocking the executor.
    private static func readUnlockedFile(_ url: URL) throws -> Data? {
        let file = try FileHandle(forReadingFrom: url)
        defer { try? file.close() }
        guard flock(file.fileDescriptor, LOCK_SH | LOCK_NB) == 0 else {
            if errno == EWOULDBLOCK { return nil }
            throw POSIXError(.EIO)
        }
        return try file.readToEnd() ?? Data()
    }
}

struct Editor: View {
    @State private var reader = WordReader()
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
    @State private var loadingWords = false
    @State private var wordReadFailed = false

    private func loadWords() {
        guard !loadingWords else { return }
        loadingWords = true
        let url = Appearance.directory.appendingPathComponent("custom_phrase.txt")
        Task { @MainActor in
            let result = try? await reader.read(url)
            words = result ?? []
            wordReadFailed = result == nil
            loadingWords = false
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
    var appearance: some View {
        VStack(spacing:12) {
            CandidatePreview(style:style).padding(.vertical,10)
            VStack(spacing:0) {
                row("配色") {
                    Picker("配色", selection:$style.hue) {
                        Text("macOS 拼音").tag(-1)
                        Divider()
                        ForEach(Appearance.names.indices,id:\.self) { i in
                            Text(Appearance.names[i]).tag(i)
                        }
                    }.labelsHidden().frame(width:150)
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
            }
        }
    }

    func row<Body:View>(_ label:String,@ViewBuilder control:()->Body) -> some View {
        HStack {Text(label); Spacer(); control()}.frame(minHeight:40)
    }

    var dictionary: some View {
        VStack(alignment:.leading,spacing:15) {
            VStack(spacing:0) {
                row("拼音") {
                    TextField("例如 shiguang",text:$code).textFieldStyle(.plain).multilineTextAlignment(.trailing)
                        .onChange(of:code) { _, value in if !value.isEmpty { status = "" } }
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
                    .disabled(!valid || term.isEmpty || busy || loadingWords || wordReadFailed)
            }
            if !status.isEmpty {Text(status).font(.callout).foregroundStyle(.secondary)}
            HStack {
                Text("已添加").font(.headline)
                Spacer()
                if !loadingWords && !wordReadFailed {
                    Text("\(words.count) 个词条").foregroundStyle(.secondary).font(.callout)
                }
            }.padding(.top,12)
            if loadingWords {
                ProgressView("正在读取词库…").frame(maxWidth:.infinity,maxHeight:.infinity)
            } else if wordReadFailed {
                VStack(spacing:10) {
                    Text("无法读取个人词库").font(.headline)
                    Text("请检查 ~/Library/Rime/custom_phrase.txt 的权限与 UTF-8 编码。")
                        .font(.callout).multilineTextAlignment(.center)
                    Text("如果文件不存在，请先恢复备份；确认无需旧词条时，可创建空文件后重新读取。")
                        .font(.callout).foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                    Button("重新读取"){loadWords()}
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
            } else if words.isEmpty {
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
        VStack(spacing:14) {
            Picker("设置", selection:$page) {
                ForEach(Page.allCases,id:\.self) { item in
                    Text(item.rawValue).tag(item)
                }
            }.pickerStyle(.segmented).labelsHidden().fixedSize()
                .disabled(busy)
                .onChange(of:page) { _, selected in
                    status = ""
                    message = ""
                    if selected == .words {loadWords()}
                    if selected == .cloud {loadKey()}
                }
            switch page {
            case .appearance: appearance
            case .words: dictionary.disabled(busy).frame(height:310)
            case .cloud: cloud
            }
            HStack {
                Button("系统键盘设置…") {
                    NSWorkspace.shared.open(URL(string:"x-apple.systempreferences:com.apple.Keyboard-Settings.extension")!)
                }.buttonStyle(.link).font(.callout)
                Spacer()
                if style != saved { Button("撤销更改"){style = saved} }
                else if !message.isEmpty {Text(message).foregroundStyle(.secondary).font(.callout)}
                if page != .words || style != saved {
                    Button("应用更改"){
                        do {
                            try style.apply(from: saved)
                            let updated = Appearance.current()
                            saved = updated
                            style = updated
                            message = "已请求重新部署"
                        }
                        catch {failure = true}
                    }.buttonStyle(.borderedProminent).disabled(style == saved || busy)
                }
            }
        }.padding(.horizontal,22).padding(.top,8).padding(.bottom,18).frame(width:472)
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
        Window("Cadence",id:"editor"){Editor()}.windowResizability(.contentSize)
    }
}
