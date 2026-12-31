#if Command
    internal import SwiftSyntax

    internal final class TestingTimeLimitRewriter: SyntaxRewriter {
        var changed: Swift::Bool = false

        override func visit(_ node: AttributeSyntax) -> AttributeSyntax {
            guard ["Test", "Suite", "Testing.Test", "Testing.Suite"].contains(node.attributeName.trimmedDescription),
                case .argumentList(let arguments) = node.arguments
            else { return node }
            var hangs = arguments.contains { Self.names($0, "hang") }
            var kept: [LabeledExprSyntax] = []
            var replaced = false
            for argument in arguments {
                guard Self.names(argument, "timeLimit") else {
                    kept.append(argument)
                    continue
                }
                replaced = true
                guard !hangs else { continue }
                hangs = true
                var argument = argument
                argument.expression = ExprSyntax(
                    MemberAccessExprSyntax(declName: DeclReferenceExprSyntax(baseName: .identifier("hang")))
                        .with(\.leadingTrivia, argument.expression.leadingTrivia)
                        .with(\.trailingTrivia, argument.expression.trailingTrivia)
                )
                kept.append(argument)
            }
            guard replaced else { return node }
            changed = true
            if let original = arguments.first, var first = kept.first {
                first.leadingTrivia = original.leadingTrivia
                kept = [first] + kept.dropFirst()
            }
            if let original = arguments.last, original.trailingComma == nil, var last = kept.popLast() {
                last.trailingComma = nil
                last.trailingTrivia = original.trailingTrivia
                kept.append(last)
            }
            return node.with(\.arguments, .argumentList(LabeledExprListSyntax(kept)))
        }

        private static func names(_ argument: LabeledExprSyntax, _ trait: Swift::String) -> Swift::Bool {
            argument.label == nil && `Testing Run Trait`.trait(argument.expression)?.name == trait
        }
    }
#endif
