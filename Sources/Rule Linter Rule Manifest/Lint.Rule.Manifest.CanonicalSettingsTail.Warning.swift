#if Command
    internal func manifestSettingsWarningIssueNamed(_ comment: Swift::Substring) -> Swift::Bool {
        ["rule-codes/toolchain-issues#", "rule-codes/toolchain-issues/issues/"].contains { name in
            comment.split(separator: name, omittingEmptySubsequences: false).dropFirst().contains { $0.first?.isNumber == true }
        }
    }

    internal func manifestSettingsWarningCondition(_ condition: Swift::Substring) -> Swift::Bool {
        let condition = condition.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        func quoted(_ text: Swift::Substring) -> Swift::Bool {
            text.count > 2 && text.first == "\"" && text.last == "\"" && !text.dropFirst().dropLast().contains("\"")
        }
        if condition.hasPrefix("["), condition.hasSuffix("].contains(target.name)") {
            let names = condition.dropFirst().dropLast("].contains(target.name)".count)
                .split(separator: ",")
                .map { $0.drop(while: \.isWhitespace) }
            return !names.isEmpty && names.allSatisfy(quoted)
        }
        return condition.split(separator: "||", omittingEmptySubsequences: false).allSatisfy { term in
            let term = Swift::String(term).split(whereSeparator: \.isWhitespace).joined(separator: " ")
            let prefix = "target.name == "
            return term.hasPrefix(prefix) && quoted(term.dropFirst(prefix.count))
        }
    }

    internal func manifestSettingsWarningBody(_ body: Swift::Substring) -> Swift::Bool {
        let text = Swift::String(body.filter { !$0.isWhitespace })
        let opening = "target.swiftSettings=(target.swiftSettings??[])+[.treatWarning(\""
        guard text.hasPrefix(opening) else { return false }
        let rest = text.dropFirst(opening.count)
        let group = rest.prefix { $0 != "\"" }
        let closing = rest.dropFirst(group.count)
        return !group.isEmpty && group.allSatisfy { $0.isLetter || $0.isNumber }
            && (closing == "\",as:.warning)]" || closing == "\",as:.warning),]")
    }

    internal func manifestSettingsAfterWarningBlock(_ text: Swift::Substring) -> Swift::Substring? {
        var rest = text.drop(while: \.isWhitespace)
        var comment = ""
        while rest.hasPrefix("//") {
            let line = rest.prefix { !$0.isNewline }
            comment += line + "\n"
            rest = rest.dropFirst(line.count).dropFirst().drop { $0 == " " || $0 == "\t" }
        }
        let prefix = manifestCanonicalSettingsTailHead + " where "
        guard manifestSettingsWarningIssueNamed(comment[...]), rest.hasPrefix(prefix),
            let loop = Manifest.Loop(rest),
            manifestSettingsWarningCondition(loop.head.dropFirst(prefix.count)),
            manifestSettingsWarningBody(loop.body)
        else { return nil }
        return loop.rest
    }

    internal func manifestSettingsWarningBlocksOnly(_ text: Swift::Substring) -> Swift::Bool {
        var rest = text
        while !rest.allSatisfy(\.isWhitespace) {
            guard let after = manifestSettingsAfterWarningBlock(rest) else { return false }
            rest = after
        }
        return true
    }

    internal func manifestSettingsWithoutWarningBlocks(_ tail: Swift::String) -> Swift::String {
        var kept = ""
        var rest = tail[...]
        while let loop = Manifest.Loop(rest) {
            kept += loop.text
            if manifestSettingsWarningBlocksOnly(loop.rest) { return kept + "\n" }
            rest = loop.rest
        }
        return tail
    }
#endif
