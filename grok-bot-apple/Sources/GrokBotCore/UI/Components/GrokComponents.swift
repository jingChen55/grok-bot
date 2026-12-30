import SwiftUI

public final class LocalValue<T>: ObservableObject {
    @Published public var value: T
    public init(_ value: T) { self.value = value }
}

public struct ObsidianCard<Content: View>: View {
    @Environment(\.grokPalette) private var p
    let cornerRadius: CGFloat
    let borderColor: Color?
    let backgroundColor: Color?
    @ViewBuilder let content: () -> Content

    public init(
        cornerRadius: CGFloat = 18,
        borderColor: Color? = nil,
        backgroundColor: Color? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.cornerRadius = cornerRadius
        self.borderColor = borderColor
        self.backgroundColor = backgroundColor
        self.content = content
    }

    public var body: some View {
        content()
            .grokPanel(cornerRadius: cornerRadius, fill: backgroundColor, border: borderColor)
    }
}

public struct AgentKindBadge: View {
    @Environment(\.grokPalette) private var p
    let kind: PcAgentKind
    let label: String?

    public init(kind: PcAgentKind, label: String? = nil) {
        self.kind = kind
        self.label = label
    }

    public var body: some View {
        let accent = p.agentAccent(for: kind)
        HStack(spacing: 5) {
            Circle()
                .fill(accent)
                .frame(width: 6, height: 6)
                .shadow(color: accent.opacity(0.65), radius: 3)
            Text(label ?? kind.shortTag)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(accent)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3.5)
        .background(Capsule().fill(accent.opacity(p.isDark ? 0.16 : 0.10)))
        .overlay(Capsule().strokeBorder(accent.opacity(0.24), lineWidth: 0.75))
    }
}

public struct ThinkingAccordionView: View {
    @Environment(\.grokPalette) private var p
    let steps: [String]
    let durationSec: Double
    let isStreaming: Bool
    @StateObject private var expanded: LocalValue<Bool>

    public init(steps: [String], durationSec: Double, isStreaming: Bool) {
        self.steps = steps
        self.durationSec = durationSec
        self.isStreaming = isStreaming
        self._expanded = StateObject(wrappedValue: LocalValue(isStreaming))
    }

    public var body: some View {
        if !steps.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Button {
                    withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                        expanded.value.toggle()
                    }
                } label: {
                    HStack(spacing: 7) {
                        Image(systemName: isStreaming ? "sparkles" : "brain.head.profile")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(p.violet)
                        Text(isStreaming ? "思考中..." : String(format: "已思考 %.1fs · %d 步", durationSec, steps.count))
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(p.ink2)
                        Image(systemName: expanded.value ? "chevron.up" : "chevron.down")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundColor(p.ink3)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(p.surface2.opacity(p.isDark ? 0.68 : 0.82)))
                    .overlay(Capsule().strokeBorder(p.hairline, lineWidth: 0.75))
                }
                .buttonStyle(GrokPressStyle(scale: 0.96))

                if expanded.value {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(Array(steps.enumerated()), id: \.offset) { idx, step in
                            HStack(alignment: .top, spacing: 8) {
                                Text(String(format: "%02d", idx + 1))
                                    .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                    .foregroundColor(p.violet)
                                    .frame(width: 24, height: 20)
                                    .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(p.violet.opacity(0.14)))
                                Text(step)
                                    .font(.system(size: 12))
                                    .foregroundColor(p.ink2)
                                    .lineSpacing(2.5)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .grokPanel(cornerRadius: 13, fill: p.surface2.opacity(p.isDark ? 0.42 : 0.56), shadow: 5)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
        }
    }
}

public struct ToolCallsTrayView: View {
    @Environment(\.grokPalette) private var p
    let traces: [ToolCallTrace]
    @StateObject private var expanded = LocalValue(false)

    private var hasRunning: Bool {
        traces.contains { $0.status == "running" }
    }

    private var hasError: Bool {
        traces.contains { $0.status == "denied" || $0.status == "blocked" }
    }

    private var totalDurationLabel: String {
        let totalMs = traces.reduce(0) { $0 + max(0, $1.durationMs) }
        if totalMs >= 1000 {
            return String(format: "%.1fs", Double(totalMs) / 1000.0)
        }
        return totalMs > 0 ? "\(totalMs)ms" : ""
    }

    private var compactSummary: String {
        if let active = traces.last(where: { $0.status == "running" }) {
            return "执行中 · \(active.toolName)（共 \(traces.count) 步）"
        }
        // Group top 2 tool names by count (e.g. "omp:bash × 19 · omp:read × 6")
        var counts: [String: Int] = [:]
        var order: [String] = []
        for t in traces {
            if counts[t.toolName] == nil { order.append(t.toolName) }
            counts[t.toolName, default: 0] += 1
        }
        let parts = order.prefix(2).map { name -> String in
            let c = counts[name] ?? 1
            return c > 1 ? "\(name) ×\(c)" : name
        }
        let tail = parts.isEmpty ? "" : " · " + parts.joined(separator: " / ")
        return "已调用 \(traces.count) 次工具\(tail)"
    }

