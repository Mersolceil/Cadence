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
    var hue = -1
    var size = 16
    var labels = true
    var inline = false
    var highlight: Int { hue < 0 ? 0x196BEB : Self.pigments[hue] }
    var color: Color { Color(rgb: highlight) }
    var bgr: String {
        let n = highlight
        return String(format: "0x%06X", (n & 255) << 16 | (n & 65280) | (n >> 16))
    }
    var changes: [String:[String:String]] {
        ["squirrel": [
            "  \"style/color_scheme\": ": "cadence_light",
            "  \"style/color_scheme_dark\": ": "cadence_dark",
            "    hilited_candidate_back_color: ":bgr, "  \"style/font_point\": ":String(size),
                     "  \"style/candidate_format\": ":labels ? "\"[label] [candidate][comment]\"" : "\"[candidate][comment]\""],
         "rime_ice":["  \"cadence/inline\": ":inline ? "true" : "false"]]
    }
    static func file(_ name: String) -> URL { directory.appendingPathComponent(name + ".custom.yaml") }
    // Match only the simple quoted or bare values in Cadence's own templates.
    private static func valueRange(_ line: String, after prefix: String) -> Range<String.Index>? {
        guard line.hasPrefix(prefix) else { return nil }
        return line.dropFirst(prefix.count).range(
            of: #"^(?:"[^"]*"|[^"\s#]+)(?=\s*(?:#|$))"#, options: .regularExpression)
    }
    static func current() -> Self {
        func lines(_ name: String) -> [String] {
            let text = (try? String(contentsOf: file(name), encoding: .utf8)) ?? ""
            return text.components(separatedBy: "\n")
        }
        func values(_ lines: [String], _ prefix: String) -> [String] {
            lines.compactMap { line in
                valueRange(line, after: prefix).map { String(line[$0]) }
            }
        }
        var a = Self()
        let style = lines("squirrel")
        let colors = values(style, "    hilited_candidate_back_color: ")
        for i in pigments.indices {
            var sample = Self()
            sample.hue = i
            if colors.contains(sample.bgr) { a.hue = i }
        }
        if values(style, "  \"style/color_scheme\": ") == ["native"] { a.hue = -1 }
        if let raw = values(style, "  \"style/font_point\": ").first,
           let size = Int(raw), [14, 16, 18].contains(size) { a.size = size }
        a.labels = values(style, "  \"style/candidate_format\": ") != ["\"[candidate][comment]\""]
        a.inline = values(lines("rime_ice"), "  \"cadence/inline\": ") == ["true"]
        return a
    }
    func apply(from saved: Self) throws {
        let previous = saved.changes
        var edits: [(URL,String,String)] = []
        for (name, pairs) in changes {
            let url = Self.file(name)
            let old = try String(contentsOf:url, encoding:.utf8)
            var lines = old.components(separatedBy:"\n")
            for (prefix, value) in pairs {
                let ids = lines.indices.filter { lines[$0].hasPrefix(prefix) }
                guard ids.count == (prefix.contains("back_color") ? 2 : 1) else {throw CocoaError(.fileReadCorruptFile)}
                for i in ids {
                    guard let range = Self.valueRange(lines[i], after: prefix) else {
                        throw CocoaError(.fileReadCorruptFile)
                    }
                    // Selecting a palette also activates the two Cadence schemes.
                    let activateTheme = hue != saved.hue && prefix.contains("style/color_scheme")
                    if activateTheme || previous[name]?[prefix] != value {
                        lines[i].replaceSubrange(range, with: value)
                    }
                }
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

struct CandidatePreview: View {
    var style: Appearance
    @Environment(\.colorScheme) private var mode
    private var dark: Bool { mode == .dark }
    @State private var selected = 0
    let options = ["时光","拾光","石光","时","是"]

    var body: some View {
        HStack(spacing:0) {
            ForEach(options.indices,id:\.self) { i in
                let white = i == selected
                Button {
                    selected = i
                } label: {
                    HStack(spacing:5) {
                        if style.labels {
                            Text("\(i+1)").font(.system(size:10))
                                .foregroundStyle(white ? Color.white : Color(rgb:dark ? 0xADADAD : 0x707070))
                        }
                        Text(options[i]).font(.system(size:CGFloat(style.size)))
                            .foregroundStyle(white ? Color.white : Color(rgb:dark ? 0xF5F5F5 : 0x262626))
                    }.padding(.horizontal,7).frame(height:CGFloat(style.size)+10)
                        .background(i == selected ? style.color : .clear, in:Capsule())
                        .contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityLabel("预览 " + options[i])
                    .accessibilityAddTraits(i == selected ? .isSelected : [])
            }
        }.padding(2.5)
            .background(Color(rgb:dark ? 0x303030 : 0xF9F9F9),in:Capsule())
            .overlay(Capsule().strokeBorder(.primary.opacity(0.18),lineWidth:0.75))
            .shadow(color:.black.opacity(0.18),radius:7,y:3)
    }
}
