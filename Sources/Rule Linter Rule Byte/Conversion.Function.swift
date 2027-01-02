#if Command
    internal import Lint
    internal import Lint_Place
    internal import SwiftSyntax

    extension Conversion {
        internal enum Function: Sendable {
            case initializer(Swift::String, label: Swift::String?)
            case property(Swift::String)
        }
    }

    extension Conversion.Function {
        internal static func isWritten(_ function: Self, by node: ExprSyntax) -> Swift::Bool {
            if let closure = node.as(ClosureExprSyntax.self) {
                guard let (parameter, body) = parts(of: closure) else { return false }
                return isWritten(function, by: body, of: parameter)
            }
            switch function {
            case .initializer(let type, let label):
                guard let member = node.as(MemberAccessExprSyntax.self), member.declName.baseName.text == "init",
                    member.base?.trimmedDescription == type, let names = member.declName.argumentNames?.arguments, names.count == 1
                else { return false }
                return names.first?.name.text == label ?? "_"

            case .property(let name):
                guard let path = node.as(KeyPathExprSyntax.self), path.components.count == 1,
                    case .property(let property)? = path.components.first?.component
                else { return false }
                return property.declName.trimmedDescription == name
            }
        }

        private static func isWritten(_ function: Self, by body: ExprSyntax, of parameter: Swift::String) -> Swift::Bool {
            switch function {
            case .initializer(let type, let label):
                guard let call = body.as(FunctionCallExprSyntax.self), call.trailingClosure == nil, call.arguments.count == 1,
                    let argument = call.arguments.first, Conversion.callee(of: call).trimmedDescription == type
                else { return false }
                return argument.label?.text == label && reads(argument.expression, parameter)

            case .property(let name):
                guard let member = body.as(MemberAccessExprSyntax.self), let base = member.base else { return false }
                return member.declName.trimmedDescription == name && reads(base, parameter)
            }
        }

        private static func reads(_ node: ExprSyntax, _ parameter: Swift::String) -> Swift::Bool {
            node.as(DeclReferenceExprSyntax.self)?.baseName.text == parameter
        }

        private static func parts(of closure: ClosureExprSyntax) -> (parameter: Swift::String, body: ExprSyntax)? {
            guard closure.statements.count == 1, let item = closure.statements.first?.item,
                let body = item.as(ExprSyntax.self) ?? item.as(ReturnStmtSyntax.self)?.expression
            else { return nil }
            guard let signature = closure.signature else { return ("$0", body) }
            guard signature.capture == nil else { return nil }
            switch signature.parameterClause {
            case .simpleInput(let names)?:
                guard names.count == 1, let name = names.first?.name.text else { return nil }
                return (name, body)

            case .parameterClause(let clause)?:
                guard clause.parameters.count == 1, let parameter = clause.parameters.first else { return nil }
                return ((parameter.secondName ?? parameter.firstName).text, body)

            case nil:
                return ("$0", body)
            }
        }
    }
#endif
