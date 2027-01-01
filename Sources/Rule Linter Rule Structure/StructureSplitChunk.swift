#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal func structureSingleTypePerFileRepair(
        _ source: borrowing Lint.Source.Parsed
    ) -> Lint.Rule.Repair.Proposal {
        let tree = source.tree
        guard !tree.hasError else { return .unchanged }
        for token in tree.tokens(viewMode: .sourceAccurate) where token.tokenKind == .keyword(.fileprivate) {
            return .unchanged
        }

        var list = tree.statements
        var condition: Swift::String?
        if list.count == 1, let block = list.first?.item.as(IfConfigDeclSyntax.self), block.clauses.count == 1,
            let clause = block.clauses.first, let test = clause.condition,
            case .statements(let inner)? = clause.elements
        {
            list = inner
            condition = "\(clause.poundKeyword.text) \(test.trimmedDescription)"
        }

        var leveled = false
        var plainImports: [Swift::String] = []
        var chunks: [StructureSplitChunk] = []
        for statement in list {
            if statement.item.is(ImportDeclSyntax.self) || structureIsConditionalImport(statement) {
                let commented = statement.leadingTrivia.description.contains("swift-linter:")
                let exported =
                    statement.item.as(ImportDeclSyntax.self)?.attributes.contains {
                        $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "_exported"
                    } == true
                let plain = StructurePlainImportRewriter().rewrite(Syntax(statement))
                if exported || plain.description != statement.description { leveled = true }
                if !exported {
                    plainImports.append(commented ? structureTrimmedLines(plain.description) : plain.trimmedDescription)
                }
                chunks.append(.init(Syntax(statement), nesting: nil, unit: false))
                continue
            }
            guard case .decl(let declaration) = statement.item else {
                chunks.append(.init(Syntax(statement), nesting: nil, unit: false))
                continue
            }
            if declaration.is(IfConfigDeclSyntax.self) {
                guard !structureDeclaresType(Syntax(declaration)) else { return .unchanged }
                chunks.append(.init(Syntax(statement), nesting: nil, unit: false))
                continue
            }
            if let modifiers = declaration.asProtocol((any WithModifiersSyntax).self)?.modifiers,
                modifiers.contains(where: { $0.name.tokenKind == .keyword(.private) })
            {
                return .unchanged
            }
            if let name = structureTypeName(declaration) {
                chunks.append(.init(Syntax(statement), nesting: Lint.Syntax.Identifier.unescaped(name), unit: true))
                continue
            }
            guard let extensionDecl = declaration.as(ExtensionDeclSyntax.self) else {
                chunks.append(.init(Syntax(statement), nesting: nil, unit: false))
                continue
            }
            guard !structureDeclaresConditionalType(extensionDecl.memberBlock) else { return .unchanged }
            let members = Swift::Array(extensionDecl.memberBlock.members)
            let typed = members.compactMap { member -> (member: MemberBlockItemSyntax, name: Swift::String)? in
                guard structureIsFileSignificant(member.decl),
                    let modifiers = member.decl.asProtocol((any WithModifiersSyntax).self)?.modifiers,
                    !modifiers.contains(where: { $0.name.tokenKind == .keyword(.private) }),
                    let name = structureTypeName(member.decl)
                else { return nil }
                return (member, Lint.Syntax.Identifier.unescaped(name))
            }
            guard let base = structureDottedName(of: extensionDecl.extendedType) else {
                guard typed.isEmpty else { return .unchanged }
                chunks.append(.init(Syntax(statement), nesting: nil, unit: false))
                continue
            }
            guard let only = typed.first else {
                chunks.append(.init(Syntax(statement), nesting: base, unit: false))
                continue
            }
            if members.count == 1 {
                chunks.append(.init(Syntax(statement), nesting: "\(base).\(only.name)", unit: true))
                continue
            }
            guard !extensionDecl.memberBlock.members.contains(where: { $0.decl.is(IfConfigDeclSyntax.self) }) else {
                return .unchanged
            }
            var first = true
            func part(_ kept: [MemberBlockItemSyntax]) -> CodeBlockItemSyntax {
                var block = extensionDecl.memberBlock.with(\.members, MemberBlockItemListSyntax(kept))
                block.rightBrace = block.rightBrace.with(\.leadingTrivia, .newline)
                var piece = extensionDecl.with(\.memberBlock, block)
                if !first {
                    piece = piece.with(\.leadingTrivia, .newlines(2))
                    if let inheritance = piece.inheritanceClause {
                        let trailing = inheritance.trailingTrivia
                        piece = piece.with(\.inheritanceClause, nil)
                        piece.extendedType = piece.extendedType.with(\.trailingTrivia, trailing)
                    }
                }
                first = false
                return statement.with(\.item, .decl(DeclSyntax(piece)))
            }
            let named = Swift::Set(typed.map(\.member.id))
            let others = members.filter { !named.contains($0.id) }
            if !others.isEmpty { chunks.append(.init(Syntax(part(others)), nesting: base, unit: false)) }
            for (member, name) in typed {
                chunks.append(.init(Syntax(part([member])), nesting: "\(base).\(name)", unit: true))
            }
        }
        let units = chunks.filter(\.unit).compactMap(\.nesting)
        let names = Swift::Set(units)
        guard names.count == units.count else { return .unchanged }

        let path = source.path.portable
        let filename = structureFileName(of: source.path)
        let basename = Swift::String(filename.dropLast(".swift".count))
        let directory = structureDirectory(of: source.path)
        guard
            let home = units.first(where: { $0 == basename }) ?? units.first(where: { basename.hasSuffix(".\($0)") })
                ?? units.first
        else { return .unchanged }

        var placed = chunks.map { chunk in (chunk: chunk, unit: structureOwner(of: chunk.nesting, among: names) ?? home) }
        if leveled {
            let exposed = Swift::Set(placed.filter(\.chunk.exposed).map(\.unit))
            placed = placed.map { ($0.chunk, exposed.contains($0.unit) ? home : $0.unit) }
        }
        guard placed.contains(where: { $0.unit != home }) else { return .unchanged }

        for outer in placed {
            guard let enclosing = outer.chunk.nesting, outer.chunk.hasPrivate else { continue }
            for inner in placed where inner.unit != outer.unit {
                guard let nested = inner.chunk.nesting, nested.hasPrefix(enclosing + ".") else { continue }
                if outer.chunk.opaque || !outer.chunk.privateNames.isDisjoint(with: inner.chunk.names) {
                    return .unchanged
                }
            }
        }

        var edits: [Lint.Rule.Repair.Edit<Path::Path, Swift::String>] = []
        var taken: Swift::Set<Swift::String> = []
        let header = plainImports.isEmpty ? "" : plainImports.joined(separator: "\n") + "\n\n"
        let held = Swift::Dictionary(grouping: placed, by: \.unit)
        for unit in units where unit != home {
            let text = held[unit, default: []].map(\.chunk.text).joined()
            guard !text.isEmpty else { continue }
            let name = structureBareName(unit)
            let target = directory + name + ".swift"
            guard structurePathNamesFile(name), !name.contains("/"), target != path,
                taken.insert(target.lowercased()).inserted,
                let created = try? Path::Path(validating: target),
                structureNamesakes(of: created, besides: source.path, in: source).isEmpty
            else { return .unchanged }
            var contents = header + structureTrimmedLines(text) + "\n"
            if let condition { contents = condition + "\n" + contents + "#endif\n" }
            edits.append(.create(path: created, contents: contents))
        }
        let tokens = Swift::Array(tree.tokens(viewMode: .sourceAccurate))
        let before = tokens.prefix { $0.position < list.position }.map(\.description).joined()
        let after = tokens.drop { $0.position < list.endPosition }.map(\.description).joined()
        let kept = placed.filter { $0.unit == home }.map(\.chunk.text).joined()
        return .edits(
            [.rewrite(path: source.path, contents: structureTrimmedLines(before + kept + after) + "\n")] + edits
        )
    }

    private func structureOwner(of nesting: Swift::String?, among names: Swift::Set<Swift::String>) -> Swift::String? {
        guard let nesting else { return nil }
        if names.contains(nesting) { return nesting }
        guard let dot = nesting.lastIndex(of: ".") else { return nil }
        return structureOwner(of: Swift::String(nesting[..<dot]), among: names)
    }

    private final class StructurePlainImportRewriter: SyntaxRewriter {
        override func visit(_ node: ImportDeclSyntax) -> DeclSyntax {
            let kept = node.modifiers.filter {
                $0.name.tokenKind != .keyword(.public) && $0.name.tokenKind != .keyword(.package)
            }
            guard kept.count != node.modifiers.count else { return DeclSyntax(node) }
            var plain = node.with(\.modifiers, kept)
            if kept.isEmpty { plain.importKeyword = plain.importKeyword.with(\.leadingTrivia, node.leadingTrivia) }
            return DeclSyntax(plain)
        }
    }

    private struct StructureSplitChunk {
        let text: Swift::String
        let nesting: Swift::String?
        let unit: Swift::Bool
        var names: Swift::Set<Swift::String> = []
        var privateNames: Swift::Set<Swift::String> = []
        var hasPrivate = false
        var opaque = false
        var exposed = false

        init(_ node: Syntax, nesting: Swift::String?, unit: Swift::Bool) {
            self.text = node.description
            self.nesting = nesting
            self.unit = unit
            for token in node.tokens(viewMode: .sourceAccurate) {
                switch token.tokenKind {
                case .keyword(.public), .keyword(.open), .keyword(.package): exposed = true

                case .identifier("usableFromInline"), .identifier("inlinable"), .identifier("_alwaysEmitIntoClient"),
                    .identifier("backDeployed"), .identifier("_spi"):
                    if token.previousToken(viewMode: .sourceAccurate)?.tokenKind == .atSign { exposed = true }

                default: break
                }
                if case .identifier(let name) = token.tokenKind { names.insert(Lint.Syntax.Identifier.unescaped(name)) }
                guard token.tokenKind == .keyword(.private),
                    let modifier = token.parent?.as(DeclModifierSyntax.self),
                    let declaration = modifier.parent?.parent
                else { continue }
                hasPrivate = true
                if let d = declaration.as(FunctionDeclSyntax.self) {
                    privateNames.insert(Lint.Syntax.Identifier.unescaped(d.name.text))
                } else if let d = declaration.as(VariableDeclSyntax.self) {
                    for binding in d.bindings {
                        guard let pattern = binding.pattern.as(IdentifierPatternSyntax.self) else {
                            opaque = true
                            continue
                        }
                        privateNames.insert(Lint.Syntax.Identifier.unescaped(pattern.identifier.text))
                    }
                } else if let d = declaration.as(TypeAliasDeclSyntax.self) {
                    privateNames.insert(Lint.Syntax.Identifier.unescaped(d.name.text))
                } else if let name = declaration.as(DeclSyntax.self).flatMap(structureTypeName) {
                    privateNames.insert(Lint.Syntax.Identifier.unescaped(name))
                } else {
                    opaque = true
                }
            }
        }
    }

    internal func structureTypeName(_ declaration: DeclSyntax) -> Swift::String? {
        Lint.Scope.Declaration.type(declaration)?.name.text
    }

    private func structureIsConditionalImport(_ statement: CodeBlockItemSyntax) -> Swift::Bool {
        guard let conditional = statement.item.as(IfConfigDeclSyntax.self) else { return false }
        let nested = conditional.clauses.compactMap { $0.elements?.as(CodeBlockItemListSyntax.self) }.flatMap { $0 }
        return !nested.isEmpty
            && nested.allSatisfy { $0.item.is(ImportDeclSyntax.self) || structureIsConditionalImport($0) }
    }

    private func structureDeclaresType(_ node: Syntax) -> Swift::Bool {
        Lint.Syntax.contains(
            Syntax.self,
            in: node,
            where: { Lint.Scope.Declaration.type($0) != nil && structureIsFileSignificant($0) }
        )
    }

    private func structureDeclaresConditionalType(_ block: MemberBlockSyntax) -> Swift::Bool {
        block.members.contains { member in
            member.decl.is(IfConfigDeclSyntax.self) && structureDeclaresType(Syntax(member.decl))
        }
    }
#endif