    public var body: some View {
        if !traces.isEmpty {
            let dotColor: Color = hasRunning ? p.cyan : (hasError ? p.rose : p.emerald)
            VStack(alignment: .leading, spacing: 7) {
                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                        expanded.value.toggle()
                    }
                } label: {
                    HStack(spacing: 7) {
                        ZStack {
                            Circle().fill(dotColor.opacity(0.16)).frame(width: 16, height: 16)
                            Circle().fill(dotColor).frame(width: 5.5, height: 5.5)
                        }
                        Text(compactSummary)
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(p.ink2)
                            .lineLimit(1)
                        if !totalDurationLabel.isEmpty {
                            Text(totalDurationLabel)
                                .font(.system(size: 10, weight: .medium, design: .monospaced))
                                .foregroundColor(p.ink3)
                        }
                        Image(systemName: expanded.value ? "chevron.up" : "chevron.down")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundColor(p.ink3)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .grokGlassCapsule(fill: p.surface2.opacity(p.isDark ? 0.56 : 0.78), border: p.hairline)
                }
                .buttonStyle(GrokPressStyle(scale: 0.97))

                if expanded.value {
                    ScrollView {
                        VStack(spacing: 0) {
                            ForEach(Array(traces.enumerated()), id: \.element.id) { idx, trace in
                                if idx > 0 {
                                    Rectangle()
                                        .fill(p.hairline)
                                        .frame(height: 0.75)
                                        .padding(.leading, 34)
                                }
                                let statusColor: Color = trace.status == "success"
                                    ? p.emerald
                                    : ((trace.status == "denied" || trace.status == "blocked") ? p.rose : p.cyan)
                                HStack(spacing: 8) {
                                    ZStack {
                                        Circle().fill(statusColor.opacity(0.14)).frame(width: 16, height: 16)
                                        Circle().fill(statusColor).frame(width: 4.5, height: 4.5)
                                    }
                                    Text(trace.toolName)
                                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                        .foregroundColor(p.ink1)
                                    Text(trace.summary)
                                        .font(.system(size: 11))
                                        .foregroundColor(p.ink3)
                                        .lineLimit(1)
                                    Spacer(minLength: 4)
                                    if trace.durationMs > 0 {
                                        Text("\(trace.durationMs)ms")
                                            .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                                            .foregroundColor(p.ink3)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(Capsule().fill(p.surface2.opacity(0.75)))
                                    }
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6.5)
                            }
                        }
                    }
                    .frame(maxHeight: traces.count > 6 ? 220 : nil)
                    .grokPanel(cornerRadius: 12, fill: p.surface2.opacity(p.isDark ? 0.42 : 0.58), shadow: 4)
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
        }
    }
}

public struct CodeArtifactCardView: View {
    @Environment(\.grokPalette) private var p
    let artifact: CodeArtifact
    let onExpandCanvas: (CodeArtifact) -> Void
    let onCopied: () -> Void
    @StateObject private var copied = LocalValue(false)

