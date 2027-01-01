#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `throwing wrapper init` = Lint.Rule(.`throwing wrapper init`) { source in
            `Structure Throwing Wrapper Init Visitor`().matches(in: source.tree)
        }
    }

    @usableFromInline
    internal let structureThrowingWrapperInitLaxTypeAllowlist: Swift::Set<Swift::String> = [
        "Int", "Int8", "Int16", "Int32", "Int64",
        "UInt", "UInt8", "UInt16", "UInt32", "UInt64",
        "Float", "Float16", "Float32", "Float64", "Float80", "Double",
        "Bool",
        "String", "Substring", "Character",
    ]

    internal struct `Structure Throwing Wrapper Init Visitor` {}

    extension `Structure Throwing Wrapper Init Visitor` {

        func matches(in tree: some SyntaxProtocol) -> [Lint.Rule.Site] {
            Lint.Syntax.collect(InitializerDeclSyntax.self, in: tree).compactMap(match)
        }

        private func match(_ node: InitializerDeclSyntax) -> Lint.Rule.Site? {
            guard node.signature.effectSpecifiers?.throwsClause != nil else {
                return nil
            }
            guard let statements = node.body?.statements, statements.count == 1, let only = statements.first?.item,
                isBaseInitializerTryForward(Syntax(only))
            else { return nil }
            if isInsideExtensionOnLaxType(Syntax(node)) {
                return nil
            }
            return Lint.Rule.Site(node.initKeyword)
        }

        private func isInsideExtensionOnLaxType(_ node: Syntax) -> Swift::Bool {
            var current: Syntax? = node.parent
            while let candidate = current {
                if let ext = candidate.as(ExtensionDeclSyntax.self) {
                    let extended = ext.extendedType
                    guard extended.is(IdentifierTypeSyntax.self) || extended.is(MemberTypeSyntax.self) else { return false }
                    return structureThrowingWrapperInitLaxTypeAllowlist.contains(Lint.Scope.Declaration.leaf(extended))
                }
                if Lint.Scope.Declaration.type(candidate) != nil { return false }
                current = candidate.parent
            }
            return false
        }

        private func extractTryExpr(_ syntax: Syntax) -> TryExprSyntax? {
            if let tryExpr = syntax.as(TryExprSyntax.self) {
                return tryExpr
            }
            if let variableDecl = syntax.as(VariableDeclSyntax.self),
                variableDecl.bindings.count == 1,
                let binding = variableDecl.bindings.first,
                let initializer = binding.initializer,
                let tryExpr = initializer.value.as(TryExprSyntax.self)
            {
                return tryExpr
            }
            return syntax.as(SequenceExprSyntax.self)?.elements.compactMap { $0.as(TryExprSyntax.self) }.first
        }

        private func isBaseInitializerTryForward(_ syntax: Syntax) -> Swift::Bool {
            if let sequence = syntax.as(SequenceExprSyntax.self) {
                let elements = Array(sequence.elements)
                if elements.count == 3, elements[1].is(AssignmentExprSyntax.self) {
                    let sawTry =
                        elements[0].is(TryExprSyntax.self) || elements[2].is(TryExprSyntax.self)
                    guard sawTry else { return false }
                    let rhs = elements[2].as(TryExprSyntax.self)?.expression ?? elements[2]
                    return isConstructorCall(rhs)
                }
            }
            guard let tryExpr = extractTryExpr(syntax) else { return false }
            return isConstructorCall(tryExpr.expression)
        }

        private func isConstructorCall(_ expr: ExprSyntax) -> Swift::Bool {
            var current = expr
            if let tuple = current.as(TupleExprSyntax.self),
                tuple.elements.count == 1,
                let only = tuple.elements.first?.expression
            {
                current = only
            }
            guard let call = current.as(FunctionCallExprSyntax.self) else { return false }
            return calleeIsConstructor(call.calledExpression)
        }

        private func calleeIsConstructor(_ expr: ExprSyntax) -> Swift::Bool {
            if let generic = expr.as(GenericSpecializationExprSyntax.self) {
                return calleeIsConstructor(generic.expression)
            }
            if let member = expr.as(MemberAccessExprSyntax.self) {
                if let base = member.base?.as(DeclReferenceExprSyntax.self),
                    ["self", "Self"].contains(base.baseName.text)
                {
                    return false
                }
                return member.declName.baseName.text == "init"
            }
            if let decl = expr.as(DeclReferenceExprSyntax.self) {
                if decl.baseName.text == "Self" { return false }
                return decl.baseName.text.first?.isUppercase == true
            }
            return false
        }
    }
#endif
