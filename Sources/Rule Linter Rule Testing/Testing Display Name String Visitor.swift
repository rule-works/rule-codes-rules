#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `test display name string` = Lint.Rule(
            .`test display name string`,
            repair: { source in
                guard let contents = testingDisplayNameStringFixed(source) else { return .unchanged }
                return .edits([.rewrite(path: source.path, contents: contents)])
            },
            sites: { source in
                `Testing Display Name String Visitor`.matches(in: source.tree)
            }
        )
    }

    private let displayNameOperatorCharacters: Set<Character> = [
        "/", "=", "-", "+", "!", "*", "%", "<", ">", "&", "|", "^", "~", ".", "?",
    ]

    internal func testingDisplayNameAttribute(_ attributes: AttributeListSyntax) -> AttributeSyntax? {
        testingAttribute(attributes, named: "Test", "Suite")
    }

    internal func testingDisplayNameLiteral(_ attribute: AttributeSyntax) -> StringLiteralExprSyntax? {
        guard case .argumentList(let arguments) = attribute.arguments else { return nil }
        return arguments.filter { $0.label == nil }.compactMap { $0.expression.as(StringLiteralExprSyntax.self) }.first
    }

    internal func testingDisplayNameContent(_ literal: StringLiteralExprSyntax) -> Swift::String? {
        var content = ""
        for segment in literal.segments {
            guard case .stringSegment(let plain) = segment else { return nil }
            content += plain.content.text
        }
        return content
    }

    internal func testingDisplayNameDuplicatesDeclaration(
        name: TokenSyntax,
        content: Swift::String
    ) -> Swift::Bool {
        let spelled = name.trimmedDescription
        return spelled.hasPrefix("`") && spelled.hasSuffix("`")
            && Swift::String(spelled.dropFirst().dropLast()) == content
    }

    internal func displayNameCanBeRawIdentifier(_ text: Swift::String) -> Swift::Bool {
        text.allSatisfy { $0 == " " || !$0.isWhitespace && $0 != "`" && $0 != "\\" }
            && text.contains { $0 != " " }
            && text.contains { !displayNameOperatorCharacters.contains($0) }
    }

    internal enum `Testing Display Name String Visitor` {}

    extension `Testing Display Name String Visitor` {

        static func matches(in tree: some SyntaxProtocol) -> [Lint.Rule.Site] {
            Lint.Syntax.collect(Syntax.self, in: tree).compactMap { node in
                if let function = node.as(FunctionDeclSyntax.self) {
                    return check(name: function.name, attributes: function.attributes)
                }
                return Lint.Scope.Declaration.nominal(node).flatMap { check(name: $0.name, attributes: $0.attributes) }
            }
        }

        private static func check(name: TokenSyntax, attributes: AttributeListSyntax) -> Lint.Rule.Site? {
            guard let attribute = testingDisplayNameAttribute(attributes),
                let literal = testingDisplayNameLiteral(attribute),
                let content = testingDisplayNameContent(literal), displayNameCanBeRawIdentifier(content)
            else { return nil }
            let isDuplicate = testingDisplayNameDuplicatesDeclaration(name: name, content: content)
            return Lint.Rule.Site(literal, case: isDuplicate ? "duplicate" : "display name")
        }
    }
#endif
