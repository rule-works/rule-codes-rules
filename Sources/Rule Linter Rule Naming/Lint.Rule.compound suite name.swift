#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `compound suite name` = Lint.Rule(
            .`compound suite name`,
            repair: { source in namingCompoundSuiteRepair(source) },
            sites: { source in
                let file = source.path.portable.split(separator: "/").last?.dropLast(".swift".count).filter { $0 != "`" }
                return Lint.Syntax.collect(DeclSyntax.self, in: source.tree).compactMap { declaration in
                    guard let name = compoundSuiteUnlawfulName(declaration) else { return nil }
                    let isMember = declaration.parent?.is(MemberBlockItemSyntax.self) == true
                    if !isMember, file?.hasSuffix(" Tests") == true, Lint.Syntax.Identifier.unescaped(name.text) == file { return nil }
                    return Lint.Rule.Site(name)
                }
            }
        )
    }

    private func compoundSuiteHasSuiteAttribute(_ attributes: AttributeListSyntax) -> Swift::Bool {
        attributes.contains { $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "Suite" }
    }

    private let compoundSuiteCategories: Swift::Set<Swift::String> = [
        "Unit", "Edge Case", "Integration", "Performance",
    ]

    private func compoundSuiteIsConcatenated(_ name: TokenSyntax) -> Swift::Bool {
        let unescaped = Lint.Syntax.Identifier.unescaped(name.text)
        return unescaped.hasSuffix("Tests") && !unescaped.hasSuffix(" Tests")
    }

    private func compoundSuiteIsSingleWordFallback(_ name: TokenSyntax) -> Swift::Bool {
        let unescaped = Lint.Syntax.Identifier.unescaped(name.text)
        guard name.text.hasPrefix("`"), unescaped.hasSuffix(" Tests") else { return false }
        let word = unescaped.dropLast(" Tests".count)
        return word.first?.isUppercase == true && !word.contains(" ")
    }

    private func compoundSuiteIsTestNamespace(_ container: Syntax) -> Swift::Bool {
        if let extensionDecl = container.as(ExtensionDeclSyntax.self) {
            let name = Lint.Syntax.leaf(of: extensionDecl.extendedType).map(Lint.Syntax.Identifier.unescaped)
            return name == "Test" || name?.hasSuffix(" Tests") == true
        }
        let name = container.as(EnumDeclSyntax.self)?.name ?? container.as(StructDeclSyntax.self)?.name
        return name.map { Lint.Syntax.Identifier.unescaped($0.text) } == "Test"
    }

    private func compoundSuiteIsLawful(_ node: Syntax, name: TokenSyntax) -> Swift::Bool {
        guard node.parent?.is(MemberBlockItemSyntax.self) == true,
            let container = node.parent?.parent?.parent?.parent
        else {
            return compoundSuiteIsSingleWordFallback(name)
        }
        let isCategory = compoundSuiteCategories.contains(Lint.Syntax.Identifier.unescaped(name.text))
        if isCategory, compoundSuiteIsTestNamespace(container) { return true }
        if !container.is(ExtensionDeclSyntax.self),
            let group = container.asProtocol((any DeclGroupSyntax).self),
            compoundSuiteHasSuiteAttribute(group.attributes)
        {
            return isCategory
        }
        if let extensionDecl = container.as(ExtensionDeclSyntax.self) {
            if isCategory { return extensionDecl.extendedType.is(MemberTypeSyntax.self) }
            return !compoundSuiteIsConcatenated(name)
        }
        guard Lint.Scope.Declaration.nominal(container) != nil else { return false }
        return !isCategory && !compoundSuiteIsConcatenated(name)
    }

    private func compoundSuiteUnlawfulName(_ declaration: DeclSyntax) -> TokenSyntax? {
        let suite = Lint.Scope.Declaration.nominal(declaration)
        guard let suite, compoundSuiteHasSuiteAttribute(suite.attributes),
            !compoundSuiteIsLawful(Syntax(declaration), name: suite.name)
        else { return nil }
        return suite.name
    }
#endif
