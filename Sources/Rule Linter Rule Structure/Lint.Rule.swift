#if Command
    internal import Path
    internal import Cardinal
    internal import File_System
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Lint_Rule_Structure
    internal import Fleet
    internal import Rule_Definitions
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `file name nested path` = Lint.Rule(
            .`file name nested path`,
            repair: { source in
                if structureIsEntryPointFile(source) { return .unchanged }
                guard let mismatch = structureFileNameNestedPathMismatch(of: source.path, tree: source.tree) else {
                    return .unchanged
                }
                guard structurePathNamesFile(mismatch.dottedPath) else { return .unchanged }
                return structureRename(source, to: mismatch.dottedPath)
            },
            sites: { source in
                if Manifest.isUpstream(source.index.license) { return [] }
                let path = source.file.name.id
                guard path.hasPrefix("Sources/") || path.contains("/Sources/") else {
                    return []
                }
                for excluded in ["Tests", "Experiments", "Examples"] {
                    if path == excluded
                        || path.hasPrefix("\(excluded)/")
                        || path.contains("/\(excluded)/")
                    {
                        return []
                    }
                }
                if structureIsEntryPointFile(source) { return [] }
                let filename = structureFileName(of: source.address)
                guard let mismatch = structureFileNameNestedPathMismatch(of: source.address, tree: source.tree) else { return [] }
                return [
                    Lint.Rule.Site(
                        at: mismatch.position,
                        case: "mismatch",
                        ["file": Swift::String(filename.dropLast(".swift".count)), "path": mismatch.dottedPath]
                    )
                ]
            }
        )
    }

    internal func structureFileNameNestedPathMismatch(
        of file: Path::Path,
        tree: SourceFileSyntax
    ) -> (dottedPath: Swift::String, position: AbsolutePosition)? {
        let filename = structureFileName(of: file)
        guard filename.hasSuffix(".swift") else { return nil }
        let basename = structureBareName(Swift::String(filename.dropLast(".swift".count)))

        if basename.contains("+") || basename.contains(" where ") { return nil }

        let collector = Collector(tree)

        guard collector.primaryTypes.count == 1, let primary = collector.primaryTypes.first else { return nil }

        let resolvedOwnPath = structureFileNameNestedPathResolve(primary.type)
        var dottedPath =
            primary.extensionPrefix.isEmpty
            ? resolvedOwnPath
            : "\(primary.extensionPrefix).\(resolvedOwnPath)"

        if let protocolDecl = primary.type.as(ProtocolDeclSyntax.self) {
            let protocolName = protocolDecl.name.text
            for extensionDecl in collector.topLevelExtensions {
                guard
                    let carrierPath = structureDottedName(
                        of: extensionDecl.extendedType
                    )
                else { continue }
                for member in extensionDecl.memberBlock.members {
                    guard let alias = member.decl.as(TypeAliasDeclSyntax.self),
                        Lint.Syntax.Identifier.unescaped(alias.name.text) == "Protocol",
                        structureDottedName(of: alias.initializer.value) == protocolName
                    else { continue }
                    dottedPath = "\(carrierPath).Protocol"
                }
            }
        }

        dottedPath = Swift::String(dottedPath.filter { $0 != "`" })
        guard basename != dottedPath, !basename.hasSuffix(".\(dottedPath)"),
            !dottedPath.split(separator: ".").contains(where: { $0.hasPrefix("__") })
        else { return nil }

        let wrappingPosition = primary.wrappingExtension?.position
        let others = collector.topLevelExtensions.filter { $0.position != wrappingPosition }
        if !others.isEmpty {
            let allDiscriminated = others.allSatisfy { extensionDecl in
                extensionDecl.genericWhereClause != nil
                    || extensionDecl.inheritanceClause.map { !$0.inheritedTypes.allSatisfy(structureIsStdlibConformance) } == true
            }
            if allDiscriminated { return nil }
        }

        return (dottedPath, primary.type.name.positionAfterSkippingLeadingTrivia)
    }

    private func structureFileNameNestedPathResolve(_ type: some DeclGroupSyntax & NamedDeclSyntax) -> Swift::String {
        guard let enumDecl = type.as(EnumDeclSyntax.self) else { return type.name.text }
        var nested: [any DeclGroupSyntax & NamedDeclSyntax] = []
        for member in enumDecl.memberBlock.members where !member.decl.is(TypeAliasDeclSyntax.self) {
            guard let type = Lint.Scope.Declaration.type(member.decl) else { return enumDecl.name.text }
            nested.append(type)
        }
        guard nested.count == 1, let only = nested.first else { return enumDecl.name.text }
        return "\(enumDecl.name.text).\(structureFileNameNestedPathResolve(only))"
    }

    internal func structurePrimary(_ decl: DeclSyntax) -> (any DeclGroupSyntax & NamedDeclSyntax)? {
        if structureExtendsVisitorFamily(decl.as(ClassDeclSyntax.self)?.inheritanceClause) { return nil }
        return Lint.Scope.Declaration.type(decl)
    }

    extension Lint.Rule {

        public static let `forbidden license header` = Lint.Rule(
            .`forbidden license header`,
            default: .error,
            repair: { source in
                let text = source.tree.description
                let recognized = Lint.License.Header.recognize(in: text)
                if case .refused(let refusal) = recognized {
                    return .refused(.ambiguousRepair("ambiguous leading license block: \(refusal)"))
                }
                guard case .complete(let header) = recognized, let contents = header.removing(from: text) else { return .unchanged }
                return .edits([.rewrite(path: source.path, contents: contents)])
            },
            sites: { source in
                switch Lint.License.Header.recognize(in: source.tree.description) {
                case .absent:
                    []

                case .complete(let header):
                    [
                        Lint.Rule.Site(
                            at: source.converter.position(ofLine: Swift::Int(clamping: header.start.add.saturating(.one)), column: 1),
                            case: "header"
                        )
                    ]

                case .refused(let refusal):
                    [
                        Lint.Rule.Site(
                            at: source.converter.position(ofLine: 1, column: 1),
                            case: "ambiguous",
                            ["refusal": "\(refusal)"]
                        )
                    ]
                }
            }
        )
    }

    extension Lint.Rule {

        public static let `frozen caseless enum` = Lint.Rule(.`frozen caseless enum`) { source in
            Lint.Syntax.collect(EnumDeclSyntax.self, in: source.tree)
                .filter { !structureHasCase($0.memberBlock.members) }
                .compactMap { declaration in
                    declaration.attributes
                        .compactMap { $0.as(AttributeSyntax.self) }
                        .first { $0.attributeName.trimmedDescription == "frozen" }
                }
                .map { Lint.Rule.Site($0.atSign) }
        }
    }

    private func structureHasCase(_ members: MemberBlockItemListSyntax) -> Swift::Bool {
        members.contains { member in
            if member.decl.is(EnumCaseDeclSyntax.self) { return true }
            guard let condition = member.decl.as(IfConfigDeclSyntax.self) else { return false }
            return condition.clauses.contains { clause in
                clause.elements?.as(MemberBlockItemListSyntax.self).map(structureHasCase) == true
            }
        }
    }

    extension Lint.Rule {

        public static let `suppression reason required` = Lint.Rule(.`suppression reason required`, default: .error) { source in
            reasonless(tree: source.tree, converter: source.converter).map { Lint.Rule.Site(at: $0) }
        }
    }

    private let suppressionReasonRequiredPrefixes = [
        "// swift-linter:disable:next ",
        "// swift-linter:disable:line ",
    ]

    internal func reasonless(
        tree: SourceFileSyntax,
        converter: SourceLocationConverter
    ) -> [AbsolutePosition] {
        var comments: [(text: Swift::String, position: AbsolutePosition, line: Swift::Int)] = []

        for token in tree.tokens(viewMode: .sourceAccurate) {
            suppressionReasonRequiredCollect(
                token.leadingTrivia,
                tokenStartPosition: token.position,
                converter: converter,
                into: &comments
            )
            suppressionReasonRequiredCollect(
                token.trailingTrivia,
                tokenStartPosition: token.endPositionBeforeTrailingTrivia,
                converter: converter,
                into: &comments
            )
        }

        var findings: [AbsolutePosition] = []
        let lines = tree.description.split(separator: "\n", omittingEmptySubsequences: false)

        for comment in comments {
            guard let prefix = suppressionReasonRequiredPrefixes.first(where: comment.text.hasPrefix),
                comment.text.dropFirst(prefix.count).contains(where: { !$0.isWhitespace })
            else { continue }

            let below = comment.line
            guard lines.indices.contains(below) else {
                findings.append(comment.position)
                continue
            }

            let continuation = lines[below].drop(while: { $0 == " " || $0 == "\t" })
            let reasonPrefix = "// REASON:"
            guard continuation.hasPrefix(reasonPrefix),
                continuation.dropFirst(reasonPrefix.count).contains(where: { !$0.isWhitespace })
            else {
                findings.append(comment.position)
                continue
            }
        }
        return findings
    }

    private func suppressionReasonRequiredCollect(
        _ trivia: Trivia,
        tokenStartPosition: AbsolutePosition,
        converter: SourceLocationConverter,
        into comments: inout [(text: Swift::String, position: AbsolutePosition, line: Swift::Int)]
    ) {
        var cursor = tokenStartPosition
        for piece in trivia {
            let position = cursor
            defer { cursor = cursor.advanced(by: piece.sourceLength.utf8Length) }
            guard case .lineComment(let text) = piece else { continue }
            comments.append(
                (text, position, converter.location(for: position).line)
            )
        }
    }

    extension Lint.Rule {
        public static let `windows path name` = Lint.Rule(
            .`windows path name`,
            default: .error
        ) { source in
            let path = source.file.name.id
            guard let refusal = windowsPathNameRefusal(source.address) else { return [] }
            return [
                Lint.Rule.Site(at: AbsolutePosition(utf8Offset: 0), case: "refused", ["path": path, "refusal": "\(refusal)"])
            ]
        }
    }

    internal func windowsPathNameRefusal(_ file: Path::Path) -> Swift::String? {
        let path = file.portable
        let components = path.split(separator: "/", omittingEmptySubsequences: true)
        guard let root = components.firstIndex(where: { $0 == "Sources" || $0 == "Tests" }) else { return nil }
        for component in components[root...] {
            if let refusal = Fleet::Fleet.Repository.Name.refusal(component) { return refusal }
        }
        return nil
    }

    extension Lint.Rule {
        public static let `empty source file` = Lint.Rule(
            .`empty source file`,
            default: .error,
            repair: { source in
                guard structureEmptySourceFileApplies(source.address), structureIsEmptySource(source.tree),
                    structureEmptySourceFileDeletable(source)
                else {
                    return .unchanged
                }
                return .edits([.delete(path: source.path)])
            },
            sites: { source in
                guard structureEmptySourceFileApplies(source.address), structureIsEmptySource(source.tree) else { return [] }
                return [Lint.Rule.Site(at: AbsolutePosition(utf8Offset: 0))]
            }
        )
    }

    internal func structureEmptySourceFileDeletable(_ source: borrowing Lint.Source.Parsed) -> Swift::Bool {
        let own = source.path.portable
        let target = own.split(separator: "/").prefix(2)
        let siblings = source.index.imports.keys.contains { other in
            other.portable != own && other.portable.split(separator: "/").prefix(2).elementsEqual(target)
        }
        guard siblings, let manifest = structureFileText("Package.swift", beside: source) else { return false }
        return !(manifest.contains("sources:") && manifest.contains(structureFileName(of: source.path)))
    }

    internal func structureEmptySourceFileApplies(_ file: Path::Path) -> Swift::Bool {
        let path = file.portable
        return path.hasSuffix(".swift")
            && (path.hasPrefix("Sources/") || path.contains("/Sources/")
                || path.hasPrefix("Tests/") || path.contains("/Tests/"))
    }

    internal func structureIsEmptySource(_ tree: SourceFileSyntax) -> Swift::Bool {
        tree.statements.isEmpty
            && tree.endOfFileToken.leadingTrivia.allSatisfy { piece in
                switch piece {
                case .spaces, .tabs, .newlines, .carriageReturns, .carriageReturnLineFeeds, .formfeeds, .verticalTabs:
                    true

                default:
                    false
                }
            }
    }
#endif
