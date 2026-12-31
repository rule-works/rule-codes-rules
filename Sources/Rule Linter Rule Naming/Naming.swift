#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal enum Naming {}

    extension Naming {
        internal static func isInsideExtensionPattern(_ node: Syntax) -> Bool {
            var current: Syntax? = node.parent
            while let candidate = current {
                if let typeDecl = Lint.Scope.Declaration.nominal(candidate) { return hasExtensionPattern(typeDecl.attributes) }
                current = candidate.parent
            }
            return false
        }

        internal static func hasExtensionPattern(_ attributes: AttributeListSyntax) -> Bool {
            attributes.contains { attribute in
                attribute.as(AttributeSyntax.self).map { ["resultBuilder", "Suite"].contains($0.attributeName.trimmedDescription) } == true
            }
        }

        internal static func hasAttribute(
            _ attributes: AttributeListSyntax,
            named name: Swift::String
        ) -> Swift::Bool {
            attributes.contains { attribute in
                let written = attribute.as(AttributeSyntax.self)?.attributeName.trimmedDescription
                return written == name || written?.hasSuffix(".\(name)") == true
            }
        }

        internal static func isTestScaffolding(_ node: Syntax, attributes: AttributeListSyntax) -> Bool {
            if hasAttribute(attributes, named: "Test") || hasAttribute(attributes, named: "Suite") {
                return true
            }
            var current: Syntax? = node.parent
            while let candidate = current {
                if let decl = Lint.Scope.Declaration.nominal(candidate), hasAttribute(decl.attributes, named: "Suite") { return true }
                if let leaf = candidate.as(ExtensionDeclSyntax.self).flatMap({ Lint.Syntax.leaf(of: $0.extendedType) }),
                    suiteTypeNames(in: candidate.root).contains(leaf)
                {
                    return true
                }
                current = candidate.parent
            }
            return false
        }

        private static func suiteTypeNames(in root: Syntax) -> Swift::Set<Swift::String> {
            var names: Swift::Set<Swift::String> = []
            func collect(_ node: Syntax) {
                if let decl = Lint.Scope.Declaration.nominal(node), hasAttribute(decl.attributes, named: "Suite") { names.insert(decl.name.text) }
                for child in node.children(viewMode: .sourceAccurate) { collect(child) }
            }
            collect(root)
            return names
        }

        internal static func isInsideConformingContext(_ node: Syntax) -> Bool {
            var current: Syntax? = node.parent
            while let candidate = current {
                if let decl = Lint.Scope.Declaration.implementation(candidate) { return decl.inheritanceClause != nil }
                current = candidate.parent
            }
            return false
        }

        internal static func conformances(_ node: Syntax) -> [Swift::String] {
            var current: Syntax? = node.parent
            while let candidate = current {
                if let ext = candidate.as(ExtensionDeclSyntax.self) {
                    let leaves = Visitor.inheritanceLeaves(ext.inheritanceClause)
                    return leaves.isEmpty ? Self.fileScopeConformances(for: ext.extendedType.trimmedDescription, origin: node) : leaves
                }
                if let typeDecl = Lint.Scope.Declaration.nominal(candidate) { return Visitor.inheritanceLeaves(typeDecl.inheritanceClause) }
                if let protocolDecl = candidate.as(ProtocolDeclSyntax.self) {
                    return [protocolDecl.name.text]
                }
                current = candidate.parent
            }
            return []
        }

        fileprivate static func fileScopeConformances(
            for carrier: Swift::String,
            origin: Syntax
        ) -> [Swift::String] {
            var collected: [Swift::String] = []
            if let file = origin.root.as(SourceFileSyntax.self) {
                for statement in file.statements {
                    guard let decl = statement.item.as(DeclSyntax.self) else { continue }
                    Self.collectConformances(from: decl, carrier: carrier, currentPrefix: "", into: &collected)
                }
            }
            return collected
        }

        fileprivate static func collectConformances(
            from decl: DeclSyntax,
            carrier: Swift::String,
            currentPrefix: Swift::String,
            into collected: inout [Swift::String]
        ) {
            guard let type = Lint.Scope.Declaration.implementation(decl) else { return }
            let fullPath = currentPrefix + Lint.Scope.Declaration.written(type)
            if fullPath == carrier {
                collected.append(contentsOf: Visitor.inheritanceLeaves(type.inheritanceClause))
            }
            for member in type.memberBlock.members {
                Self.collectConformances(from: member.decl, carrier: carrier, currentPrefix: fullPath + ".", into: &collected)
            }
        }

        internal static func isProtocolSentinel(_ name: Swift::String) -> Swift::Bool {
            return name == "Protocol" || name == "`Protocol`"
        }

        internal static func hasFileprivateOrPrivate(_ modifiers: DeclModifierListSyntax) -> Bool {
            modifiers.contains { [.keyword(.fileprivate), .keyword(.private)].contains($0.name.tokenKind) }
        }

        internal static func hasFileprivateOrPrivateEffective(
            _ node: Syntax,
            modifiers: DeclModifierListSyntax
        ) -> Bool {
            if hasFileprivateOrPrivate(modifiers) {
                return true
            }
            var current: Syntax? = node.parent
            while let candidate = current {
                if let decl = Lint.Scope.Declaration.implementation(candidate), hasFileprivateOrPrivate(decl.modifiers) { return true }
                if let ext = candidate.as(ExtensionDeclSyntax.self), extendsFilePrivateType(ext) { return true }
                current = candidate.parent
            }
            return false
        }

        private static func extendsFilePrivateType(_ ext: ExtensionDeclSyntax) -> Bool {
            guard let root = extendedTypeRootName(ext.extendedType) else { return false }
            return filePrivateTypeNames(in: ext.root).contains(root)
        }

        private static func extendedTypeRootName(_ type: TypeSyntax) -> Swift::String? {
            if let identifier = type.as(IdentifierTypeSyntax.self) {
                return identifier.name.text
            }
            if let member = type.as(MemberTypeSyntax.self) {
                return extendedTypeRootName(member.baseType)
            }
            return nil
        }

        private static func filePrivateTypeNames(in root: Syntax) -> Swift::Set<Swift::String> {
            var names: Swift::Set<Swift::String> = []
            func collect(_ node: Syntax) {
                if let decl = Lint.Scope.Declaration.nominal(node), hasFileprivateOrPrivate(decl.modifiers) { names.insert(decl.name.text) }
                for child in node.children(viewMode: .sourceAccurate) { collect(child) }
            }
            collect(root)
            return names
        }
    }

    internal func namingIsShorthandGetterAccessorBlock(_ node: Syntax) -> Swift::Bool {
        node.as(AccessorBlockSyntax.self)?.accessors.is(CodeBlockItemListSyntax.self) == true
    }

    internal func namingHasStoredInstanceProperty(_ block: MemberBlockSyntax) -> Swift::Bool {
        block.members.compactMap { $0.decl.as(VariableDeclSyntax.self) }.contains { variable in
            !variable.modifiers.contains { $0.name.tokenKind == .keyword(.static) } && variable.bindings.contains { $0.accessorBlock == nil }
        }
    }

    internal func namingIsBare(_ type: TypeSyntax, _ name: Swift::String) -> Swift::Bool {
        var current = type
        while let optional = current.as(OptionalTypeSyntax.self) { current = optional.wrappedType }
        while let optional = current.as(ImplicitlyUnwrappedOptionalTypeSyntax.self) { current = optional.wrappedType }
        while let attributed = current.as(AttributedTypeSyntax.self) { current = attributed.baseType }
        while let tuple = current.as(TupleTypeSyntax.self), tuple.elements.count == 1, let element = tuple.elements.first {
            current = element.type
        }
        if let member = current.as(MemberTypeSyntax.self) {
            return member.name.text == name && member.baseType.as(IdentifierTypeSyntax.self)?.name.text == "Swift"
        }
        return current.as(IdentifierTypeSyntax.self)?.name.text == name
    }

    internal func namingHasEnumCase(_ block: MemberBlockSyntax) -> Swift::Bool {
        block.members.contains { $0.decl.is(EnumCaseDeclSyntax.self) }
    }
#endif
