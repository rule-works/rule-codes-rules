#if Command
    internal import Lint
    internal import Lint_Place
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftSyntax

    internal struct `Structure Extension File Naming Collector` {
        var extensions: [ExtensionDeclSyntax] = []
        var declared: [Swift::String] = []
        var others: [Swift::String] = []
        var conformances: [Structure.Named] = []
        var statics: [Structure.Named] = []

        init(_ node: SourceFileSyntax) {
            for item in Lint.Syntax.Conditional.statements(node.statements) {
                guard case .decl(let decl) = item.item else { continue }
                if let extensionDecl = decl.as(ExtensionDeclSyntax.self) {
                    extensions.append(extensionDecl)
                    let owner = structureExtensionFileNamingBaseKey(extensionDecl.extendedType)
                    adopt(extensionDecl.inheritanceClause, by: owner)
                    collect(extensionDecl.memberBlock, of: owner)
                    continue
                }
                if let type = Lint.Scope.Declaration.type(decl) { declare(type, in: nil) }
            }
        }
    }

    internal func structureExtensionFileNamingStaticName(_ decl: DeclSyntax) -> Swift::String? {
        guard let modified = decl.asProtocol((any WithModifiersSyntax).self),
            modified.modifiers.contains(where: { [.keyword(.static), .keyword(.class)].contains($0.name.tokenKind) })
        else { return nil }
        if decl.is(VariableDeclSyntax.self) { return Lint.Scope.Declaration.component(of: Syntax(decl)) }
        if let function = decl.as(FunctionDeclSyntax.self), case .identifier = function.name.tokenKind {
            return Lint.Syntax.Identifier.unescaped(function.name.text)
        }
        return nil
    }

    internal func structureExtensionFileNamingBaseKey(_ type: TypeSyntax) -> Swift::String {
        if type.is(OptionalTypeSyntax.self) { return "Optional" }
        if type.is(ArrayTypeSyntax.self) { return "Array" }
        if type.is(DictionaryTypeSyntax.self) { return "Dictionary" }
        return structureDottedName(of: type) ?? type.trimmedDescription
    }

    extension `Structure Extension File Naming Collector` {

        private mutating func declare(_ type: some DeclGroupSyntax & NamedDeclSyntax, in owner: Swift::String?) {
            let name = Lint.Syntax.Identifier.unescaped(type.name.text)
            let path = owner.map { "\($0).\(name)" } ?? name
            guard structurePrimary(DeclSyntax(type)) != nil else {
                others.append(path)
                return
            }
            declared.append(path)
            adopt(type.inheritanceClause, by: path)
            guard !type.is(ProtocolDeclSyntax.self) else { return }
            collect(type.memberBlock, of: path)
        }

        private mutating func collect(_ block: MemberBlockSyntax, of owner: Swift::String) {
            for member in block.members {
                let decl = member.decl
                if let type = Lint.Scope.Declaration.type(decl) {
                    declare(type, in: owner)
                } else if let alias = decl.as(TypeAliasDeclSyntax.self) {
                    others.append("\(owner).\(Lint.Syntax.Identifier.unescaped(alias.name.text))")
                } else if let name = structureExtensionFileNamingStaticName(decl) {
                    statics.append(Structure.Named(type: owner, name: name))
                }
            }
        }

        private mutating func adopt(_ clause: InheritanceClauseSyntax?, by owner: Swift::String) {
            guard let clause else { return }
            for inherited in clause.inheritedTypes {
                guard let name = structureDottedName(of: inherited.type) else { continue }
                conformances.append(Structure.Named(type: owner, name: Lint.Syntax.Identifier.unescaped(name)))
            }
        }
    }
#endif
