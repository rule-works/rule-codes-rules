#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `bool public parameter` = Lint.Rule(.`bool public parameter`, suppression: .next) { source in
            Lint.Syntax.collect(DeclSyntax.self, in: source.tree)
                .flatMap(namingBoolParameterFlagged)
                .map { Lint.Rule.Site($0.firstName) }
        }
    }

    private func namingBoolParameterIsBoolType(_ type: TypeSyntax) -> Bool {
        namingIsBare(type, "Bool")
    }

    private func namingBoolParameterFlagged(_ declaration: DeclSyntax) -> [FunctionParameterSyntax] {
        if let node = declaration.as(FunctionDeclSyntax.self) {
            guard Lint.Visibility.isDeclared(minimum: .public, in: node.modifiers, orExtensionAround: Syntax(node)) else { return [] }
            if Naming.Build.methods.contains(node.name.text), Naming.isInsideExtensionPattern(Syntax(node)) {
                return []
            }
            let restated = Naming.Restated.labels(of: node)
            return node.signature.parameterClause.parameters.filter {
                namingBoolParameterIsBoolType($0.type) && !restated.contains($0.firstName.text)
            }
        }
        guard let node = declaration.as(InitializerDeclSyntax.self),
            Lint.Visibility.isDeclared(minimum: .public, in: node.modifiers, orExtensionAround: Syntax(node))
        else { return [] }
        let parameters = node.signature.parameterClause.parameters
        if parameters.count == 1,
            parameters.first?.firstName.text == "booleanLiteral",
            namingBoolParameterConformsToBooleanLiteral(Syntax(node))
        {
            return []
        }
        if parameters.count == 1,
            let only = parameters.first,
            only.firstName.tokenKind == .wildcard,
            namingBoolParameterIsBoolType(only.type)
        {
            return []
        }
        return parameters.filter { parameter in
            guard namingBoolParameterIsBoolType(parameter.type) else { return false }
            let internalName = Lint.Syntax.Identifier.unescaped(
                parameter.secondName?.text ?? parameter.firstName.text
            )
            return !namingBoolParameterAssignsSelf(node.body, parameter: internalName)
        }
    }

    private func namingBoolParameterAssignsSelf(
        _ body: CodeBlockSyntax?,
        parameter name: Swift::String
    ) -> Bool {
        body?.statements.contains { item in
            guard let elements = item.item.as(SequenceExprSyntax.self)?.elements, elements.count == 3,
                let target = elements.first, let value = elements.last
            else { return false }
            return elements.dropFirst().first?.is(AssignmentExprSyntax.self) == true
                && namingBoolParameterIsSelfMember(target, named: name) && namingBoolParameterIsReference(value, named: name)
        } == true
    }

    private func namingBoolParameterIsSelfMember(_ expr: ExprSyntax, named name: Swift::String) -> Bool {
        let member = expr.as(MemberAccessExprSyntax.self)
        return member?.base?.as(DeclReferenceExprSyntax.self)?.baseName.text == "self"
            && member.map { Lint.Syntax.Identifier.unescaped($0.declName.baseName.text) } == name
    }

    private func namingBoolParameterIsReference(_ expr: ExprSyntax, named name: Swift::String) -> Bool {
        expr.as(DeclReferenceExprSyntax.self).map { Lint.Syntax.Identifier.unescaped($0.baseName.text) } == name
    }

    private func namingBoolParameterConformsToBooleanLiteral(_ node: Syntax) -> Bool {
        var current = node.parent
        while let candidate = current {
            guard let declaration = Lint.Scope.Declaration.implementation(candidate) else {
                current = candidate.parent
                continue
            }
            guard let clause = declaration.inheritanceClause else { return false }
            return clause.inheritedTypes.contains { inherited in
                var type = inherited.type
                while let attributed = type.as(AttributedTypeSyntax.self) { type = attributed.baseType }
                if let identifier = type.as(IdentifierTypeSyntax.self) {
                    return identifier.name.text == "ExpressibleByBooleanLiteral"
                }
                if let member = type.as(MemberTypeSyntax.self) {
                    return member.name.text == "ExpressibleByBooleanLiteral"
                        && member.baseType.as(IdentifierTypeSyntax.self)?.name.text == "Swift"
                }
                return false
            }
        }
        return false
    }
#endif
