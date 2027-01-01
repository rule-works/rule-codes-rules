#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `bounded index static capacity` = Lint.Rule(.`bounded index static capacity`) { source in
            idiomBoundedIndexSites(in: source.tree, index: source.index)
        }
    }

    internal func idiomHasValueGenericParameter(_ clause: GenericParameterClauseSyntax?) -> Swift::Bool {
        clause?.parameters.contains { $0.specifier?.tokenKind == .keyword(.let) } == true
    }

    internal func idiomIsRawIntType(_ type: TypeSyntax) -> Swift::Bool {
        if let optional = type.as(OptionalTypeSyntax.self) { return idiomIsRawIntType(optional.wrappedType) }
        if let optional = type.as(ImplicitlyUnwrappedOptionalTypeSyntax.self) { return idiomIsRawIntType(optional.wrappedType) }
        if let attributed = type.as(AttributedTypeSyntax.self) { return idiomIsRawIntType(attributed.baseType) }
        return ["Int", "Swift.Int"].contains(Lint.Scope.Declaration.name(type: type))
    }

    internal func idiomBoundedIndexSites(
        in tree: SourceFileSyntax,
        index: Lint.Source.Index
    ) -> [Lint.Rule.Site] {
        func valueGeneric(_ node: Syntax) -> Swift::Bool {
            if let decl = node.as(ExtensionDeclSyntax.self) {
                let name = decl.extendedType.as(MemberTypeSyntax.self)?.name ?? decl.extendedType.as(IdentifierTypeSyntax.self)?.name
                return name.map { index.valueGenerics.contains($0.text) } == true
            }
            return idiomHasValueGenericParameter(Lint.Scope.Declaration.nominal(node)?.genericParameterClause)
        }
        return Lint.Syntax.collect(SubscriptDeclSyntax.self, in: tree)
            .filter { Lint.Syntax.ancestors(of: $0).contains(where: valueGeneric) }
            .flatMap(\.parameterClause.parameters)
            .filter { idiomIsRawIntType($0.type) }
            .map { Lint.Rule.Site($0.firstName) }
    }
#endif
