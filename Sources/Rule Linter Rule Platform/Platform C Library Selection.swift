#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import Fleet
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftSyntax
    internal import Package

    internal struct `Platform C Library Selection` {
        internal let node: IfConfigDeclSyntax
        internal let branch: IfConfigClauseSyntax
        internal let module: Swift::String
        internal let imports: Swift::Bool
    }

    extension `Platform C Library Selection` {
        internal static let modules: Swift::Set<Swift::String> = ["Darwin", "Glibc", "Musl", "Bionic", "Android"]

        internal static func found(in tree: SourceFileSyntax) -> [Self] {
            Lint.Syntax.collect(IfConfigDeclSyntax.self, in: tree).compactMap(Self.init(_:))
        }

        private init?(_ node: IfConfigDeclSyntax) {
            var branches: [(module: Swift::String, clause: IfConfigClauseSyntax, tokens: [Swift::String])] = []
            for clause in node.clauses {
                guard let condition = clause.condition else {
                    guard Self.refuses(clause) else { return nil }
                    continue
                }
                guard let module = Self.module(of: condition) else { return nil }
                branches.append((module, clause, Self.tokens(of: clause, module: module)))
            }
            guard branches.count > 1, let first = branches.first,
                branches.allSatisfy({ $0.tokens == first.tokens })
            else { return nil }

            let items = first.clause.elements?.as(CodeBlockItemListSyntax.self)?.map(\.item) ?? []
            let imported = items.compactMap { $0.as(ImportDeclSyntax.self) }
            guard !imported.contains(where: Self.exports) else { return nil }
            let imports = imported.count == 1 && items.count == 1
            guard imports || Self.whole(Swift::Set(branches.map(\.module)), around: node) else { return nil }
            self.init(node: node, branch: first.clause, module: first.module, imports: imports)
        }
    }

    extension `Platform C Library Selection` {
        private static func module(of condition: ExprSyntax) -> Swift::String? {
            guard let call = condition.as(FunctionCallExprSyntax.self),
                call.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text == "canImport",
                call.arguments.count == 1,
                let module = call.arguments.first?.expression.as(DeclReferenceExprSyntax.self)?.baseName.text,
                modules.contains(module)
            else { return nil }
            return module
        }

        private static func tokens(of clause: IfConfigClauseSyntax, module: Swift::String) -> [Swift::String] {
            written(in: clause).map { $0.text == module ? "" : $0.text }
        }

        private static func written(in clause: IfConfigClauseSyntax) -> [TokenSyntax] {
            [clause.elements].compactMap { $0 }.flatMap { Swift::Array($0.tokens(viewMode: .sourceAccurate)) }
        }

        private static func refuses(_ clause: IfConfigClauseSyntax) -> Swift::Bool {
            guard case .statements(let items)? = clause.elements, items.count == 1,
                let macro = items.first?.item.as(MacroExpansionExprSyntax.self)?.macroName.text
            else { return false }
            return macro == "error"
        }

        private static func exports(_ declaration: ImportDeclSyntax) -> Swift::Bool {
            declaration.attributes.contains { attribute in
                attribute.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "_exported"
            }
        }

        private static func whole(_ modules: Swift::Set<Swift::String>, around node: IfConfigDeclSyntax) -> Swift::Bool {
            guard modules.isSuperset(of: ["Glibc", "Musl"]) else { return false }
            if modules.contains("Darwin") { return true }
            var current = node.parent
            while let candidate = current {
                if let condition = candidate.as(IfConfigClauseSyntax.self)?.condition, platformSystem(of: condition) == "Linux" {
                    return true
                }
                current = candidate.parent
            }
            return false
        }
    }

    extension `Platform C Library Selection` {
        internal static let suffix = " C Library"

        internal static func library(of source: borrowing Lint.Source.Parsed) -> Swift::String? {
            let sources = ManifestPackageSources.of(source)
            return Path::Path(checking: ManifestPackageSources.relative(source)).flatMap { path in
                sources.flatMap { library(at: path, in: $0.graph) }
            }
        }

        internal static func library(at path: Path::Path, in graph: Package.Manifest.Declaration) -> Swift::String? {
            for edge in [graph.target(at: path)].compactMap({ $0 }).flatMap(\.edges) {
                let name =
                    switch edge.reference {
                    case .target(let name): name
                    case .product(let name, package: _): name
                    }
                if name.hasSuffix(suffix) { return Package::Package.Module(of: name).name }
            }
            return nil
        }

        internal static func repaired(_ tree: SourceFileSyntax, library: Swift::String) -> Swift::String? {
            let selections = found(in: tree).sorted { $0.node.position < $1.node.position }
            var imported = Lint.Syntax.collect(ImportDeclSyntax.self, in: tree).contains { $0.path.trimmedDescription == library }
            guard !selections.isEmpty, imported || selections.contains(where: \.imports) else { return nil }

            var edits: [(start: Swift::Int, end: Swift::Int, text: Swift::String)] = []
            for selection in selections {
                let start = selection.node.positionAfterSkippingLeadingTrivia.utf8Offset
                let end = selection.node.endPositionBeforeTrailingTrivia.utf8Offset
                if let last = edits.last, start < last.end { continue }
                let text = selection.imports && imported ? "" : selection.text(library: library)
                imported = imported || selection.imports
                edits.append((start, end, text))
            }
            let bytes = Swift::Array(tree.description.utf8.enumerated())
            var written: [Swift::UInt8] = []
            var read = 0
            for edit in edits {
                written += bytes.filter { $0.offset >= read && $0.offset < edit.start }.map(\.element)
                written += Swift::Array(edit.text.utf8)
                read = edit.end
            }
            written += bytes.filter { $0.offset >= read }.map(\.element)
            return Swift::String(decoding: written, as: Swift::UTF8.self)
        }

        private func text(library: Swift::String) -> Swift::String {
            var text = ""
            for token in Self.written(in: branch) {
                text += token.leadingTrivia.description + (token.text == module ? library : token.text) + token.trailingTrivia.description
            }
            return Swift::String(text.drop { $0.isWhitespace })
        }
    }
#endif
