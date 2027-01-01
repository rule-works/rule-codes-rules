#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `performance suite serialized` = Lint.Rule(.`performance suite serialized`) { source in
            `Testing Performance Suite Serialized Visitor`().matches(in: source.tree)
        }
    }

    internal struct `Testing Performance Suite Serialized Visitor` {}

    extension `Testing Performance Suite Serialized Visitor` {

        func matches(in tree: some SyntaxProtocol) -> [Lint.Rule.Site] {
            Lint.Syntax.collect(Syntax.self, in: tree).compactMap { node in
                Lint.Scope.Declaration.nominal(node).flatMap {
                    check(name: $0.name, attributes: $0.attributes, members: $0.memberBlock.members)
                }
            }
        }

        private func mentionsSerialized(_ attribute: AttributeSyntax) -> Swift::Bool {
            guard case .argumentList(let arguments) = attribute.arguments else { return false }
            return arguments.contains { $0.expression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "serialized" }
        }

        private func hasTestFunction(_ members: MemberBlockItemListSyntax) -> Swift::Bool {
            members.contains { $0.decl.as(FunctionDeclSyntax.self).map { testingHasAttribute($0.attributes, named: "Test") } == true }
        }

        private func check(
            name: TokenSyntax,
            attributes: AttributeListSyntax,
            members: MemberBlockItemListSyntax
        ) -> Lint.Rule.Site? {
            guard name.text == "Performance" else { return nil }
            if let attribute = testingAttribute(attributes, named: "Suite") {
                guard !mentionsSerialized(attribute) else { return nil }
            } else {
                guard hasTestFunction(members) else { return nil }
            }
            return Lint.Rule.Site(name)
        }
    }
#endif