    public var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                HStack(spacing: 4) {
                    Circle().fill(p.rose.opacity(0.85)).frame(width: 7, height: 7)
                    Circle().fill(p.ember.opacity(0.85)).frame(width: 7, height: 7)
                    Circle().fill(p.emerald.opacity(0.85)).frame(width: 7, height: 7)
                }
                HStack(spacing: 5) {
                    Image(systemName: "chevron.left.forwardslash.chevron.right")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundColor(Color(argb: 0xFF9CA3AF))
                    Text(artifact.filename)
                        .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                        .foregroundColor(Color(argb: 0xFFD1D5DB))
                        .lineLimit(1)
                }
                Spacer()
                HStack(spacing: 7) {
                    Button {
                        AppleClipboard.copy(artifact.code)
                        copied.value = true
                        onCopied()
                    } label: {
                        Image(systemName: copied.value ? "checkmark" : "doc.on.doc")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(copied.value ? p.emerald : Color(argb: 0xFFB6BECD))
                            .frame(width: 26, height: 26)
                            .background(Circle().fill(Color.white.opacity(0.07)))
                            .overlay(Circle().strokeBorder(Color.white.opacity(0.10), lineWidth: 0.75))
                    }
                    .buttonStyle(GrokPressStyle(scale: 0.92))

                    Button {
                        onExpandCanvas(artifact)
                    } label: {
                        Image(systemName: "arrow.up.left.and.arrow.down.right")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundColor(p.cyan)
                            .frame(width: 26, height: 26)
                            .background(Circle().fill(p.cyan.opacity(0.12)))
                            .overlay(Circle().strokeBorder(p.cyan.opacity(0.22), lineWidth: 0.75))
                    }
                    .buttonStyle(GrokPressStyle(scale: 0.92))
                }
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .background(
                LinearGradient(
                    colors: [Color.white.opacity(0.065), Color.white.opacity(0.025)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )

            Rectangle()
                .fill(Color.white.opacity(0.07))
                .frame(height: 0.75)

            ScrollView(.horizontal, showsIndicators: false) {
                Text(artifact.code)
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundColor(Color(argb: 0xFFE5E7EB))
                    .lineSpacing(3)
                    .textSelection(.enabled)
                    .padding(12)
            }
        }
        .background(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [p.codeBg, p.codeBg.opacity(0.92), Color.black],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(
                    LinearGradient(
                        colors: [Color.white.opacity(0.20), p.hairlineStrong, Color.white.opacity(0.05)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1
                )
        )
        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
        .shadow(color: p.cardShadow, radius: 10, y: 5)
    }
}

private enum MarkdownBlock: Identifiable {
    case heading(id: Int, level: Int, text: String)
    case paragraph(id: Int, text: String)
    case bullet(id: Int, text: String)
    case numbered(id: Int, index: String, text: String)
    case blockquote(id: Int, text: String)
    case codeBlock(id: Int, language: String, code: String)
    case table(id: Int, headers: [String], rows: [[String]])
    case divider(id: Int)

    var id: Int {
        switch self {
        case .heading(let id, _, _),
             .paragraph(let id, _),
             .bullet(let id, _),
             .numbered(let id, _, _),
             .blockquote(let id, _),
             .codeBlock(let id, _, _),
             .table(let id, _, _),
             .divider(let id):
            return id
        }
    }
}

private enum MarkdownBlockParser {
    static func parse(_ source: String) -> [MarkdownBlock] {
        let lines = source.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        var blocks: [MarkdownBlock] = []
        var i = 0
        var nextId = 0

        func makeId() -> Int {
            defer { nextId += 1 }
            return nextId
        }

        while i < lines.count {
            let line = lines[i]
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if trimmed.isEmpty {
                i += 1
                continue
            }

            // 1. Fenced code block (```lang ... ```)
            if trimmed.hasPrefix("```") {
                let lang = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                var codeLines: [String] = []
                i += 1
                while i < lines.count {
                    if lines[i].trimmingCharacters(in: .whitespaces).hasPrefix("```") {
                        i += 1
                        break
                    }
                    codeLines.append(lines[i])
                    i += 1
                }
                blocks.append(.codeBlock(id: makeId(), language: lang.isEmpty ? "code" : lang, code: codeLines.joined(separator: "\n")))
                continue
            }

            // 2. Horizontal rule (--- / *** / ___)
            if trimmed == "---" || trimmed == "***" || trimmed == "___" {
                blocks.append(.divider(id: makeId()))
                i += 1
                continue
            }

            // 3. Headings (# .. ######)
            if let heading = parseHeading(trimmed) {
                blocks.append(.heading(id: makeId(), level: heading.0, text: heading.1))
                i += 1
                continue
            }

            // 4. Markdown Table (| col | col | followed by | --- | --- |)
            if trimmed.hasPrefix("|"), i + 1 < lines.count, isTableSeparator(lines[i + 1]) {
                let headers = splitTableRow(trimmed)
                i += 2
                var rows: [[String]] = []
                while i < lines.count {
                    let rowLine = lines[i].trimmingCharacters(in: .whitespaces)
                    if !rowLine.hasPrefix("|") { break }
                    rows.append(splitTableRow(rowLine))
                    i += 1
                }
                blocks.append(.table(id: makeId(), headers: headers, rows: rows))
                continue
            }

            // 5. Blockquote (> ...)
            if trimmed.hasPrefix(">") {
                var qLines: [String] = []
                while i < lines.count {
                    let t = lines[i].trimmingCharacters(in: .whitespaces)
                    if !t.hasPrefix(">") { break }
                    var content = String(t.dropFirst())
                    if content.hasPrefix(" ") { content = String(content.dropFirst()) }
                    qLines.append(content)
                    i += 1
                }
                blocks.append(.blockquote(id: makeId(), text: qLines.joined(separator: "\n")))
                continue
            }

            // 6. Unordered list (- / * / •)
            if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") || trimmed.hasPrefix("• ") {
                blocks.append(.bullet(id: makeId(), text: String(trimmed.dropFirst(2))))
                i += 1
                continue
            }

            // 7. Ordered list (1. / 2. / ...)
            if let ord = parseOrderedItem(trimmed) {
                blocks.append(.numbered(id: makeId(), index: ord.0, text: ord.1))
                i += 1
                continue
            }

            // 8. Normal paragraph (merge contiguous plain lines)
            var paraLines: [String] = [line]
            i += 1
            while i < lines.count {
                let nextTrim = lines[i].trimmingCharacters(in: .whitespaces)
                if nextTrim.isEmpty
                    || nextTrim.hasPrefix("```")
                    || nextTrim.hasPrefix("#")
                    || nextTrim.hasPrefix(">")
                    || nextTrim.hasPrefix("- ")
                    || nextTrim.hasPrefix("* ")
                    || nextTrim.hasPrefix("• ")
                    || nextTrim == "---"
                    || nextTrim == "***"
                    || (nextTrim.hasPrefix("|") && i + 1 < lines.count && isTableSeparator(lines[i + 1]))
                    || parseOrderedItem(nextTrim) != nil
                {
                    break
                }
                paraLines.append(lines[i])
                i += 1
            }
            blocks.append(.paragraph(id: makeId(), text: paraLines.joined(separator: "\n")))
        }
        return blocks
    }

    private static func parseHeading(_ line: String) -> (Int, String)? {
        var hashes = 0
        for ch in line {
            if ch == "#" { hashes += 1 } else { break }
        }
        guard hashes >= 1 && hashes <= 6 else { return nil }
        let rest = line.dropFirst(hashes)
        guard rest.first == " " else { return nil }
        return (hashes, rest.trimmingCharacters(in: .whitespaces))
    }

    private static func parseOrderedItem(_ line: String) -> (String, String)? {
        guard let dotIdx = line.firstIndex(of: ".") else { return nil }
        let prefix = line[..<dotIdx]
        guard !prefix.isEmpty, prefix.count <= 3, prefix.allSatisfy(\.isNumber) else { return nil }
        let afterDot = line.index(after: dotIdx)
        guard afterDot < line.endIndex, line[afterDot] == " " else { return nil }
        let content = String(line[line.index(after: afterDot)...]).trimmingCharacters(in: .whitespaces)
        return ("\(prefix).", content)
    }

    private static func isTableSeparator(_ line: String) -> Bool {
        let t = line.trimmingCharacters(in: .whitespaces)
        guard t.contains("-") && t.contains("|") else { return false }
        let allowed = CharacterSet(charactersIn: "|-: ")
        return t.unicodeScalars.allSatisfy { allowed.contains($0) }
    }

    private static func splitTableRow(_ line: String) -> [String] {
        var s = line.trimmingCharacters(in: .whitespaces)
        if s.hasPrefix("|") { s.removeFirst() }
        if s.hasSuffix("|") { s.removeLast() }
        return s.components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespaces) }
    }
}

