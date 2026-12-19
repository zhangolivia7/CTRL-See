import Foundation

/// Decides whether copied text looks like a secret that should never be stored.
/// Clipboard history is a privacy risk, so when in doubt we skip the item.
public enum SensitiveFilter {
    private static let secretPatterns: [NSRegularExpression] = {
        let patterns = [
            #"^sk-[A-Za-z0-9_\-]{20,}$"#,                 // OpenAI / Anthropic style keys
            #"^(ghp|gho|ghu|ghs|ghr)_[A-Za-z0-9]{30,}$"#,  // GitHub tokens
            #"^github_pat_[A-Za-z0-9_]{40,}$"#,            // GitHub fine-grained tokens
            #"^AKIA[0-9A-Z]{16}$"#,                        // AWS access key id
            #"^xox[abprs]-[A-Za-z0-9\-]{10,}$"#,           // Slack tokens
            #"^eyJ[A-Za-z0-9_\-]+\.eyJ[A-Za-z0-9_\-]+\.[A-Za-z0-9_\-]*$"#, // JWT
            #"-----BEGIN [A-Z ]*PRIVATE KEY-----"#,        // PEM private keys
        ]
        return patterns.compactMap { try? NSRegularExpression(pattern: $0) }
    }()

    public static func looksSensitive(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let range = NSRange(trimmed.startIndex..., in: trimmed)
        for regex in secretPatterns where regex.firstMatch(in: trimmed, range: range) != nil {
            return true
        }
        return isLikelyCardNumber(trimmed)
    }

    /// Text that might be a password or token but isn't certain enough to block.
    /// These clips are still saved, but they expire quickly (see `ClipHistory.expiry`).
    /// Kept deliberately narrow so ordinary copies never disappear.
    public static func looksBorderline(_ text: String) -> Bool {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (8...128).contains(t.count),
              t.rangeOfCharacter(from: .whitespacesAndNewlines) == nil,
              !t.contains("/"), !t.contains("://"),
              !isUUID(t), !isEmailAddress(t) else { return false }

        let hasLower = t.rangeOfCharacter(from: .lowercaseLetters) != nil
        let hasUpper = t.rangeOfCharacter(from: .uppercaseLetters) != nil
        let hasDigit = t.rangeOfCharacter(from: .decimalDigits) != nil
        let hasSymbol = t.unicodeScalars.contains { !CharacterSet.alphanumerics.contains($0) }

        // Password-shaped: all four character classes in one short token.
        if t.count <= 64, hasLower, hasUpper, hasDigit, hasSymbol { return true }
        // Token-shaped: long, letters and digits mixed, and not word-like.
        return t.count >= 24 && hasDigit && (hasLower || hasUpper) && entropyPerChar(t) >= 3.8
    }

    static func isUUID(_ text: String) -> Bool {
        UUID(uuidString: text) != nil
    }

    static func isEmailAddress(_ text: String) -> Bool {
        guard let at = text.firstIndex(of: "@"), at != text.startIndex else { return false }
        return text[text.index(after: at)...].contains(".")
    }

    /// Shannon entropy in bits per character; random keys score high, words score low.
    static func entropyPerChar(_ text: String) -> Double {
        var counts: [Character: Int] = [:]
        for c in text { counts[c, default: 0] += 1 }
        let n = Double(text.count)
        return counts.values.reduce(0) { $0 - (Double($1) / n) * log2(Double($1) / n) }
    }

    /// 13–19 digits (spaces/dashes allowed) that pass the Luhn checksum.
    static func isLikelyCardNumber(_ text: String) -> Bool {
        let allowed = CharacterSet(charactersIn: "0123456789 -")
        guard text.unicodeScalars.allSatisfy({ allowed.contains($0) }) else { return false }
        let digits = text.compactMap { $0.wholeNumberValue }
        guard (13...19).contains(digits.count) else { return false }

        var sum = 0
        for (index, digit) in digits.reversed().enumerated() {
            if index % 2 == 1 {
                let doubled = digit * 2
                sum += doubled > 9 ? doubled - 9 : doubled
            } else {
                sum += digit
            }
        }
        return sum % 10 == 0
    }
}
