import Foundation
import Darwin

enum Worker {
    static func start() {
        let args = CommandLine.arguments
        if args.count == 2 && args[1] == "--store-key" {
            guard isatty(STDIN_FILENO) == 1,
                  let password = getpass("DeepSeek API Key: ") else {exit(1)}
            let key = String(cString:password)
            guard key.hasPrefix("sk-"), key.count > 12, Vault.save(key),
                  Vault.read() == key else {exit(1)}
            print("Keychain saved and verified")
            exit(0)
        }
        guard args.count == 3, args[1] == "--inline" else {return}
        guard args[2].range(of:"^[0-9a-f]{18}$",options:.regularExpression) != nil,
              let code = readLine(), code.range(of:"^[a-z]{2,64}$",options:.regularExpression) != nil else {exit(1)}
        let directory = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Rime")
        let path = directory.appendingPathComponent(".cadence-" + args[2])
        umask(0o077)
        let answer = query(code)
        do {
            try Data(answer.utf8).write(to:path,options:[.atomic])
            for _ in 0..<40 {
                if !FileManager.default.fileExists(atPath:path.path) {exit(0)}
                usleep(500000)
            }
            try? FileManager.default.removeItem(at:path)
        } catch {exit(1)}
        exit(0)
    }
    static func query(_ code:String) -> String {
        let token = Vault.read()
        if token.isEmpty {return "-先在 Cadence 保存密钥"}
        let task = Process(), input = Pipe(), output = Pipe()
        task.executableURL = URL(fileURLWithPath:"/usr/bin/python3")
        task.arguments = ["-I",Bundle.main.resourceURL!.appendingPathComponent("assistant.py").path,"--inline"]
        task.standardInput = input
        task.standardOutput = output
        do {
            let data = try JSONSerialization.data(withJSONObject:[code,NSNull(),token] as [Any])
            try task.run()
            try input.fileHandleForWriting.write(contentsOf:data)
            try input.fileHandleForWriting.close()
            let result = String(decoding:output.fileHandleForReading.readDataToEndOfFile(),as:UTF8.self)
                .trimmingCharacters(in:.whitespacesAndNewlines)
            task.waitUntilExit()
            if task.terminationStatus == 0 {return "+" + result}
            if result.contains("20 次") {return "-今日已达上限"}
            if result.contains("用量记录") {return "-用量记录异常 · 未发送请求"}
            if result.contains("401") {return "-请更换密钥"}
            if result.contains("402") {return "-余额不足"}
        } catch {}
        return "-查询失败 · 未重试"
    }
}
