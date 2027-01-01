#if Command
    internal import Path
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax
    internal import Lint_Rule_Structure

    extension Lint.Rule {
        public static let `comment in source` = Lint.Rule.`comment in source`(fork: false)

        public static let `comment in source in fork` = Lint.Rule.`comment in source`(fork: true)

        private static func `comment in source`(fork: Swift::Bool) -> Lint.Rule {
            Lint.Rule(
                .`comment in source`(fork: fork),
                default: .error,
                repair: { source in
                    guard structureCommentInSourceIsJudged(source.address) else { return .unchanged }
                    let original = source.tree.description
                    let contents = StructureCommentInSourceRewriter(
                        ceiling: structureCommentInSourceIsCounted(source.address),
                        verify: structureCommentInSourceIsTest(source.address),
                        header: fork || structureCommentInSourceIsGenerated(source.address),
                        upstream: fork
                    )
                    .rewrite(Syntax(source.tree)).description
                    return contents == original
                        ? .unchanged
                        : .edits([.rewrite(path: source.path, contents: contents)])
                },
                sites: { source in
                    guard structureCommentInSourceIsJudged(source.address) else { return [] }
                    let visitor = `Structure Comment In Source Visitor`(
                        ceiling: structureCommentInSourceIsCounted(source.address),
                        verify: structureCommentInSourceIsTest(source.address),
                        header: fork || structureCommentInSourceIsGenerated(source.address),
                        upstream: fork
                    )
                    return visitor.matches(in: source.tree)
                }
            )
        }
    }

    private func structureCommentInSourceIsJudged(_ file: Path::Path) -> Swift::Bool {
        let path = file.portable
        return path.hasPrefix("Sources/") || path.contains("/Sources/") || path.hasPrefix("Tests/") || path.contains("/Tests/")
    }

    internal struct `Structure Comment In Source Visitor` {
        let ceiling: Swift::Bool
        let verify: Swift::Bool
        let header: Swift::Bool
        let upstream: Swift::Bool

        init(ceiling: Swift::Bool, verify: Swift::Bool, header: Swift::Bool = false, upstream: Swift::Bool = false) {
            self.ceiling = ceiling
            self.verify = verify
            self.header = header
            self.upstream = upstream
        }
    }

    internal let structureCommentInSourceMarkers: [Swift::String] = [
        "SAFETY:", "TRACKING:", "WHEN TO REMOVE:", "REMOVE-WHEN:", "UNFROZEN:", "SOURCE:",
    ]

    internal let structureCommentInSourceDirectivePrefixes: [Swift::String] = [
        "// swift-linter:", "// swift-format-ignore", "// swiftlint:",
    ]

    internal func structureCommentInSourceIsDirective(_ text: Swift::String) -> Swift::Bool {
        structureCommentInSourceDirectivePrefixes.contains { text.hasPrefix($0) }
    }

    internal let structureCommentInSourceVerifyKinds: [Swift::String] = [
        "expected-error", "expected-warning", "expected-note", "expected-remark",
    ]

    internal func structureCommentInSourceIsVerify(_ text: Swift::String) -> Swift::Bool {
        guard text.hasPrefix("//"), !text.hasPrefix("///") else { return false }
        let body = text.dropFirst(2).drop { $0 == " " || $0 == "\t" }
        return structureCommentInSourceVerifyKinds.contains { kind in
            guard body.hasPrefix(kind) else { return false }
            guard let next = body.dropFirst(kind.count).first else { return false }
            return next == " " || next == "@" || next == "{" || next.isNumber
        }
    }

    internal func structureCommentInSourceIsGenerated(_ file: Path::Path) -> Swift::Bool {
        let path = file.portable
        return path.hasPrefix("Generated/") || path.contains("/Generated/")
    }

    internal func structureCommentInSourceIsTest(_ file: Path::Path) -> Swift::Bool {
        let path = file.portable
        return path.hasPrefix("Tests/") || path.contains("/Tests/")
    }

    internal let structureCommentInSourceCeilingMarker: Swift::String = "CEILING:"

    internal func structureCommentInSourceIsMarker(_ text: Swift::String, ceiling: Swift::Bool) -> Swift::Bool {
        let body = text.dropFirst(2).drop { $0 == " " || $0 == "\t" }
        if ceiling, body.hasPrefix(structureCommentInSourceCeilingMarker) { return true }
        return structureCommentInSourceMarkers.contains { body.hasPrefix($0) }
    }

    internal func structureCommentInSourceIsCounted(_ file: Path::Path) -> Swift::Bool {
        let path = file.portable
        return path.hasPrefix("Tests/Allocations/") || path.contains("/Tests/Allocations/")
    }

    internal func structureCommentInSourceStartsCountedTest(_ token: TokenSyntax) -> Swift::Bool {
        var current = token.parent
        while let node = current {
            if let function = node.as(FunctionDeclSyntax.self) {
                return function.firstToken(viewMode: .sourceAccurate)?.id == token.id
                    && function.attributes.contains { element in
                        element.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "Test"
                    }
            }
            guard node.firstToken(viewMode: .sourceAccurate)?.id == token.id else { return false }
            current = node.parent
        }
        return false
    }

    internal func structureCommentInSourceCeiling(_ trivia: Trivia) -> Trivia {
        var pieces: [TriviaPiece] = []
        var opened = false
        for piece in trivia {
            guard case .docLineComment(let text) = piece else {
                pieces.append(piece)
                continue
            }
            let body = text.dropFirst(3).drop { $0 == " " }
            pieces.append(.lineComment(opened ? "//   \(body)" : "// \(structureCommentInSourceCeilingMarker) \(body)"))
            opened = true
        }
        return Trivia(pieces: pieces)
    }

    internal func structureCommentInSourceAdmittedIndices(
        _ trivia: Trivia,
        invariant: Swift::Bool = false,
        ceiling: Swift::Bool = false
    ) -> Swift::Set<Swift::Int> {
        let pieces = Array(trivia)
        var admitted: Swift::Set<Swift::Int> = invariant ? structureCommentInSourceInvariantBlock(pieces) : []
        for (index, piece) in pieces.enumerated() {
            switch piece {
            case .lineComment(let text):
                if structureCommentInSourceIsMarker(text, ceiling: ceiling) {
                    admitted.insert(index)
                    continue
                }
                guard let previous = Lint.Rule.Comment.line(pieces, before: index), pieces.indices.contains(previous),
                    case .lineComment(let prior) = pieces[previous]
                else { continue }
                if text.hasPrefix("// REASON:"), prior.hasPrefix("// swift-linter:disable:") {
                    admitted.insert(index)
                } else if admitted.contains(previous), !structureCommentInSourceIsDirective(text) {
                    admitted.insert(index)
                }

            default:
                continue
            }
        }
        return admitted
    }

    internal func structureCommentInSourceIsRemovable(_ piece: TriviaPiece, verify: Swift::Bool) -> Swift::Bool {
        switch piece {
        case .lineComment(let text):
            !structureCommentInSourceIsDirective(text) && !(verify && structureCommentInSourceIsVerify(text))

        case .docLineComment, .blockComment, .docBlockComment: true
        default: false
        }
    }

    private func structureCommentInSourceIsSpaceOrTab(_ piece: TriviaPiece) -> Swift::Bool {
        switch piece {
        case .spaces, .tabs: true
        default: false
        }
    }

    private func structureCommentInSourceIsLineEnd(_ piece: TriviaPiece) -> Swift::Bool {
        switch piece {
        case .newlines(1), .carriageReturnLineFeeds(1): true
        default: false
        }
    }

    internal func structureCommentInSourceOpensUnsafe(_ token: TokenSyntax) -> Swift::Bool {
        var node = Syntax(token)
        while let parent = node.parent, parent.firstToken(viewMode: .sourceAccurate)?.id == token.id {
            node = parent
            let modifiers =
                node.as(VariableDeclSyntax.self)?.modifiers ?? node.as(FunctionDeclSyntax.self)?.modifiers
                ?? node.as(ClassDeclSyntax.self)?.modifiers ?? node.as(StructDeclSyntax.self)?.modifiers
            if let modifiers,
                modifiers.contains(where: { $0.name.tokenKind == .keyword(.nonisolated) && $0.detail?.detail.text == "unsafe" })
            {
                return true
            }
        }
        return false
    }

    internal func structureCommentInSourceInvariantBlock(_ pieces: [TriviaPiece]) -> Swift::Set<Swift::Int> {
        var block: Swift::Set<Swift::Int> = []
        var marked = false
        var above = pieces.enumerated().filter { !structureCommentInSourceIsSpaceOrTab($0.element) }.reversed().makeIterator()
        while let end = above.next(), structureCommentInSourceIsLineEnd(end.element),
            let (index, piece) = above.next(), case .lineComment(let text) = piece
        {
            let body = text.dropFirst(2).drop { $0 == " " || $0 == "\t" }
            if body.hasPrefix("SAFETY:") || body.hasPrefix("WHY:") { marked = true }
            block.insert(index)
        }
        return marked ? block : []
    }

    internal let structureCommentInSourceToolsVersionPrefix: Swift::String = "// swift-linter-tools-version:"

    internal func structureCommentInSourceToolsVersion(_ trivia: Trivia) -> Swift::Set<Swift::Int> {
        guard let piece = trivia.first, case .lineComment(let text) = piece,
            text.hasPrefix(structureCommentInSourceToolsVersionPrefix)
        else { return [] }
        return [0]
    }

    internal let structureCommentInSourceLicenceWords: [Swift::String] = ["copyright", "licence", "license", "spdx-license-identifier"]

    private func structureCommentInSourceIsBlankLine(_ piece: TriviaPiece) -> Swift::Bool {
        switch piece {
        case .newlines(let count), .carriageReturnLineFeeds(let count): count > 1
        default: false
        }
    }

    internal func structureCommentInSourceLicenceHeader(_ trivia: Trivia, upstream: Swift::Bool) -> Swift::Set<Swift::Int> {
        let pieces = Array(trivia)
        let blank =
            upstream
            ? pieces.lastIndex(where: structureCommentInSourceIsBlankLine)
            : pieces.firstIndex(where: structureCommentInSourceIsBlankLine)
        guard let blank else { return [] }
        var block: Swift::Set<Swift::Int> = []
        var licensed = false
        for (index, piece) in pieces[..<blank].enumerated() {
            let text: Swift::String? =
                switch piece {
                case .lineComment(let text), .docLineComment(let text), .blockComment(let text), .docBlockComment(let text): text
                default: nil
                }
            guard let text else { continue }
            block.insert(index)
            let lowered = text.lowercased()
            if structureCommentInSourceLicenceWords.contains(where: { lowered.contains($0) }) { licensed = true }
        }
        return licensed ? block : []
    }

    extension `Structure Comment In Source Visitor` {

        func matches(in tree: some SyntaxProtocol) -> [Lint.Rule.Site] {
            Lint.Syntax.collect(TokenSyntax.self, in: tree).flatMap(records)
        }

        private func records(_ token: TokenSyntax) -> [Lint.Rule.Site] {
            let first = token.previousToken(viewMode: .sourceAccurate) == nil
            return scan(
                token.leadingTrivia,
                from: token.position,
                invariant: structureCommentInSourceOpensUnsafe(token),
                header: header && first,
                first: first
            ) + scan(token.trailingTrivia, from: token.endPositionBeforeTrailingTrivia, invariant: false, header: false, first: false)
        }

        private func scan(
            _ trivia: Trivia,
            from start: AbsolutePosition,
            invariant: Swift::Bool,
            header: Swift::Bool,
            first: Swift::Bool
        ) -> [Lint.Rule.Site] {
            var matches: [Lint.Rule.Site] = []
            var position = start
            let admitted = structureCommentInSourceAdmittedIndices(trivia, invariant: invariant, ceiling: ceiling)
                .union(header ? structureCommentInSourceLicenceHeader(trivia, upstream: upstream) : [])
                .union(first ? structureCommentInSourceToolsVersion(trivia) : [])
            for (index, piece) in trivia.enumerated() {
                defer { position = position.advanced(by: piece.sourceLength.utf8Length) }
                guard !admitted.contains(index) else { continue }
                let text: Swift::String? =
                    switch piece {
                    case .lineComment(let text): text
                    case .docLineComment(let text), .blockComment(let text), .docBlockComment(let text): text
                    default: nil
                    }
                guard let text, !structureCommentInSourceIsDirective(text),
                    !(verify && structureCommentInSourceIsVerify(text))
                else { continue }
                matches.append(Lint.Rule.Site(at: position))
            }
            return matches
        }
    }
#endif
