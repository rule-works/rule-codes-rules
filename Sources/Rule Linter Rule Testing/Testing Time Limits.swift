#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal struct `Testing Time Limits` {
        private(set) var changes: [(old: AttributeSyntax, new: AttributeSyntax)] = []
        private(set) var writesHang = false
        private(set) var kept: [(argument: LabeledExprSyntax, reason: Swift::String)] = []
        private(set) var replaced: [LabeledExprSyntax] = []

        init(in tree: some SyntaxProtocol, watched: Swift::Bool = false) {
            let attributes = Self.attributes(in: tree)
            let limited = Swift::Set(
                attributes.filter { $0.isSuite && Self.hangsAfterwards($0.attribute) }.map(\.context)
            )
            for found in attributes {
                let enclosing = found.isSuite ? Swift::Array(found.context.dropLast()) : found.context
                rewrite(found.attribute, covered: watched || testingPrefixes(enclosing).contains(where: limited.contains))
            }
        }
    }

    extension `Testing Time Limits` {
        private static let minutes = 10

        func rewritten(_ tree: SourceFileSyntax) -> Swift::String {
            var bytes = Swift::Array(tree.description.utf8)
            for change in changes.sorted(by: { $0.old.position > $1.old.position }) {
                let range = change.old.position.utf8Offset..<change.old.endPosition.utf8Offset
                bytes.replaceSubrange(range, with: change.new.description.utf8)
            }
            return Swift::String(decoding: bytes, as: Swift::UTF8.self)
        }

        private mutating func rewrite(_ node: AttributeSyntax, covered: Swift::Bool) {
            guard case .argumentList(let arguments) = node.arguments else { return }
            var hangs = covered || arguments.contains { Self.names($0, "hang") }
            var left: [LabeledExprSyntax] = []
            var changed = false
            for argument in arguments {
                guard Self.names(argument, "timeLimit"), !Self.cannotGo(argument, of: node) else {
                    left.append(argument)
                    continue
                }
                if hangs {
                    changed = true
                    replaced.append(argument)
                } else if let reason = Self.reason(toKeep: argument.expression) {
                    kept.append((argument, reason))
                    left.append(argument)
                } else {
                    hangs = true
                    changed = true
                    writesHang = true
                    replaced.append(argument)
                    var argument = argument
                    argument.expression = ExprSyntax(
                        MemberAccessExprSyntax(declName: DeclReferenceExprSyntax(baseName: .identifier("hang")))
                            .with(\.leadingTrivia, argument.expression.leadingTrivia)
                            .with(\.trailingTrivia, argument.expression.trailingTrivia)
                    )
                    left.append(argument)
                }
            }
            guard changed else { return }
            changes.append((node, Self.attribute(node, with: left, from: arguments)))
        }

        private static func attribute(
            _ node: AttributeSyntax,
            with left: [LabeledExprSyntax],
            from arguments: LabeledExprListSyntax
        ) -> AttributeSyntax {
            guard var first = left.first else {
                return node.with(\.leftParen, nil)
                    .with(\.arguments, nil)
                    .with(\.rightParen, nil)
                    .with(\.trailingTrivia, node.trailingTrivia)
            }
            var left = left
            if let original = arguments.first {
                first.leadingTrivia = original.leadingTrivia
                left[0] = first
            }
            if let original = arguments.last, original.trailingComma == nil, var last = left.popLast() {
                last.trailingComma = nil
                last.trailingTrivia = original.trailingTrivia
                left.append(last)
            }
            return node.with(\.arguments, .argumentList(LabeledExprListSyntax(left)))
        }

        private static func hangsAfterwards(_ attribute: AttributeSyntax) -> Swift::Bool {
            guard case .argumentList(let arguments) = attribute.arguments else { return false }
            return arguments.contains { argument in
                names(argument, "hang") || (names(argument, "timeLimit") && reason(toKeep: argument.expression) == nil)
            }
        }

        static func cannotGo(_ argument: LabeledExprSyntax, of attribute: AttributeSyntax) -> Swift::Bool {
            let stays = names(argument, "serialized") || (names(argument, "timeLimit") && (length(argument.expression) ?? 0) > minutes)
            return stays
                && `Testing Unchecked Test Visitor`.traits(of: attribute).contains { name, arguments in
                    name == "bug" && arguments.map { `Testing Unchecked Test Visitor`.linksIssue($0.trimmedDescription) } == true
                }
        }

        private static func length(_ expression: ExprSyntax) -> Swift::Int? {
            guard let limit = `Testing Run Trait`.trait(expression)?.call?.arguments.first?.expression,
                let duration = limit.as(FunctionCallExprSyntax.self),
                duration.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "minutes",
                let written = duration.arguments.first?.expression.as(IntegerLiteralExprSyntax.self)
            else { return nil }
            return Swift::Int(written.literal.text.filter { $0 != "_" })
        }

        private static func reason(toKeep expression: ExprSyntax) -> Swift::String? {
            guard let length = length(expression) else { return "its length is not written there as a number of minutes" }
            return length > minutes ? "it is longer than the \(minutes) minutes of `.hang`" : nil
        }

        private static func names(_ argument: LabeledExprSyntax, _ trait: Swift::String) -> Swift::Bool {
            argument.label == nil && `Testing Run Trait`.trait(argument.expression)?.name == trait
        }

        private static func attributes(
            in tree: some SyntaxProtocol
        ) -> [(attribute: AttributeSyntax, context: [Swift::String], isSuite: Swift::Bool)] {
            var found: [(attribute: AttributeSyntax, context: [Swift::String], isSuite: Swift::Bool)] = []
            Lint.Syntax.walk(in: tree) { node in
                guard let attribute = node.as(AttributeSyntax.self),
                    ["Test", "Suite", "Testing.Test", "Testing.Suite"].contains(attribute.attributeName.trimmedDescription),
                    let declaration = attribute.parent?.parent
                else { return .visitChildren }
                let isSuite = attribute.attributeName.trimmedDescription.hasSuffix("Suite")
                found.append((attribute, `Testing Untimed Test Visitor`.context(of: declaration, including: isSuite), isSuite))
                return .skipChildren
            }
            return found
        }
    }
#endif
