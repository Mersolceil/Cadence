import AppKit

// Exercise this window's input context. No global event posting or clipboard use.
let app = NSApplication.shared
app.setActivationPolicy(.regular)
DispatchQueue.main.async {
    let window = NSWindow(contentRect: NSRect(x: 160, y: 180, width: 560, height: 130),
                          styleMask: [.titled, .closable], backing: .buffered, defer: false)
    window.title = "Cadence · Input Method Kit"
    let view = NSTextView(frame: window.contentView!.bounds)
    view.isAutomaticSpellingCorrectionEnabled = false
    view.font = .systemFont(ofSize: 22)
    window.contentView = view
    window.makeKeyAndOrderFront(nil)
    window.makeFirstResponder(view)
    app.activate(ignoringOtherApps: true)
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
        guard let ctx = view.inputContext else { exit(2) }
        ctx.activate()
        guard ctx.selectedKeyboardInputSource == "im.rime.inputmethod.Squirrel.Hans",
              app.isActive, window.isKeyWindow else {
            print("请先选择鼠须管简体并保持测试窗口在前台")
            exit(2)
        }
        let codes: [Character: UInt16] = ["g":5,"i":34,"t":17,"h":4,"u":32,"b":11,
            "c":8,"a":0,"n":45,"k":40," ":49,"j":38,"e":14,"z":6]
        for (idx, c) in "githubcangku hzijie ".enumerated() {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(idx) * 0.07) {
                guard let raw = CGEvent(keyboardEventSource: nil, virtualKey: codes[c]!, keyDown: true)
                    else { exit(2) }
                raw.flags = []
                guard let event = NSEvent(cgEvent: raw), ctx.handleEvent(event) else { exit(1) }
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            let ok = view.string == "GitHub仓库直接" && !view.hasMarkedText()
            print(ok ? "PASS · GitHub仓库直接" : "FAIL · 检查输入源及中英文状态")
            exit(ok ? 0 : 1)
        }
    }
}
app.run()
