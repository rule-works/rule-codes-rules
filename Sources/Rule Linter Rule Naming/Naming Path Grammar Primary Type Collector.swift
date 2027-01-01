#if Command
    import Lint
    import Lint_Place
    internal import SwiftSyntax

    internal struct `Naming Path Grammar Primary Type Collector` {
        let paths: Swift::Set<Swift::String>

        init(in tree: SourceFileSyntax) {
            let declarations = Lint.Syntax.Conditional.statements(tree.statements).compactMap { $0.item.as(DeclSyntax.self) }
            paths = Swift::Set(
                declarations.flatMap { declaration in
                    guard let extended = declaration.as(ExtensionDeclSyntax.self) else { return Self.names(of: declaration) }
                    let base = Self.unescaped(extended.extendedType.trimmedDescription)
                    return extended.memberBlock.members.flatMap { Self.names(of: $0.decl) }.map { "\(base).\($0)" }
                }
            )
        }
    }

    extension `Naming Path Grammar Primary Type Collector` {
        private static func unescaped(_ name: Swift::String) -> Swift::String { name.filter { $0 != "`" } }

        private static func names(of declaration: DeclSyntax) -> [Swift::String] {
            if let type = declaration.as(ClassDeclSyntax.self), Naming.Visitor.extends(type.inheritanceClause) { return [] }
            return Lint.Scope.Declaration.type(declaration).map { [unescaped($0.name.text)] } ?? []
        }
    }
#endif
