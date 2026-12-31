#if Command
    internal import Lint
    internal import Rule_Definitions

    internal let manifestCanonicalSettingsTailFork: Swift::String = canonicalSettingsTailInFork

    internal let manifestCanonicalSettingsTailUpstreamConditions: Swift::Set<Swift::String> = [
        "target.type == .test",
        "[.test].contains(target.type)",
        "[.macro, .test].contains(target.type)",
        "[.test, .macro].contains(target.type)",
    ]

    internal func manifestSettingsLoops(_ tail: Swift::String) -> (own: Swift::String, upstream: Swift::String?)? {
        guard let loop = Manifest.Loop(tail[...]) else { return nil }
        let rest = loop.rest.drop(while: \.isWhitespace)
        return (loop.text + "\n", rest.isEmpty ? nil : Swift::String(rest))
    }

    internal func manifestUpstreamTestLoopHolds(_ text: Swift::String) -> Swift::Bool {
        let prefix = manifestCanonicalSettingsTailHead + " where "
        guard text.hasPrefix(prefix), let loop = Manifest.Loop(text[...]),
            loop.rest.allSatisfy(\.isWhitespace)
        else { return false }
        let condition = loop.head.dropFirst(prefix.count).split(whereSeparator: \.isWhitespace).joined(separator: " ")
        guard manifestCanonicalSettingsTailUpstreamConditions.contains(condition) else { return false }
        let body = Swift::String(loop.body.filter { !$0.isWhitespace })
        let assignment = "target.swiftSettings=(target.swiftSettings??[])+["
        return body.hasPrefix(assignment) && body.hasSuffix("]")
            && !body.dropFirst(assignment.count).contains("target.")
            && !body.contains(";")
    }

    internal func manifestCanonicalSettingsTailHolds(_ tail: Swift::String?, fork: Swift::Bool) -> Swift::Bool {
        let tail = tail.map(manifestSettingsWithoutWarningBlocks)
        guard fork else {
            return tail.map(manifestCanonicalSettingsTailNormalized)
                == manifestCanonicalSettingsTailNormalized(manifestCanonicalSettingsTail)
        }
        guard let tail, let loops = manifestSettingsLoops(tail) else { return false }
        return manifestCanonicalSettingsTailNormalized(loops.own)
            == manifestCanonicalSettingsTailNormalized(manifestCanonicalSettingsTailFork)
            && (loops.upstream.map(manifestUpstreamTestLoopHolds) ?? true)
    }

    internal func manifestCanonicalSettingsTailForkRewrite(_ text: Swift::String) -> Swift::String? {
        guard let (before, tail) = manifestSplitAtSettingsTail(text) else {
            return manifestAppendingSettingsTail(manifestCanonicalSettingsTailFork, to: text)
        }
        guard let loops = manifestSettingsLoops(tail) else { return nil }
        guard let upstream = loops.upstream else { return before + manifestCanonicalSettingsTailFork }
        guard manifestUpstreamTestLoopHolds(upstream) else { return nil }
        return before + manifestCanonicalSettingsTailFork + "\n" + manifestTrimmingEnd(upstream) + "\n"
    }
#endif
