import Foundation

enum Normalize {
    static func text(_ raw: String) -> String {
        raw.precomposedStringWithCanonicalMapping.lowercased()
            .split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }

    static func words(_ text: String) -> [String] {
        text.split { !$0.isLetter && !$0.isNumber && $0 != "_" }.map(String.init)
    }

    static func phone(_ raw: String) -> String? {
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard value.utf8.count <= 64 else { return nil }
        var digits = ""
        for (index, char) in value.enumerated() {
            if char == "+" && index == 0 { continue }
            if " ()-.".contains(char) { continue }
            guard char.isASCII, char.isNumber else { return nil }
            digits.append(char)
        }
        guard (3...15).contains(digits.count) else { return nil }
        return (value.hasPrefix("+") ? "+" : "") + digits
    }

    static func domain(_ raw: String) -> String? {
        var name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard name.utf8.count <= 254, name.allSatisfy({ $0.isASCII }) else { return nil }
        if name.hasSuffix(".") { name.removeLast() }
        let labels = name.split(separator: ".", omittingEmptySubsequences: false)
        guard labels.count >= 2, name.count <= 253, labels.allSatisfy({ part in
            (1...63).contains(part.count) && part.first != "-" && part.last != "-" &&
                part.allSatisfy { $0.isLetter || $0.isNumber || $0 == "-" }
        }) else { return nil }
        return name.lowercased()
    }

    static func email(_ raw: String) -> String? {
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines).precomposedStringWithCanonicalMapping
        let parts = value.components(separatedBy: "@")
        guard value.utf8.count <= 254, parts.count == 2, (1...64).contains(parts[0].utf8.count),
              !parts[0].hasPrefix("."), !parts[0].hasSuffix("."), !parts[0].contains(".."),
              parts[0].allSatisfy({ $0.isLetter || $0.isNumber || "._%+-".contains($0) }),
              parts[1] == parts[1].trimmingCharacters(in: .whitespacesAndNewlines),
              let host = domain(parts[1]) else { return nil }
        return parts[0] + "@" + host
    }

    static func sender(_ raw: String) -> String {
        if raw.contains("@") { return email(raw) ?? "" }
        if let number = phone(raw) { return number }
        let name = text(raw)
        guard name.utf8.count <= 128, name.contains(where: { $0.isLetter }),
              name.allSatisfy({ $0.isLetter || $0.isNumber || " ._-".contains($0) }) else { return "" }
        return name
    }

    static func suspiciousURL(_ text: String) -> Bool {
        for token in text.split(whereSeparator: { $0.isWhitespace }) {
            let value = String(token.prefix(2048)).trimmingCharacters(in: CharacterSet(charactersIn: "([<,>)]"))
            guard value.hasPrefix("https://") || value.hasPrefix("http://") || value.hasPrefix("www."),
                  let parts = URLComponents(string: value.hasPrefix("www.") ? "https://" + value : value),
                  let host = parts.host?.lowercased(), !host.isEmpty else { continue }
            let labels = host.split(separator: ".")
            if parts.user != nil || parts.scheme == "http" || host.contains(":") ||
                labels.contains(where: { $0.hasPrefix("xn--") }) ||
                (labels.count == 4 && labels.allSatisfy({ UInt8($0) != nil })) ||
                ["bit.ly", "tinyurl.com", "t.co"].contains(host) { return true }
        }
        return false
    }
}
