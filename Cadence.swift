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
struct Editor: View {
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
                    } else {status = result}
                }
            } catch { DispatchQueue.main.async {busy = false; status = "无法启动加词工具。"} }
        }
    }
    var body: some View {
        VStack(alignment:.leading,spacing:16) {
            HStack(spacing:12) {
                Image(systemName:"waveform").font(.system(size:25,weight:.medium))
                    .foregroundStyle(.white).frame(width:46,height:46)
                    .background(.indigo.gradient,in:RoundedRectangle(cornerRadius:13))
                VStack(alignment:.leading) {
                    Text("Cadence").font(.system(size:25, weight:.semibold, design:.rounded))
                    Text("全拼 · 个人词库").foregroundStyle(.secondary)
                }
                Spacer()
                Button("键盘设置") {
                    NSWorkspace.shared.open(URL(string:"x-apple.systempreferences:com.apple.Keyboard-Settings.extension")!)
                }
            }
            Divider()
            TextField("全拼或简码，如 xiangliangshujuku",text:$code)
            TextField("词条，如 向量数据库",text:$term)
            HStack {
                Text(status).font(.callout).foregroundStyle(.secondary).lineLimit(3)
                Spacer()
                Button("保存到本机"){run(false)}.disabled(!valid || term.isEmpty)
                    .buttonStyle(.borderedProminent)
            }
            GroupBox {
                VStack(alignment:.leading,spacing:10) {
                    Label("DeepSeek Flash",systemImage:"cloud").font(.headline)
                    SecureField("DeepSeek API Key",text:$key)
                    HStack {
                        Button("存入钥匙串"){status = Vault.save(key) ? "密钥已保存" : "保存失败"}.disabled(key.isEmpty)
                        Button("忘记密钥"){
                            let rc = SecItemDelete(Vault.match as CFDictionary)
                            key = ""
                            status = (rc == errSecSuccess || rc == errSecItemNotFound) ? "已清除密钥" : "请检查钥匙串权限"
                        }
                        Spacer()
                        Button("发送拼音查询一次"){run(true)}.disabled(!valid || key.isEmpty)
                    }
                    Text("输入时按 ⌃J 预览，5 秒内按 ⌃K 发送拼音，稍后按 Tab 查看建议。按钮与快捷键共用每日 20 次限额，单次输出上限 48 tokens。")
                        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
                }.padding(10)
            }
        }.padding(24).frame(width:485).textFieldStyle(.roundedBorder).controlSize(.large)
            .disabled(busy).onAppear {key = Vault.read(); NSApp.activate(ignoringOtherApps:true)}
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
