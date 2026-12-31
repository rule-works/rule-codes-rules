#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `ad hoc box class` = Lint.Rule(.`ad hoc box class`) { source in
            if source.file.name.id.split(separator: "/", omittingEmptySubsequences: true).dropLast().contains("Tests") {
                return []
            }
            return Lint.Syntax.collect(ClassDeclSyntax.self, in: source.tree, where: namingBoxClassIsFlagged)
                .map { Lint.Rule.Site($0.name) }
        }
    }

    private let namingBoxClassFlaggedNames: Swift::Set<Swift::String> = [
        "Box", "Storage", "Wrap", "Wrapper", "Cell",
    ]

    private func namingBoxClassIsFlagged(_ node: ClassDeclSyntax) -> Swift::Bool {
        let name = node.name.text
        return node.inheritanceClause == nil
            && namingBoxClassFlaggedNames.contains(name.hasPrefix("_") ? Swift::String(name.dropFirst()) : name)
            && !namingBoxClassIsCanonicalCoWBacking(node)
    }

    private func namingBoxClassIsCanonicalCoWBacking(_ node: ClassDeclSyntax) -> Swift::Bool {
        node.modifiers.contains { $0.name.tokenKind == .keyword(.final) }
            && node.attributes.contains { $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "usableFromInline" }
    }
#endif
