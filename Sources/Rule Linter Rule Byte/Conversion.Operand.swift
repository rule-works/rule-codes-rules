#if Command
    internal import Lint
    internal import Lint_Place
    internal import SwiftSyntax

    extension Conversion {
        internal enum Operand: Sendable {
            case value
            case spelled([Swift::String])
            case function([Function])
        }
    }

    extension Conversion.Operand {
        internal static func takes(_ operand: Self, _ node: ExprSyntax) -> Swift::Bool {
            switch operand {
            case .value:
                return !chainsOptional(node)

            case .spelled(let names):
                let text = Conversion.canonical(node)
                return names.contains { name in
                    let parts = name.split(separator: "*", maxSplits: 1, omittingEmptySubsequences: false)
                    guard parts.count == 2 else { return text == name }
                    return text.count >= name.count && text.hasPrefix(parts[0]) && text.hasSuffix(parts[1])
                }

            case .function(let functions):
                return functions.contains { Conversion.Function.isWritten($0, by: node) }
            }
        }

        private static func chainsOptional(_ node: ExprSyntax) -> Swift::Bool {
            if node.is(OptionalChainingExprSyntax.self) { return true }
            let base =
                node.as(MemberAccessExprSyntax.self)?.base ?? node.as(FunctionCallExprSyntax.self)?.calledExpression
                ?? node.as(SubscriptCallExprSyntax.self)?.calledExpression
            return base.map(chainsOptional) == true
        }
    }
#endif
