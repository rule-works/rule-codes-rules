#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `macro expansion short name` = Lint.Rule(
            .`macro expansion short name`
        ) { source in
            var sites: [Lint.Rule.Site] = []
            Lint.Syntax.walk(in: source.tree) { node in
                guard let function = node.as(FunctionDeclSyntax.self),
                    let body = namingMacroExpansionShortNameBody(function)
                else { return .visitChildren }
                let finder = `Naming Macro Expansion Short Name Finder`(viewMode: .sourceAccurate)
                finder.walk(body)
                for finding in finder.matches {
                    sites.append(Lint.Rule.Site(finding.literal.openingQuote, case: "short name", ["name": finding.name]))
                }
                return .skipChildren
            }
            return sites
        }
    }

    private func namingMacroExpansionShortNameBody(_ node: FunctionDeclSyntax) -> CodeBlockSyntax? {
        guard node.name.text == "expansion",
            node.modifiers.contains(where: { $0.name.text == "static" || $0.name.text == "class" }),
            namingMacroExpansionShortNameIsMacroImplementation(node)
        else { return nil }
        return node.body
    }

    private let namingMacroExpansionShortNameProtocols: Swift::Set<Swift::String> = [
        "AccessorMacro",
        "BodyMacro",
        "CodeItemMacro",
        "DeclarationMacro",
        "ExpressionMacro",
        "ExtensionMacro",
        "MemberAttributeMacro",
        "MemberMacro",
        "PeerMacro",
        "PreambleMacro",
    ]

    private func namingMacroExpansionShortNameIsMacroImplementation(
        _ node: FunctionDeclSyntax
    ) -> Swift::Bool {
        var current = Syntax(node).parent
        while let candidate = current {
            if let declaration = Lint.Scope.Declaration.implementation(candidate) {
                return namingMacroExpansionShortNameHasMacroConformance(declaration.inheritanceClause)
            }
            current = candidate.parent
        }
        return false
    }

    private func namingMacroExpansionShortNameHasMacroConformance(
        _ clause: InheritanceClauseSyntax?
    ) -> Swift::Bool {
        clause?.inheritedTypes.contains { inherited in
            Lint.Syntax.leaf(of: inherited.type).map(namingMacroExpansionShortNameProtocols.contains) == true
        } == true
    }
#endif