private struct InlineCodeBlockCard: View {
    @Environment(\.grokPalette) private var p
    let language: String
    let code: String
    @StateObject private var copied = LocalValue(false)

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(language.uppercased())
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundColor(Color(argb: 0xFF9CA3AF))
                Spacer()
                Button {
                    AppleClipboard.copy(code)
                    copied.value = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: copied.value ? "checkmark" : "doc.on.doc")
                            .font(.system(size: 10.5, weight: .semibold))
                        Text(copied.value ? "已复制" : "复制")
                            .font(.system(size: 10.5, weight: .medium))
                    }
                    .foregroundColor(copied.value ? p.emerald : Color(argb: 0xFFCBD5E1))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .background(Color.white.opacity(0.06))

            ScrollView(.horizontal, showsIndicators: false) {
                Text(code)
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundColor(Color(argb: 0xFFE5E7EB))
                    .lineSpacing(3)
                    .textSelection(.enabled)
                    .padding(11)
            }
        }
        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(p.codeBg))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(p.hairlineStrong, lineWidth: 0.75))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

public struct RichMarkdownView: View {
    @Environment(\.grokPalette) private var p
    let text: String

    public var body: some View {
        let blocks = MarkdownBlockParser.parse(text)
        VStack(alignment: .leading, spacing: 9) {
            ForEach(blocks) { block in
                switch block {
                case .heading(_, let level, let content):
                    inlineText(content)
                        .font(.system(size: headingSize(level), weight: level <= 2 ? .bold : .semibold))
                        .foregroundColor(p.ink1)
                        .padding(.top, level == 1 ? 6 : 4)

                case .paragraph(_, let content):
                    inlineText(content)
                        .font(.system(size: 15))
                        .foregroundColor(p.ink1)
                        .lineSpacing(5.5)

                case .bullet(_, let content):
                    HStack(alignment: .top, spacing: 8) {
                        Circle()
                            .fill(p.cyan.opacity(0.85))
                            .frame(width: 5, height: 5)
                            .padding(.top, 8)
                        inlineText(content)
                            .font(.system(size: 14.5))
                            .foregroundColor(p.ink1)
                            .lineSpacing(5)
                    }
                    .padding(.leading, 4)

                case .numbered(_, let idx, let content):
                    HStack(alignment: .top, spacing: 7) {
                        Text(idx)
                            .font(.system(size: 13.5, weight: .semibold, design: .monospaced))
                            .foregroundColor(p.cyan)
                            .frame(minWidth: 22, alignment: .trailing)
                        inlineText(content)
                            .font(.system(size: 14.5))
                            .foregroundColor(p.ink1)
                            .lineSpacing(5)
                    }

                case .blockquote(_, let content):
                    HStack(alignment: .top, spacing: 10) {
                        RoundedRectangle(cornerRadius: 2)
                            .fill(p.cyan.opacity(0.75))
                            .frame(width: 3)
                        inlineText(content)
                            .font(.system(size: 13.5))
                            .foregroundColor(p.ink2)
                            .lineSpacing(4.5)
                    }
                    .padding(.vertical, 6)
                    .padding(.horizontal, 10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(p.surface2.opacity(0.65)))

                case .codeBlock(_, let lang, let code):
                    InlineCodeBlockCard(language: lang, code: code)

                case .table(_, let headers, let rows):
                    ScrollView(.horizontal, showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 0) {
                            HStack(spacing: 0) {
                                ForEach(Array(headers.enumerated()), id: \.offset) { _, h in
                                    inlineText(h)
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundColor(p.ink1)
                                        .frame(minWidth: 96, maxWidth: 200, alignment: .leading)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 7)
                                }
                            }
                            .background(p.surface2.opacity(0.9))

                            ForEach(Array(rows.enumerated()), id: \.offset) { rIdx, row in
                                Rectangle().fill(p.hairline).frame(height: 0.75)
                                HStack(spacing: 0) {
                                    ForEach(0..<max(headers.count, row.count), id: \.self) { cIdx in
                                        let cell = cIdx < row.count ? row[cIdx] : ""
                                        inlineText(cell)
                                            .font(.system(size: 12))
                                            .foregroundColor(p.ink2)
                                            .frame(minWidth: 96, maxWidth: 200, alignment: .leading)
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 6.5)
                                    }
                                }
                                .background(rIdx % 2 == 1 ? p.surface2.opacity(0.32) : Color.clear)
                            }
                        }
                        .overlay(RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(p.hairlineStrong, lineWidth: 0.75))
                        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
                    }

                case .divider:
                    GrokHairline()
                        .padding(.vertical, 4)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .textSelection(.enabled)
        .tint(p.cyan)
    }

    private func headingSize(_ level: Int) -> CGFloat {
        switch level {
        case 1: return 19
        case 2: return 16.5
        case 3: return 15
        default: return 14.2
        }
    }

    private func inlineText(_ raw: String) -> Text {
        if let attr = try? AttributedString(
            markdown: raw,
            options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        ) {
            return Text(attr)
        }
        return Text(raw)
    }
}

public struct VoiceOrbView: View {
    @Environment(\.grokPalette) private var p
    let stage: VoiceStage

