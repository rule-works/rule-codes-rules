#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `unchecked call site` = Lint.Rule(.`unchecked call site`, default: .error, suppression: .next) { source in
            if Lint.Brand.owned(Lint.Brand.vocabulary, in: source) { return [] }
            return Lint.Syntax.collect(LabeledExprSyntax.self, in: source.tree).compactMap { node -> Lint.Rule.Site? in
                guard let label = node.label, label.text == "__unchecked",
                    let call = node.parent?.parent?.as(FunctionCallExprSyntax.self),
                    uncheckedIsConstruction(call.calledExpression),
                    !uncheckedIsOwnConstruction(call: call, at: Syntax(node))
                else { return nil }
                return Lint.Rule.Site(label)
            }
        }
    }

    internal func uncheckedIsConstruction(_ callee: ExprSyntax) -> Swift::Bool {
        if let specialized = callee.as(GenericSpecializationExprSyntax.self) {
            return uncheckedIsConstruction(specialized.expression)
        }
        if let reference = callee.as(DeclReferenceExprSyntax.self) {
            return reference.baseName.text.first?.isUppercase == true
        }
        if let member = callee.as(MemberAccessExprSyntax.self) {
            let name = member.declName.baseName.text
            if name == "init" || name.first?.isUppercase == true { return true }
            guard let base = member.base else { return true }
            return uncheckedIsConstruction(base)
        }
        return true
    }

    internal func uncheckedTypeNameTail(_ written: Swift::String) -> Swift::String {
        written.prefix { $0 != "<" }.split(separator: ".").suffix(1).joined()
    }

    private func uncheckedPlain(_ name: TokenSyntax) -> Swift::String { name.text.filter { $0 != "`" } }

    internal func uncheckedCalleeNames(
        _ owner: Swift::String,
        in callee: ExprSyntax
    ) -> Swift::Bool {
        if let specialized = callee.as(GenericSpecializationExprSyntax.self) {
            return uncheckedCalleeNames(owner, in: specialized.expression)
        }
        if let reference = callee.as(DeclReferenceExprSyntax.self) {
            let name = uncheckedPlain(reference.baseName)
            return name == "Self" || name == owner
        }
        if let member = callee.as(MemberAccessExprSyntax.self) {
            if uncheckedPlain(member.declName.baseName) == owner { return true }
            guard member.declName.baseName.text == "init" else { return false }
            guard let base = member.base else { return true }
            return uncheckedCalleeNames(owner, in: base)
                || base.as(DeclReferenceExprSyntax.self)?.baseName.text == "self"
        }
        return false
    }

    internal func uncheckedIsOwnConstruction(
        call: FunctionCallExprSyntax,
        at node: Syntax
    ) -> Swift::Bool {
        var current: Syntax? = node.parent
        while let candidate = current {
            var owner: Swift::String?
            if let extensionDecl = candidate.as(ExtensionDeclSyntax.self) {
                owner = uncheckedTypeNameTail(extensionDecl.extendedType.trimmedDescription)
            } else if let decl = Lint.Scope.Declaration.nominal(candidate) {
                owner = decl.name.text
            }
            if let owner {
                return uncheckedCalleeNames(Swift::String(owner.filter { $0 != "`" }), in: call.calledExpression)
            }
            current = candidate.parent
        }
        return false
    }
#endif
