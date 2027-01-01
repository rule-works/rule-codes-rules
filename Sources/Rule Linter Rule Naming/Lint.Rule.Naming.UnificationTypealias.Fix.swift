#if Command
    internal import File_System
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftParser
    internal import SwiftSyntax

    internal func namingUnificationTypealiasRepair(_ source: borrowing Lint.Source.Parsed) -> Lint.Rule.Repair.Proposal {
        let visitor = `Naming Unification Typealias Visitor`(index: source.index)
        var aliases: [(name: Swift::String, canonical: TypeSyntax)] = []
        for statement in source.tree.statements {
            guard let alias = statement.item.as(TypeAliasDeclSyntax.self), alias.genericParameterClause == nil,
                `Naming Unification Typealias Visitor`.isInternalFileScope(alias), visitor.reports(alias)
            else { continue }
            aliases.append((Lint.Syntax.Identifier.unescaped(alias.name.text), alias.initializer.value.trimmed))
        }
        guard !aliases.isEmpty, let files = namingTargetFiles(of: source) else { return .unchanged }

        let names = Swift::Set(aliases.map(\.name))
        for file in files {
            let declared = namingDeclaredNames(in: file.tree)
            for name in names where declared.filter({ $0 == name }).count > (file.path == source.path ? 1 : 0) {
                return .unchanged
            }
        }

        var edits: [Lint.Rule.Repair.Edit<Path::Path, Swift::String>] = []
        for file in files {
            let rewriter = NamingUnificationTypealiasRewriter(aliases: aliases, removing: file.path == source.path)
            let rewritten = rewriter.visit(file.tree)
            guard !rewriter.refused else { return .unchanged }
            guard rewriter.changed else { continue }
            edits.append(.rewrite(path: file.path, contents: rewritten.description))
        }
        return .edits(edits)
    }

    private func namingDeclaredNames(in tree: SourceFileSyntax) -> [Swift::String] {
        var names: [Swift::String] = []
        Lint.Syntax.walk(in: tree) { node in
            let name: TokenSyntax? =
                Lint.Scope.Declaration.type(node)?.name
                ?? node.as(TypeAliasDeclSyntax.self)?.name
                ?? node.as(AssociatedTypeDeclSyntax.self)?.name
                ?? node.as(GenericParameterSyntax.self)?.name
            if let name { names.append(Lint.Syntax.Identifier.unescaped(name.text)) }
            return .visitChildren
        }
        return names
    }

    private final class NamingUnificationTypealiasRewriter: SyntaxRewriter {
        let aliases: [Swift::String: TypeSyntax]
        let removing: Swift::Bool
        var changed: Swift::Bool = false
        var refused: Swift::Bool = false

        init(aliases: [(name: Swift::String, canonical: TypeSyntax)], removing: Swift::Bool) {
            self.aliases = aliases.reduce(into: [:]) { canonical, alias in canonical[alias.name] = alias.canonical }
            self.removing = removing
            super.init(viewMode: .sourceAccurate)
        }

        override func visit(_ node: CodeBlockItemListSyntax) -> CodeBlockItemListSyntax {
            let visited = super.visit(node)
            guard removing, node.parent?.is(SourceFileSyntax.self) == true else { return visited }
            let kept = visited.filter { item in
                guard let alias = item.item.as(TypeAliasDeclSyntax.self) else { return true }
                return aliases[Lint.Syntax.Identifier.unescaped(alias.name.text)] == nil
            }
            changed = true
            var items = Swift::Array(kept)
            if let first = visited.first, let head = items.first, first.id != head.id {
                items[0] = head.with(\.leadingTrivia, first.leadingTrivia)
            }
            return CodeBlockItemListSyntax(items)
        }

        override func visit(_ node: TypeAliasDeclSyntax) -> DeclSyntax {
            guard aliases[Lint.Syntax.Identifier.unescaped(node.name.text)] == nil else { return DeclSyntax(node) }
            return super.visit(node)
        }

        override func visit(_ node: IdentifierTypeSyntax) -> TypeSyntax {
            guard node.genericArgumentClause == nil,
                let canonical = aliases[Lint.Syntax.Identifier.unescaped(node.name.text)]
            else { return super.visit(node) }
            changed = true
            return canonical.with(\.leadingTrivia, node.leadingTrivia).with(\.trailingTrivia, node.trailingTrivia)
        }

        override func visit(_ node: DeclReferenceExprSyntax) -> ExprSyntax {
            guard let canonical = aliases[Lint.Syntax.Identifier.unescaped(node.baseName.text)],
                node.parent?.as(MemberAccessExprSyntax.self)?.declName.id != node.id
            else { return super.visit(node) }
            let parsed = Parser.parse(source: canonical.description)
            guard node.argumentNames == nil, let item = parsed.statements.first, case .expr(let expression) = item.item, parsed.statements.count == 1
            else {
                refused = true
                return super.visit(node)
            }
            changed = true
            return expression.trimmed.with(\.leadingTrivia, node.leadingTrivia).with(\.trailingTrivia, node.trailingTrivia)
        }
    }

    internal func namingTargetFiles(
        of source: borrowing Lint.Source.Parsed
    ) -> [(path: Path::Path, tree: SourceFileSyntax)]? {
        let own = source.path
        let module = own.portable.split(separator: "/").prefix(2)
        guard module.count == 2, let root = Lint.Rule.Scope.File.root(of: source),
            let directory = Path::Path(checking: root + "/" + module.joined(separator: "/")).map({ File.Directory($0) })
        else { return nil }
        let others = Lint.Rule.Scope.File.sources(under: directory).sorted()
            .map { $0.dropFirst(root.count + 1).split(whereSeparator: { "/\\".contains($0) }).joined(separator: "/") }
            .filter { $0 != own.portable }
        let read = others.compactMap { relative in
            Path::Path(checking: relative).flatMap { path in
                Lint.Rule.Scope.File.text(at: root + "/" + relative).map { (path: path, tree: Parser.parse(source: $0)) }
            }
        }
        guard read.count == others.count, !read.contains(where: \.tree.hasError) else { return nil }
        return [(own, source.tree)] + read
    }
#endif