    public var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            Canvas { ctx, size in
                let minSide = max(min(size.width, size.height), 1)
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let baseR = minSide * 0.29
                let (c1, c2): (Color, Color) = {
                    switch stage {
                    case .listening: return (p.cyan, p.violet)
                    case .thinking: return (p.violet, p.ember)
                    case .speaking: return (p.emerald, p.cyan)
                    case .muted: return (p.ink3, p.surface3)
                    }
                }()
                let amp: Double = stage == .muted ? 2.2 : (stage == .speaking ? 12.0 : 8.2)
                let speed: Double = stage == .thinking ? 3.1 : (stage == .speaking ? 2.3 : 1.85)
                let isMuted = stage == .muted
                let pulse = 0.5 + 0.5 * sin(t * (stage == .thinking ? 2.4 : 1.65))

                let glowRadius = baseR * 1.68
                let glowRect = CGRect(
                    x: center.x - glowRadius,
                    y: center.y - glowRadius,
                    width: glowRadius * 2,
                    height: glowRadius * 2
                )
                ctx.fill(
                    Path(ellipseIn: glowRect),
                    with: .radialGradient(
                        Gradient(colors: [
                            c1.opacity(isMuted ? 0.12 : 0.34),
                            c2.opacity(isMuted ? 0.05 : 0.15),
                            .clear
                        ]),
                        center: center,
                        startRadius: 2,
                        endRadius: glowRadius
                    )
                )

                for (idx, factor) in [CGFloat(1.16), CGFloat(1.36)].enumerated() {
                    let direction = idx == 0 ? 1.0 : -0.75
                    let start = t * direction + Double(idx) * 1.25
                    var arc = Path()
                    arc.addArc(
                        center: center,
                        radius: baseR * factor,
                        startAngle: .radians(start),
                        endAngle: .radians(start + 1.28),
                        clockwise: false
                    )
                    ctx.stroke(
                        arc,
                        with: .linearGradient(
                            Gradient(colors: [c1.opacity(isMuted ? 0.16 : 0.55), c2.opacity(0.05)]),
                            startPoint: CGPoint(x: 0, y: 0),
                            endPoint: CGPoint(x: size.width, y: size.height)
                        ),
                        style: StrokeStyle(lineWidth: idx == 0 ? 1.4 : 1.0, lineCap: .round)
                    )
                }

                let breathingR = baseR * (1.07 + CGFloat(pulse) * 0.035)
                let breathingRect = CGRect(
                    x: center.x - breathingR,
                    y: center.y - breathingR,
                    width: breathingR * 2,
                    height: breathingR * 2
                )
                ctx.stroke(
                    Path(ellipseIn: breathingRect),
                    with: .color(c1.opacity(isMuted ? 0.10 : 0.12 + pulse * 0.10)),
                    lineWidth: 1
                )

                var blob = Path()
                let points = 120
                for i in 0...points {
                    let angle = (Double(i) / Double(points)) * Double.pi * 2
                    let wave = sin(angle * 3 + t * speed) * amp
                        + cos(angle * 5 - t * speed * 1.2) * (amp * 0.55)
                        + sin(angle * 2 - t * speed * 0.55) * (amp * 0.24)
                    let radius = max(Double(baseR) + wave, Double(baseR) * 0.55)
                    let x = center.x + CGFloat(cos(angle) * radius)
                    let y = center.y + CGFloat(sin(angle) * radius)
                    if i == 0 {
                        blob.move(to: CGPoint(x: x, y: y))
                    } else {
                        blob.addLine(to: CGPoint(x: x, y: y))
                    }
                }
                blob.closeSubpath()

                ctx.fill(
                    blob,
                    with: .radialGradient(
                        Gradient(colors: [c1.opacity(isMuted ? 0.10 : 0.22), c2.opacity(0.10), .clear]),
                        center: CGPoint(x: center.x - baseR * 0.16, y: center.y - baseR * 0.16),
                        startRadius: 2,
                        endRadius: baseR * 1.12
                    )
                )
                ctx.stroke(
                    blob,
                    with: .linearGradient(
                        Gradient(colors: [c1, c2]),
                        startPoint: CGPoint(x: 0, y: 0),
                        endPoint: CGPoint(x: size.width, y: size.height)
                    ),
                    style: StrokeStyle(lineWidth: 3.4, lineCap: .round, lineJoin: .round)
                )

                let coreRadius = baseR * 0.61
                let coreRect = CGRect(
                    x: center.x - coreRadius,
                    y: center.y - coreRadius,
                    width: coreRadius * 2,
                    height: coreRadius * 2
                )
                ctx.fill(
                    Path(ellipseIn: coreRect),
                    with: .radialGradient(
                        Gradient(colors: [
                            Color.white.opacity(isMuted ? 0.34 : 0.76),
                            c1.opacity(isMuted ? 0.16 : 0.34),
                            c2.opacity(0.08),
                            .clear
                        ]),
                        center: center,
                        startRadius: 2,
                        endRadius: coreRadius * 1.12
                    )
                )
                ctx.stroke(
                    Path(ellipseIn: coreRect),
                    with: .color(Color.white.opacity(isMuted ? 0.14 : 0.20)),
                    lineWidth: 1
                )

                let specRect = CGRect(
                    x: center.x - coreRadius * 0.44,
                    y: center.y - coreRadius * 0.60,
                    width: coreRadius * 0.68,
                    height: coreRadius * 0.44
                )
                ctx.fill(
                    Path(ellipseIn: specRect),
                    with: .radialGradient(
                        Gradient(colors: [Color.white.opacity(isMuted ? 0.36 : 0.58), .clear]),
                        center: CGPoint(x: specRect.midX, y: specRect.midY),
                        startRadius: 0,
                        endRadius: coreRadius * 0.48
                    )
                )

                let orbitAngle = t * (stage == .thinking ? 2.0 : 1.25)
                let dotCenter = CGPoint(
                    x: center.x + CGFloat(cos(orbitAngle)) * baseR * 1.26,
                    y: center.y + CGFloat(sin(orbitAngle)) * baseR * 1.26
                )
                let haloRect = CGRect(x: dotCenter.x - 10, y: dotCenter.y - 10, width: 20, height: 20)
                ctx.fill(
                    Path(ellipseIn: haloRect),
                    with: .radialGradient(
                        Gradient(colors: [c1.opacity(isMuted ? 0.18 : 0.45), .clear]),
                        center: dotCenter,
                        startRadius: 0,
                        endRadius: 10
                    )
                )
                ctx.fill(
                    Path(ellipseIn: CGRect(x: dotCenter.x - 2.5, y: dotCenter.y - 2.5, width: 5, height: 5)),
                    with: .color(c1.opacity(isMuted ? 0.55 : 0.95))
                )
            }
        }
    }
}

