import SwiftUI

extension Color {
    init(rgb value: Int) {
        self.init(.sRGB, red: Double(value >> 16 & 255)/255, green: Double(value >> 8 & 255)/255,
                  blue: Double(value & 255)/255, opacity: 1)
    }
}

struct Appearance: Equatable {
    static let directory = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Rime")
    static let pigments = [0x166FDD, 0x067E7A, 0x6D55C9, 0xBD416A, 0xB5571C, 0x525963]
    static let names = ["海蓝","松绿","鸢尾","莓红","琥珀","石墨"]
    var hue = 0
    var size = 16
    var labels = true
    var shift = true
    var inline = false
    var color: Color { Color(rgb: Self.pigments[hue]) }
    var bgr: String {
        let n = Self.pigments[hue]
        return String(format: "0x%06X", (n & 255) << 16 | (n & 65280) | (n >> 16))
    }
    var changes: [String:[String:String]] {
        ["squirrel": ["    hilited_candidate_back_color: ":bgr, "  \"style/font_point\": ":String(size),
                     "  \"style/candidate_format\": ":labels ? "\"[label]  [candidate][comment]\"" : "\"[candidate][comment]\""],
         "default":["  \"ascii_composer/switch_key/Shift_L\": ":shift ? "commit_code" : "noop"],
         "rime_ice":["  \"cadence/inline\": ":inline ? "true" : "false"]]
    }
    static func file(_ name: String) -> URL { directory.appendingPathComponent(name + ".custom.yaml") }
    static func current() -> Self {
        var a = Self()
        let style = (try? String(contentsOf: file("squirrel"), encoding:.utf8)) ?? ""
        for i in pigments.indices {
            var sample = Self()
            sample.hue = i
            if style.contains("hilited_candidate_back_color: " + sample.bgr) { a.hue = i }
        }
        for n in [14, 16, 18] where style.contains("\"style/font_point\": \(n)") { a.size = n }
        a.labels = !style.contains("\"style/candidate_format\": \"[candidate]")
        a.shift = (try? String(contentsOf:file("default"),encoding:.utf8))?.contains("Shift_L\": commit_code") == true
        a.inline = (try? String(contentsOf:file("rime_ice"),encoding:.utf8))?.contains("\"cadence/inline\": true") == true
        return a
    }
    func apply() throws {
        var edits: [(URL,String,String)] = []
        for (name, pairs) in changes {
            let url = Self.file(name)
            let old = try String(contentsOf:url, encoding:.utf8)
            var lines = old.components(separatedBy:"\n")
            for (prefix, value) in pairs {
                let ids = lines.indices.filter { lines[$0].hasPrefix(prefix) }
                guard ids.count == (prefix.contains("back_color") ? 2 : 1) else {throw CocoaError(.fileReadCorruptFile)}
                for i in ids { lines[i] = prefix + value }
            }
            let new = lines.joined(separator:"\n")
            if new != old { edits.append((url,old,new)) }
        }
        let task = Process()
        task.executableURL = Self.directory.deletingLastPathComponent().appendingPathComponent("Input Methods/Squirrel.app/Contents/MacOS/Squirrel")
        do {
            for (url,_,new) in edits {try new.write(to:url,atomically:true,encoding:.utf8)}
            task.arguments = ["--reload"]
            try task.run()
        } catch {
            for (url,old,_) in edits {try? old.write(to:url,atomically:true,encoding:.utf8)}
            throw error
        }
    }
}

// A layered landscape, drawn at the window's backing resolution.
struct Coast: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        Canvas { g, size in
            let w = size.width, h = size.height
            let night = scheme == .dark
            let sky = night ? [0x182552,0x66659A,0xD79492,0x755F8D] : [0x87B4EB,0xEACDDA,0xFFDCAF,0x91AFCB]
            let ridges = night ? [0x76648C,0x504976,0x34335B,0x1C264D,0x101C3B] : [0xC79DA9,0x988FB0,0x717DA1,0x485F89,0x293F64]
            let bounds = Path(CGRect(origin:.zero,size:size))
            g.fill(bounds,with:.linearGradient(Gradient(colors:sky.map(Color.init(rgb:))),startPoint:.zero,endPoint:CGPoint(x:0,y:h)))
            let sun = CGPoint(x:w*0.76,y:h*0.246)
            g.fill(bounds,with:.radialGradient(Gradient(colors:[Color(rgb:0xffe6ce).opacity(0.65),.clear]),center:sun,startRadius:1,endRadius:h*0.63))
            g.fill(Path(ellipseIn:CGRect(x:sun.x-13,y:sun.y-13,width:26,height:26)),with:.color(Color(rgb:0xfff4db)))
            for layer in ridges.indices {
                let i = Double(layer)
                var path = Path()
                path.move(to:CGPoint(x:0,y:h))
                for x in 0...Int(w) {
                    let u = Double(x)/w
                    let a = 0.17 * sin(4.6*u + 1.2*i - 0.7) + 0.052*cos(11*u + 2.8*i)
                    let b = 0.019*sin(u*31+i*2) + 0.009*cos(u*53+i) + 0.003*sin(u*153)
                    let y = (0.47 + 0.102*i + a + b)*h
                    path.addLine(to:CGPoint(x:Double(x),y:y))
                }
                path.addLine(to:CGPoint(x:w,y:h))
                path.closeSubpath()
                g.fill(path,with:.linearGradient(Gradient(colors:[Color(rgb:ridges[layer]),Color(rgb:ridges[layer]).opacity(0.79)]), startPoint:CGPoint(x:0,y:h*0.45),endPoint:CGPoint(x:0,y:h)))
            }
        }.accessibilityHidden(true)
    }
}

struct CandidatePreview: View {
    var style: Appearance
    @State private var selected = 0
    let options = ["时光","拾光","石光","时","是"]
    var body: some View {
        ZStack {
            Coast()
            HStack(spacing:1) {
                ForEach(options.indices,id:\.self) { i in
                    Button {
                        selected = i
                    } label: {
                        HStack(alignment:.firstTextBaseline, spacing:5) {
                            if style.labels {
                                Text("\(i+1)").font(.system(size:11)).foregroundStyle(i == selected ? .white : Color.secondary)
                            }
                            Text(options[i]).font(.system(size:CGFloat(style.size))).foregroundStyle(i == selected ? .white : Color.primary)
                        }.padding(.horizontal,9).frame(height:CGFloat(style.size)+15)
                            .background(i == selected ? style.color : .clear,in:.rect(cornerRadius:7))
                            .contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityLabel("预览 " + options[i])
                }
            }.padding(5).background(.thickMaterial,in:.rect(cornerRadius:12))
                .overlay(RoundedRectangle(cornerRadius:12).strokeBorder(.white.opacity(0.18)))
                .shadow(color:.black.opacity(0.19),radius:14,y:7)
        }.frame(height:172).clipShape(.rect(cornerRadius:15))
    }
}
