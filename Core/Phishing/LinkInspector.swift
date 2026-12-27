import Foundation

/// Parses text only. No resolver, web view, link preview or network client.
enum LinkInspector {
    static let brands: [String: [String]] = [
        "apple": ["apple.com", "icloud.com"], "paypal": ["paypal.com"],
        "amazon": ["amazon.com", "amazon.co.uk", "amazon.ca", "amazon.de"],
        "microsoft": ["microsoft.com", "live.com", "microsoftonline.com"],
        "google": ["google.com"], "netflix": ["netflix.com"],
        "chase": ["chase.com"], "wellsfargo": ["wellsfargo.com"],
        "usps": ["usps.com", "usps.gov"], "fedex": ["fedex.com"],
        "dhl": ["dhl.com"], "irs": ["irs.gov"], "hmrc": ["gov.uk"]
    ]
    private static let shorteners: Set<String> = [
        "bit.ly", "tinyurl.com", "t.co", "goo.gl", "ow.ly", "is.gd", "buff.ly", "rebrand.ly", "cutt.ly"
    ]
    private static let substitutions: [Character: Character] = [
        "а":"a", "е":"e", "і":"i", "о":"o", "р":"p", "с":"c", "х":"x", "у":"y",
        "α":"a", "ο":"o", "ρ":"p", "ӏ":"l", "0":"o", "1":"l", "3":"e", "5":"s"
    ]
    private static let hidden = CharacterSet(charactersIn: "\u{200b}\u{200c}\u{200d}\u{feff}\u{2060}")
        .union(CharacterSet(charactersIn: Unicode.Scalar(0x202a)!...Unicode.Scalar(0x202e)!))

    struct Link {
        let host: String
        let indicators: Set<PhishingIndicator>

        func belongs(to brand: String) -> Bool {
            (brands[brand] ?? []).contains { host == $0 || host.hasSuffix("." + $0) }
        }
    }

    static func parse(_ raw: String) -> Link? {
        guard raw.utf8.count <= 2048 else { return nil }
        let original = raw.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "<>(){}\"'!?,;.“”"))
        var value = original.components(separatedBy: hidden).joined()
        for dot in ["[.]", "(.)", "。", "．", "｡"] {
            value = value.replacingOccurrences(of: dot, with: ".")
        }
        if value.hasPrefix("hxxp") { value.replaceSubrange(value.startIndex..<value.index(value.startIndex, offsetBy: 4), with: "http") }
        if value.hasPrefix("https%3a") || value.hasPrefix("http%3a") {
            value = value.removingPercentEncoding ?? value
        }
        var flags = Set<PhishingIndicator>()
        if value != original { flags.insert(.obfuscated) }
        let explicit = value.hasPrefix("https://") || value.hasPrefix("http://")
        if !explicit {
            guard value.contains("."), !value.contains("://"), !value.contains("@") else { return nil }
            value = "https://" + value
        }
        let authority = value.dropFirst(value.hasPrefix("https://") ? 8 : 7)
            .prefix { !"/?#".contains($0) }
        guard !authority.isEmpty, !authority.contains("\\"),
              let parts = URLComponents(string: value), let url = parts.url,
              let rawHost = url.host(percentEncoded: true)?.lowercased(), !rawHost.isEmpty else { return nil }
        var host = rawHost.removingPercentEncoding ?? rawHost
        if host.hasSuffix(".") { host.removeLast() }
        let labels = host.split(separator: ".", omittingEmptySubsequences: false)
        let ipv6 = host.contains(":")
        guard host.utf8.count <= 253, ipv6 || (labels.count >= 2 && labels.allSatisfy({
            !$0.isEmpty && $0.utf8.count <= 63 && $0.first != "-" && $0.last != "-" &&
                $0.allSatisfy { $0.isLetter || $0.isNumber || $0 == "-" }
        })) else { return nil }
        let ip = ipv6 || (labels.count == 4 && labels.allSatisfy { UInt8($0) != nil })
        if !explicit && !ip {
            guard let suffix = labels.last, suffix.count >= 2 && suffix.contains(where: { $0.isLetter }) else { return nil }
        }
        if ip { flags.insert(.numericHost) }
        if parts.user != nil || authority.contains("@") { flags.insert(.userinfo) }
        if authority.contains("%") { flags.insert(.obfuscated) }
        if parts.scheme == "http" { flags.insert(.insecure) }
        if shorteners.contains(host) { flags.insert(.shortened) }
        let decoded = (parts.host ?? host).lowercased()
        if labels.contains(where: { $0.hasPrefix("xn--") }) || !decoded.utf8.allSatisfy({ $0 < 128 }) ||
            !authority.utf8.allSatisfy({ $0 < 128 }) { flags.insert(.international) }

        let link = Link(host: host, indicators: flags)
        let pieces = decoded.split { $0 == "." || $0 == "-" }
        for piece in pieces {
            let skeleton = String(piece.map { substitutions[$0] ?? $0 })
            if brands[skeleton] != nil && !link.belongs(to: skeleton) {
                flags.insert(skeleton == String(piece) ? .misleadingHost : .lookalike)
            } else if skeleton.count >= 5 && skeleton.count <= 20 {
                for brand in brands.keys where brand.count >= 5 && !link.belongs(to: brand) {
                    if oneEdit(skeleton, brand) { flags.insert(.lookalike); break }
                }
            }
        }
        return Link(host: host, indicators: flags)
    }

    // Bounded, linear comparison of a single DNS label and a known name.
    private static func oneEdit(_ lhs: String, _ rhs: String) -> Bool {
        let a = Array(lhs), b = Array(rhs)
        guard abs(a.count - b.count) <= 1, a != b else { return false }
        var i = 0, j = 0, edits = 0
        while i < a.count && j < b.count {
            if a[i] == b[j] { i += 1; j += 1; continue }
            edits += 1
            if edits > 1 { return false }
            if a.count >= b.count { i += 1 }
            if b.count >= a.count { j += 1 }
        }
        return edits + (a.count - i) + (b.count - j) == 1
    }
}