public struct ProceduralArtworkView: View {
    let kind: String
    let enhanced: Bool

    public var body: some View {
        Canvas { ctx, size in
            let w = max(size.width, 1)
            let h = max(size.height, 1)
            let rect = CGRect(origin: .zero, size: size)

            switch kind {
            case "obsidian":
                ctx.fill(
                    Path(rect),
                    with: .radialGradient(
                        Gradient(colors: [
                            enhanced ? Color(argb: 0xFF174260) : Color(argb: 0xFF0E2133),
                            Color(argb: 0xFF071019),
                            Color(argb: 0xFF020305)
                        ]),
                        center: CGPoint(x: w * 0.34, y: h * 0.28),
                        startRadius: 4,
                        endRadius: w * 0.95
                    )
                )
                ctx.fill(
                    Path(ellipseIn: CGRect(x: w * 0.50, y: h * 0.50, width: w * 0.72, height: h * 0.72)),
                    with: .radialGradient(
                        Gradient(colors: [Color(argb: 0xFF38BDF8).opacity(enhanced ? 0.28 : 0.12), .clear]),
                        center: CGPoint(x: w * 0.86, y: h * 0.86),
                        startRadius: 2,
                        endRadius: w * 0.44
                    )
                )
                var beam = Path()
                beam.move(to: CGPoint(x: w * 0.05, y: 0))
                beam.addLine(to: CGPoint(x: w * 0.28, y: 0))
                beam.addLine(to: CGPoint(x: w * 0.76, y: h))
                beam.addLine(to: CGPoint(x: w * 0.48, y: h))
                beam.closeSubpath()
                ctx.fill(
                    beam,
                    with: .linearGradient(
                        Gradient(colors: [.white.opacity(enhanced ? 0.16 : 0.08), .clear]),
                        startPoint: .zero,
                        endPoint: CGPoint(x: w, y: h)
                    )
                )
                let ringRect = CGRect(x: w * 0.23, y: h * 0.18, width: w * 0.54, height: w * 0.54)
                let ring = Path(ellipseIn: ringRect)
                ctx.stroke(
                    ring,
                    with: .color(Color(argb: 0xFF38BDF8).opacity(enhanced ? 0.20 : 0.10)),
                    lineWidth: enhanced ? 14 : 10
                )
                ctx.stroke(
                    ring,
                    with: .linearGradient(
                        Gradient(colors: [
                            Color(argb: 0xFF7DD3FC).opacity(enhanced ? 0.95 : 0.55),
                            Color(argb: 0xFF38BDF8).opacity(0.35),
                            Color(argb: 0xFFA78BFA).opacity(0.30)
                        ]),
                        startPoint: CGPoint(x: 0, y: 0),
                        endPoint: CGPoint(x: w, y: h)
                    ),
                    lineWidth: enhanced ? 4.5 : 2.5
                )
                let innerRing = Path(ellipseIn: ringRect.insetBy(dx: w * 0.075, dy: w * 0.075))
                ctx.stroke(innerRing, with: .color(Color.white.opacity(enhanced ? 0.22 : 0.12)), lineWidth: 1)
                ctx.fill(
                    Path(ellipseIn: CGRect(x: w * 0.12, y: h * 0.10, width: w * 0.40, height: h * 0.16)),
                    with: .linearGradient(
                        Gradient(colors: [.white.opacity(enhanced ? 0.20 : 0.10), .clear]),
                        startPoint: .zero,
                        endPoint: CGPoint(x: w, y: h)
                    )
                )

            case "rain":
                ctx.fill(
                    Path(rect),
                    with: .linearGradient(
                        Gradient(colors: [
                            Color(argb: 0xFF07050F),
                            Color(argb: 0xFF1B102E),
                            enhanced ? Color(argb: 0xFF432016) : Color(argb: 0xFF241216)
                        ]),
                        startPoint: .zero,
                        endPoint: CGPoint(x: w, y: h)
                    )
                )
                ctx.fill(
                    Path(ellipseIn: CGRect(x: w * 0.04, y: h * 0.05, width: w * 0.48, height: w * 0.48)),
                    with: .radialGradient(
                        Gradient(colors: [Color(argb: 0xFFFB923C).opacity(enhanced ? 0.56 : 0.28), .clear]),
                        center: CGPoint(x: w * 0.28, y: h * 0.28),
                        startRadius: 2,
                        endRadius: w * 0.28
                    )
                )
                ctx.fill(
                    Path(ellipseIn: CGRect(x: w * 0.46, y: h * 0.00, width: w * 0.54, height: w * 0.54)),
                    with: .radialGradient(
                        Gradient(colors: [Color(argb: 0xFFA78BFA).opacity(enhanced ? 0.52 : 0.25), .clear]),
                        center: CGPoint(x: w * 0.74, y: h * 0.26),
                        startRadius: 2,
                        endRadius: w * 0.32
                    )
                )
                for i in 0..<14 {
                    let x = w * (0.05 + CGFloat(i) * 0.07)
                    let top = h * (0.16 + CGFloat((i * 7) % 6) * 0.075)
                    var streak = Path()
                    streak.move(to: CGPoint(x: x, y: top))
                    streak.addLine(to: CGPoint(x: x - w * 0.09, y: min(top + h * 0.28, h)))
                    ctx.stroke(streak, with: .color(Color.white.opacity(enhanced ? 0.16 : 0.09)), lineWidth: 1)
                }
                let towers: [(CGFloat, CGFloat, CGFloat)] = [
                    (0.08, 0.54, 0.18), (0.28, 0.44, 0.20), (0.50, 0.34, 0.23), (0.76, 0.50, 0.17)
                ]
                for tower in towers {
                    let towerRect = CGRect(
                        x: w * tower.0,
                        y: h * tower.1,
                        width: w * tower.2,
                        height: h * (1 - tower.1)
                    )
                    ctx.fill(Path(towerRect), with: .color(Color(argb: 0xDD05060A)))
                    ctx.stroke(
                        Path(towerRect),
                        with: .color(Color(argb: 0xFFA78BFA).opacity(enhanced ? 0.26 : 0.12)),
                        lineWidth: 0.75
                    )
                    let cols = 3
                    let rows = 5
                    for row in 0..<rows {
                        for col in 0..<cols {
                            if (row + col + Int(tower.0 * 100)) % 3 != 0 {
                                let lightRect = CGRect(
                                    x: towerRect.minX + towerRect.width * (0.18 + CGFloat(col) * 0.27),
                                    y: towerRect.minY + towerRect.height * (0.12 + CGFloat(row) * 0.14),
                                    width: max(2, towerRect.width * 0.10),
                                    height: max(3, towerRect.height * 0.045)
                                )
                                let lightColor = (row + col) % 2 == 0
                                    ? Color(argb: 0xFFFB923C)
                                    : Color(argb: 0xFFA78BFA)
                                ctx.fill(Path(lightRect), with: .color(lightColor.opacity(enhanced ? 0.48 : 0.24)))
                            }
                        }
                    }
                }
                ctx.fill(
                    Path(rect),
                    with: .linearGradient(
                        Gradient(colors: [.clear, Color.black.opacity(0.64)]),
                        startPoint: CGPoint(x: 0, y: h * 0.55),
                        endPoint: CGPoint(x: 0, y: h)
                    )
                )

            case "monolith":
                ctx.fill(Path(rect), with: .color(Color(argb: 0xFF0C0D11)))
                for i in 0..<9 {
                    let x = w * CGFloat(i) / 8
                    var line = Path()
                    line.move(to: CGPoint(x: x, y: 0))
                    line.addLine(to: CGPoint(x: x, y: h))
                    ctx.stroke(line, with: .color(Color.white.opacity(enhanced ? 0.045 : 0.025)), lineWidth: 0.75)
                }
                var beam = Path()
                beam.move(to: CGPoint(x: w * 0.16, y: 0))
                beam.addLine(to: CGPoint(x: w * 0.72, y: 0))
                beam.addLine(to: CGPoint(x: w * 0.42, y: h))
                beam.addLine(to: CGPoint(x: 0, y: h))
                beam.closeSubpath()
                ctx.fill(
                    beam,
                    with: .linearGradient(
                        Gradient(colors: [
                            enhanced ? Color.white.opacity(0.82) : Color(argb: 0xFFCBD5E1).opacity(0.65),
                            Color(argb: 0xFF475569).opacity(0.50),
                            Color(argb: 0xFF0D0E12)
                        ]),
                        startPoint: .zero,
                        endPoint: CGPoint(x: w, y: h)
                    )
                )
                ctx.fill(
                    Path(ellipseIn: CGRect(x: w * 0.08, y: h * 0.10, width: w * 0.54, height: h * 0.54)),
                    with: .radialGradient(
                        Gradient(colors: [Color.white.opacity(enhanced ? 0.11 : 0.05), .clear]),
                        center: CGPoint(x: w * 0.34, y: h * 0.32),
                        startRadius: 2,
                        endRadius: w * 0.30
                    )
                )
                let monolithRect = CGRect(x: w * 0.42, y: h * 0.20, width: w * 0.24, height: h * 0.64)
                ctx.fill(Path(monolithRect), with: .color(Color(argb: 0xFF06070A)))
                ctx.stroke(
                    Path(monolithRect),
                    with: .linearGradient(
                        Gradient(colors: [Color.white.opacity(enhanced ? 0.42 : 0.22), Color.white.opacity(0.03)]),
                        startPoint: CGPoint(x: monolithRect.minX, y: monolithRect.minY),
                        endPoint: CGPoint(x: monolithRect.maxX, y: monolithRect.maxY)
                    ),
                    lineWidth: 1
                )
                var reflection = Path()
                reflection.move(to: CGPoint(x: monolithRect.maxX + w * 0.025, y: monolithRect.minY))
                reflection.addLine(to: CGPoint(x: monolithRect.maxX + w * 0.025, y: monolithRect.maxY))
                ctx.stroke(reflection, with: .color(Color(argb: 0xFF38BDF8).opacity(enhanced ? 0.55 : 0.22)), lineWidth: 2)

            default:
                ctx.fill(
                    Path(rect),
                    with: .linearGradient(
                        Gradient(colors: [Color(argb: 0xFF060A12), Color(argb: 0xFF111827), Color(argb: 0xFF08111B)]),
                        startPoint: .zero,
                        endPoint: CGPoint(x: w, y: h)
                    )
                )
                ctx.fill(
                    Path(ellipseIn: CGRect(x: w * 0.28, y: h * 0.02, width: w * 0.74, height: w * 0.74)),
                    with: .radialGradient(
                        Gradient(colors: [Color(argb: 0xFF34D399).opacity(enhanced ? 0.52 : 0.25), .clear]),
                        center: CGPoint(x: w * 0.66, y: h * 0.30),
                        startRadius: 2,
                        endRadius: w * 0.36
                    )
                )
                var sweep = Path()
                sweep.move(to: CGPoint(x: 0, y: h * 0.72))
                sweep.addLine(to: CGPoint(x: w, y: h * 0.18))
                sweep.addLine(to: CGPoint(x: w, y: h * 0.34))
                sweep.addLine(to: CGPoint(x: 0, y: h * 0.88))
                sweep.closeSubpath()
                ctx.fill(
                    sweep,
                    with: .linearGradient(
                        Gradient(colors: [Color.white.opacity(enhanced ? 0.14 : 0.07), .clear]),
                        startPoint: .zero,
                        endPoint: CGPoint(x: w, y: h)
                    )
                )
                let panelRect = CGRect(x: w * 0.22, y: h * 0.28, width: w * 0.56, height: h * 0.42)
                ctx.fill(
                    Path(roundedRect: panelRect, cornerRadius: 16),
                    with: .linearGradient(
                        Gradient(colors: [Color.white.opacity(0.20), Color.white.opacity(0.055)]),
                        startPoint: CGPoint(x: panelRect.minX, y: panelRect.minY),
                        endPoint: CGPoint(x: panelRect.maxX, y: panelRect.maxY)
                    )
                )
                ctx.stroke(
                    Path(roundedRect: panelRect, cornerRadius: 16),
                    with: .color(Color.white.opacity(enhanced ? 0.32 : 0.16)),
                    lineWidth: 1
                )
                let innerRect = panelRect.insetBy(dx: w * 0.07, dy: h * 0.075)
                ctx.stroke(
                    Path(roundedRect: innerRect, cornerRadius: 9),
                    with: .color(Color(argb: 0xFF34D399).opacity(enhanced ? 0.50 : 0.24)),
                    lineWidth: enhanced ? 1.5 : 1
                )
                ctx.fill(
                    Path(ellipseIn: CGRect(x: w * 0.17, y: h * 0.16, width: w * 0.30, height: h * 0.12)),
                    with: .linearGradient(
                        Gradient(colors: [Color.white.opacity(enhanced ? 0.20 : 0.10), .clear]),
                        startPoint: .zero,
                        endPoint: CGPoint(x: w, y: h)
                    )
                )
            }

            ctx.fill(
                Path(rect),
                with: .linearGradient(
                    Gradient(colors: [
                        Color.white.opacity(enhanced ? 0.08 : 0.045),
                        .clear,
                        Color.black.opacity(enhanced ? 0.24 : 0.18)
                    ]),
                    startPoint: .zero,
                    endPoint: CGPoint(x: w, y: h)
                )
            )
            ctx.fill(
                Path(rect),
                with: .radialGradient(
                    Gradient(colors: [.clear, Color.black.opacity(enhanced ? 0.38 : 0.28)]),
                    center: CGPoint(x: w * 0.5, y: h * 0.48),
                    startRadius: min(w, h) * 0.28,
                    endRadius: max(w, h) * 0.78
                )
            )
            ctx.stroke(
                Path(roundedRect: rect.insetBy(dx: 0.75, dy: 0.75), cornerRadius: 17),
                with: .color(Color.white.opacity(enhanced ? 0.18 : 0.10)),
                lineWidth: 1
            )
        }
    }
}

