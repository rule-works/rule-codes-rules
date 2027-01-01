#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `benchmark timed required` = Lint.Rule(.`benchmark timed required`) { source in
            `Testing Benchmark Timed Required Visitor`().matches(in: source.tree)
        }
    }

    internal func testingBenchmarkAttributeMentionsTimed(_ attribute: AttributeSyntax) -> Swift::Bool {
        guard case .argumentList(let arguments) = attribute.arguments else { return false }
        return arguments.contains { argument in
            let callee = argument.expression.as(FunctionCallExprSyntax.self)?.calledExpression
            return callee?.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "timed"
        }
    }

    internal struct `Testing Benchmark Timed Required Visitor` {}

    extension `Testing Benchmark Timed Required Visitor` {

        func matches(in tree: some SyntaxProtocol) -> [Lint.Rule.Site] {
            Lint.Syntax.collect(FunctionDeclSyntax.self, in: tree).compactMap(match)
        }

        private func performanceSuites(around node: Syntax) -> [Trivia] {
            var suites: [Trivia] = []
            var current = node.parent
            while let candidate = current {
                if let declaration = candidate.as(StructDeclSyntax.self), declaration.name.text == "Performance" {
                    suites.append(declaration.leadingTrivia)
                } else if let declaration = candidate.as(ExtensionDeclSyntax.self),
                    let last = declaration.extendedType.trimmedDescription.split(separator: ".").last,
                    Swift::String(last) == "Performance"
                {
                    suites.append(declaration.leadingTrivia)
                }
                current = candidate.parent
            }
            return suites
        }

        private func citesVariant(_ trivia: Trivia) -> Swift::Bool {
            trivia.contains { $0.isComment && "\($0)".contains("[BENCH-003]") }
        }

        private func match(_ node: FunctionDeclSyntax) -> Lint.Rule.Site? {
            let suites = performanceSuites(around: Syntax(node))
            guard !suites.isEmpty, !(suites + [node.leadingTrivia]).contains(where: citesVariant),
                let attribute = testingAttribute(node.attributes, named: "Test"), !testingBenchmarkAttributeMentionsTimed(attribute)
            else { return nil }
            return Lint.Rule.Site(node.name)
        }
    }
#endif
