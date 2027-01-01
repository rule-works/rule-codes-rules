#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal enum `Shared Box Assignment Finder` {
    }

    extension `Shared Box Assignment Finder` {

        static func found(in root: some SyntaxProtocol) -> Swift::Bool {
            var found = false
            Lint.Syntax.walk(in: root) { node in
                if found { return .skipChildren }
                if let sequence = node.as(SequenceExprSyntax.self),
                    Lint.Syntax.assignments(in: sequence).contains(where: { isSelfMember($0.target) && isSharedCall($0.value) })
                {
                    found = true
                    return .skipChildren
                }
                return .visitChildren
            }
            return found
        }

        private static func isSelfMember(_ expression: ExprSyntax) -> Swift::Bool {
            guard let member = expression.as(MemberAccessExprSyntax.self) else { return false }
            return member.base?.as(DeclReferenceExprSyntax.self)?.baseName.text == "self"
        }

        private static func isSharedCall(_ expression: ExprSyntax) -> Swift::Bool {
            guard let call = expression.as(FunctionCallExprSyntax.self) else { return false }
            return call.calledExpression.as(DeclReferenceExprSyntax.self)?.baseName.text == "Shared"
        }
    }
#endif