public struct ThemePaletteGridView: View {
    @Environment(\.grokPalette) private var p
    let selectedMode: AppThemeMode
    let onSelect: (AppThemeMode) -> Void

    private let columns = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]

    public var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            section(title: "暗色主题", modes: AppThemeMode.allCases.filter { $0.isDark })
            section(title: "亮色主题", modes: AppThemeMode.allCases.filter { !$0.isDark })
        }
    }

    @ViewBuilder
    private func section(title: String, modes: [AppThemeMode]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(p.ink3)
                    .tracking(0.4)
                Spacer()
                Text("\(modes.count)")
                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                    .foregroundColor(p.ink3)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(p.surface2.opacity(0.75)))
            }
            .padding(.horizontal, 4)

            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(modes) { mode in
                    let preview = GrokPalette.palette(for: mode)
                    let isSelected = mode == selectedMode
                    let edgeColors: [Color] = isSelected
                        ? [p.cyan, p.cyan.opacity(0.45), p.violet.opacity(0.32)]
                        : [preview.specular, preview.hairlineStrong, preview.hairline]
                    Button {
                        withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                            onSelect(mode)
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 9) {
                            HStack(spacing: 5) {
                                Circle()
                                    .fill(preview.bg)
                                    .frame(width: 15, height: 15)
                                    .overlay(Circle().strokeBorder(preview.hairlineStrong, lineWidth: 0.75))
                                Circle().fill(preview.cyan).frame(width: 15, height: 15)
                                Circle().fill(preview.violet).frame(width: 15, height: 15)
                                Circle()
                                    .fill(preview.ctaBg)
                                    .frame(width: 15, height: 15)
                                    .overlay(Circle().strokeBorder(preview.hairlineStrong, lineWidth: 0.75))
                                Spacer()
                                if isSelected {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundColor(p.cyan)
                                        .transition(.scale.combined(with: .opacity))
                                }
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text(mode.label)
                                    .font(.system(size: 13.5, weight: .semibold))
                                    .foregroundColor(preview.ink1)
                                    .lineLimit(1)
                                Text(mode.subtitle)
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundColor(preview.ink2)
                                    .lineLimit(1)
                            }
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [preview.surface1, preview.surface2.opacity(0.82)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(
                                    LinearGradient(colors: edgeColors, startPoint: .topLeading, endPoint: .bottomTrailing),
                                    lineWidth: isSelected ? 1.7 : 1
                                )
                        )
                        .shadow(
                            color: isSelected ? p.cyan.opacity(p.isDark ? 0.24 : 0.16) : p.cardShadow.opacity(0.7),
                            radius: isSelected ? 13 : 6,
                            x: 0,
                            y: isSelected ? 6 : 3
                        )
                    }
                    .buttonStyle(GrokPressStyle(scale: 0.975))
                    .animation(.spring(response: 0.34, dampingFraction: 0.82), value: selectedMode)
                }
            }
        }
    }
}
