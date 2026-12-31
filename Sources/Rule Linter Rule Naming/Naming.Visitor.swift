#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    extension Naming {
        internal enum Visitor {}
    }

    extension Naming.Visitor {
        internal static func isFamily(_ name: Swift::String) -> Swift::Bool {
            name.hasPrefix("Syntax") && ["Visitor", "AnyVisitor", "Rewriter"].contains(Swift::String(name.dropFirst(6)))
        }

        internal static func extends(_ clause: InheritanceClauseSyntax?) -> Swift::Bool {
            clause?.inheritedTypes.contains { Lint.Syntax.leaf(of: $0.type).map(isFamily) == true } == true
        }

        internal static func inheritanceLeaves(_ clause: InheritanceClauseSyntax?) -> [Swift::String] {
            clause?.inheritedTypes.compactMap { inherited in
                Lint.Syntax.leaf(of: inherited.type.as(AttributedTypeSyntax.self)?.baseType ?? inherited.type)
            } ?? []
        }
    }
#endif
