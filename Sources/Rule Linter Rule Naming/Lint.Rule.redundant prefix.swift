#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `redundant prefix` = Lint.Rule(.`redundant prefix`) { source in
            namingRedundantPrefixNames(in: source.tree).map { Lint.Rule.Site($0) }
        }
    }

    private func namingRedundantPrefixScopeName(_ node: Syntax) -> Swift::String? {
        if let extensionDecl = node.as(ExtensionDeclSyntax.self) {
            return Lint.Syntax.leaf(of: extensionDecl.extendedType)
        }
        return namingRedundantPrefixDeclName(node)?.text
    }

    private func namingRedundantPrefixDeclName(_ node: Syntax) -> TokenSyntax? {
        Lint.Scope.Declaration.type(node)?.name
    }

    private func namingRedundantPrefixNames(in tree: SourceFileSyntax) -> [TokenSyntax] {
        var names: [TokenSyntax] = []
        Lint.Syntax.walk(in: tree) { node in
            if let token = namingRedundantPrefixDeclName(node), let enclosing = namingRedundantPrefixEnclosing(node),
                token.text.hasPrefix(enclosing), token.text.dropFirst(enclosing.count).first?.isUppercase == true
            {
                names.append(token)
            }
            return .visitChildren
        }
        return names
    }

    private func namingRedundantPrefixEnclosing(_ node: Syntax) -> Swift::String? {
        var current = node.parent
        while let candidate = current {
            if let name = namingRedundantPrefixScopeName(candidate) { return name }
            current = candidate.parent
        }
        return nil
    }
#endif
