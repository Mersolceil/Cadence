import AppKit

// Only observe this test window. No key monitoring or clipboard access.
let app = NSApplication.shared
app.setActivationPolicy(.regular)
let window = NSWindow(contentRect:NSRect(x:0,y:0,width:560,height:150),
                      styleMask:[.titled,.closable],backing:.buffered,defer:false)
window.center()
let text = NSTextView(frame:NSRect(x:18,y:10,width:520,height:64))
text.font = .systemFont(ofSize:22)
text.isAutomaticSpellingCorrectionEnabled = false
let hint = NSTextField(labelWithString:"每次短按 Caps Lock 后输入 nihao 加空格，重复 4 次。关闭窗口结束。")
hint.frame = NSRect(x:18,y:90,width:525,height:36)
window.contentView?.addSubview(hint)
window.contentView?.addSubview(text)
window.makeKeyAndOrderFront(nil)
window.makeFirstResponder(text)
app.activate(ignoringOtherApps:true)
var last = ""
let start = Date()
Timer.scheduledTimer(withTimeInterval:0.08,repeats:true) { _ in
    if !window.isVisible || Date().timeIntervalSince(start)>300 { exit(0) }
    guard window.isKeyWindow, let ctx = text.inputContext else {return}
    let id = ctx.selectedKeyboardInputSource ?? "?"
    let source = id.contains("Squirrel") ? "Cadence" : id.components(separatedBy:".").last!
    let lock = NSEvent.modifierFlags.contains(.capsLock) ? "大写开" : "大写关"
    let state = source + " · " + lock + (text.hasMarkedText() ? " · 正在组词" : "")
    if last != state {
        window.title = state
        print(state)
        fflush(stdout)
        last = state
    }
}
app.run()
