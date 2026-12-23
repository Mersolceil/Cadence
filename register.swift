import Carbon
import Foundation
let app = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Input Methods/Squirrel.app")
let parent = "im.rime.inputmethod.Squirrel"
let hans = parent + ".Hans"
func find(_ id: String, _ all: Bool) -> TISInputSource? {
    guard let sources = TISCreateInputSourceList(nil, all) else { return nil }
    return (sources.takeRetainedValue() as! [TISInputSource]).first { source in
        guard let p = TISGetInputSourceProperty(source, kTISPropertyInputSourceID) else { return false }
        return Unmanaged<CFString>.fromOpaque(p).takeUnretainedValue() as String == id
    }
}
if CommandLine.arguments.contains("--check") {
    guard find(hans,false) != nil else {
        print("尚未启用，请在键盘设置中添加鼠须管")
        exit(1)
    }
    print("Enabled", hans)
    exit(0)
}
if find(parent,true) == nil {
    print("TISRegisterInputSource", TISRegisterInputSource(app as CFURL))
}
for id in [parent,hans] {
    if let source = find(id,true) {
        print("TISEnableInputSource",id,TISEnableInputSource(source))
    }
}
