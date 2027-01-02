#if Command
    internal import Lint
    internal import Lint_Place
    internal import SwiftSyntax

    extension Conversion {
        internal struct Found {
            let conversion: Conversion
            let node: ExprSyntax
            let operands: [Swift::String: Syntax]
            let call: Swift::String
        }
    }

    extension Conversion.Found {
        internal static func dropsComment(_ found: Self) -> Swift::Bool {
            let node = found.node
            let kept = found.operands.values.map { $0.positionAfterSkippingLeadingTrivia..<$0.endPositionBeforeTrailingTrivia }
            let start = node.positionAfterSkippingLeadingTrivia
            let end = node.endPositionBeforeTrailingTrivia
            func drops(_ trivia: Trivia, at position: AbsolutePosition) -> Swift::Bool {
                trivia.contains(where: \.isComment) && start <= position && position < end && !kept.contains { $0.contains(position) }
            }
            return node.tokens(viewMode: .sourceAccurate).contains { token in
                drops(token.leadingTrivia, at: token.position) || drops(token.trailingTrivia, at: token.endPositionBeforeTrailingTrivia)
            }
        }
    }
#endif
