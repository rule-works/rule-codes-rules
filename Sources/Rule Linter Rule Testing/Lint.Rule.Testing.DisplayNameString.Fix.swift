#if Command
    internal import Lint
    internal import Lint_Place
    internal import SwiftSyntax

    internal func testingDisplayNameStringFixed(
        _ source: borrowing Lint.Source.Parsed
    ) -> Swift::String? {
        let rewriter = TestingDisplayNameStringRewriter()
        let rewritten = rewriter.visit(source.tree)
        guard rewriter.changed else { return nil }
        return rewritten.description
    }

    internal final class TestingDisplayNameStringRewriter: SyntaxRewriter {
        var changed: Swift::Bool = false

        private func fixed(name: TokenSyntax, attributes: AttributeListSyntax) -> AttributeListSyntax {
            AttributeListSyntax(
                attributes.map { element in
                    guard let attribute = element.as(AttributeSyntax.self), let rewritten = fixed(name: name, attribute: attribute)
                    else { return element }
                    changed = true
                    return .attribute(rewritten)
                }
            )
        }

        private func fixed(name: TokenSyntax, attribute: AttributeSyntax) -> AttributeSyntax? {
            guard testingAttribute([.attribute(attribute)], named: "Test", "Suite") != nil,
                case .argumentList(let arguments) = attribute.arguments,
                let argument = arguments.first, argument.label == nil,
                let literal = argument.expression.as(StringLiteralExprSyntax.self),
                let content = testingDisplayNameContent(literal),
                displayNameCanBeRawIdentifier(content),
                testingDisplayNameDuplicatesDeclaration(name: name, content: content)
            else { return nil }
            let remaining = Swift::Array(arguments.dropFirst())
            if remaining.isEmpty { return removingOnlyArgument(argument, from: attribute) }
            return removingLeadingArgument(argument, remaining: remaining, from: attribute)
        }

        private func removingOnlyArgument(
            _ argument: LabeledExprSyntax,
            from attribute: AttributeSyntax
        ) -> AttributeSyntax? {
            guard let leftParen = attribute.leftParen, let rightParen = attribute.rightParen,
                attribute.unexpectedBetweenAttributeNameAndLeftParen == nil,
                attribute.unexpectedBetweenLeftParenAndArguments == nil,
                attribute.unexpectedBetweenArgumentsAndRightParen == nil
            else { return nil }

            let carried =
                testingDisplayNameAuthoredTrivia(leftParen.leadingTrivia)
                + testingDisplayNameAuthoredTrivia(leftParen.trailingTrivia)
                + testingDisplayNameAuthoredTrivia(argument.leadingTrivia)
                + testingDisplayNameAuthoredTrivia(argument.trailingTrivia)
                + testingDisplayNameAuthoredTrivia(rightParen.leadingTrivia)
                + rightParen.trailingTrivia
            let name = attribute.attributeName.with(
                \.trailingTrivia,
                attribute.attributeName.trailingTrivia + carried
            )
            return
                attribute
                .with(\.attributeName, name)
                .with(\.leftParen, nil)
                .with(\.arguments, nil)
                .with(\.rightParen, nil)
        }

        private func removingLeadingArgument(
            _ argument: LabeledExprSyntax,
            remaining: [LabeledExprSyntax],
            from attribute: AttributeSyntax
        ) -> AttributeSyntax {
            let leftParen = attribute.leftParen.map { paren in
                paren.with(
                    \.trailingTrivia,
                    testingDisplayNameAuthoredTrivia(paren.trailingTrivia) + testingDisplayNameAuthoredTrivia(argument.leadingTrivia)
                        + testingDisplayNameLayoutTrivia(argument.trailingTrivia)
                )
            }
            return
                attribute
                .with(\.leftParen, leftParen)
                .with(\.arguments, .argumentList(LabeledExprListSyntax(remaining)))
        }

        override func visit(_ node: FunctionDeclSyntax) -> DeclSyntax {
            super.visit(node.with(\.attributes, fixed(name: node.name, attributes: node.attributes)))
        }

        override func visit(_ node: StructDeclSyntax) -> DeclSyntax {
            super.visit(node.with(\.attributes, fixed(name: node.name, attributes: node.attributes)))
        }

        override func visit(_ node: EnumDeclSyntax) -> DeclSyntax {
            super.visit(node.with(\.attributes, fixed(name: node.name, attributes: node.attributes)))
        }

        override func visit(_ node: ClassDeclSyntax) -> DeclSyntax {
            super.visit(node.with(\.attributes, fixed(name: node.name, attributes: node.attributes)))
        }

        override func visit(_ node: ActorDeclSyntax) -> DeclSyntax {
            super.visit(node.with(\.attributes, fixed(name: node.name, attributes: node.attributes)))
        }
    }

    private func testingDisplayNameAuthoredTrivia(_ trivia: Trivia) -> Trivia {
        trivia.allSatisfy(\.isWhitespace) ? [] : trivia
    }

    private func testingDisplayNameLayoutTrivia(_ trivia: Trivia) -> Trivia {
        trivia.allSatisfy { $0.isWhitespace && !$0.isNewline } ? [] : trivia
    }
#endif
