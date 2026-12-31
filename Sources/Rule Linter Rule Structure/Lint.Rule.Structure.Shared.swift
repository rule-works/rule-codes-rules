#if Command
    internal import Path
    internal import Lint
    internal import Lint_Place
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftSyntax

    internal func structureIsProtocolSentinelName(_ name: Swift::String) -> Swift::Bool {
        return name == "Protocol" || name == "`Protocol`"
    }

    internal let structureSyntaxWalkerNames: Swift::Set<Swift::String> = Swift::Set(
        ["Visitor", "AnyVisitor", "Rewriter"].map { "Syntax" + $0 }
    )

    internal func structureIsFileSignificant(_ node: some SyntaxProtocol) -> Swift::Bool {
        var current: Syntax? = Syntax(node).parent
        while let ancestor = current {
            if Lint.Syntax.Scope.opens(ancestor), !ancestor.is(ExtensionDeclSyntax.self) { return false }
            current = ancestor.parent
        }
        return true
    }

    internal func structureDottedName(of type: TypeSyntax) -> Swift::String? {
        if let identifier = type.as(IdentifierTypeSyntax.self) {
            let name = Lint.Syntax.Identifier.unescaped(identifier.name.text)
            return identifier.moduleSelector?.moduleName.text == "Swift" ? "Swift.\(name)" : name
        }
        if let member = type.as(MemberTypeSyntax.self) {
            return structureDottedName(of: member.baseType).map { "\($0).\(Lint.Syntax.Identifier.unescaped(member.name.text))" }
        }
        if let metatype = type.as(MetatypeTypeSyntax.self) {
            return structureDottedName(of: metatype.baseType).map { "\($0).\(metatype.metatypeSpecifier.text)" }
        }
        return nil
    }

    internal func structureExtendsVisitorFamily(_ clause: InheritanceClauseSyntax?) -> Swift::Bool {
        clause?.inheritedTypes.contains { structureSyntaxWalkerNames.contains(Lint.Scope.Declaration.leaf($0.type)) } == true
    }

    internal let structureStdlibProtocolNames: Swift::Set<Swift::String> = [
        "Equatable", "Hashable", "Comparable", "Identifiable",
        "Copyable", "Escapable", "BitwiseCopyable",
        "Sendable", "SendableMetatype",
        "Error", "CustomStringConvertible", "CustomDebugStringConvertible",
        "CustomReflectable", "CustomLeafReflectable", "CustomPlaygroundDisplayConvertible",
        "TextOutputStream", "TextOutputStreamable", "LosslessStringConvertible",
        "CaseIterable", "RawRepresentable", "OptionSet",
        "Encodable", "Decodable", "Codable", "CodingKey",
        "CodingKeyRepresentable",
        "ExpressibleByNilLiteral", "ExpressibleByBooleanLiteral",
        "ExpressibleByIntegerLiteral", "ExpressibleByFloatLiteral",
        "ExpressibleByStringLiteral", "ExpressibleByExtendedGraphemeClusterLiteral",
        "ExpressibleByUnicodeScalarLiteral", "ExpressibleByStringInterpolation",
        "ExpressibleByArrayLiteral", "ExpressibleByDictionaryLiteral",
        "StringInterpolationProtocol",
        "AdditiveArithmetic", "Numeric", "SignedNumeric",
        "BinaryInteger", "FixedWidthInteger", "SignedInteger", "UnsignedInteger",
        "FloatingPoint", "BinaryFloatingPoint", "Strideable",
        "SIMD", "SIMDScalar", "SIMDStorage",
        "Sequence", "IteratorProtocol", "Collection", "BidirectionalCollection",
        "RandomAccessCollection", "MutableCollection", "RangeReplaceableCollection",
        "LazySequenceProtocol", "LazyCollectionProtocol",
        "SetAlgebra", "RangeExpression",
        "StringProtocol", "Unicode.Encoding", "UnicodeCodec",
        "AsyncSequence", "AsyncIteratorProtocol",
        "Actor", "GlobalActor",
        "Executor", "SerialExecutor", "TaskExecutor",
        "AnyObject", "RandomNumberGenerator",
    ]

    internal func structureIsStdlibConformance(_ inherited: InheritedTypeSyntax) -> Swift::Bool {
        structureDottedName(of: inherited.type).map { name in
            structureStdlibProtocolNames.contains(name)
                || name.hasPrefix("Swift.") && structureStdlibProtocolNames.contains(Swift::String(name.dropFirst("Swift.".count)))
        } == true
    }

    internal func structureModuleSpelling(_ type: TypeSyntax) -> Swift::String {
        type.trimmed.tokens(viewMode: .sourceAccurate).map { token in
            guard let selector = token.parent?.as(ModuleSelectorSyntax.self) else { return token.description }
            guard selector.moduleName.text == "Swift" else { return "" }
            return token.id == selector.moduleName.id ? token.text : "."
        }.joined()
    }

    internal func structureDirectory(of file: Path::Path) -> Swift::String {
        let path = file.portable
        guard let slash = path.lastIndex(of: "/") else { return "" }
        return Swift::String(path[...slash])
    }

    internal func structureFileName(of file: Path::Path) -> Swift::String {
        let path = file.portable
        guard let slash = path.lastIndex(of: "/") else { return path }
        return Swift::String(path[path.index(after: slash)...])
    }

    internal func structureRest(of text: some Swift::StringProtocol, after marker: Swift::String) -> Swift::Substring? {
        var rest = Swift::Substring(text)
        while !rest.isEmpty {
            if rest.hasPrefix(marker) { return rest.dropFirst(marker.count) }
            rest = rest.dropFirst()
        }
        return nil
    }

    internal func structureRename(
        _ source: borrowing Lint.Source.Parsed,
        to basename: Swift::String
    ) -> Lint.Rule.Repair.Proposal {
        let basename = structureBareName(basename)
        guard !basename.isEmpty, !basename.contains("/"), !basename.contains("\\"), !basename.hasPrefix(".") else {
            return .unchanged
        }
        let target = structureDirectory(of: source.path) + basename + ".swift"
        guard target != source.path.portable, let moved = try? Path::Path(validating: target), structureNamesakes(of: moved, besides: source.path, in: source).isEmpty else {
            return .unchanged
        }
        return .edits([.move(from: source.path, to: moved)])
    }

    internal func structureIsEntryPointFile(_ source: borrowing Lint.Source.Parsed) -> Swift::Bool {
        let path = ManifestPackageSources.relative(source)
        guard path.split(separator: "/").last == "main.swift", structureHasTopLevelCode(source.tree) else { return false }
        guard let target = ManifestPackageSources.of(source)?.target(containing: Path::Path(checking: path)) else { return true }
        return target.kind == .executable
    }

    private func structureHasTopLevelCode(_ tree: SourceFileSyntax) -> Swift::Bool {
        Lint.Syntax.Conditional.statements(tree.statements).contains { statement in
            switch statement.item {
            case .stmt, .expr:
                return true

            case .decl(let declaration):
                return declaration.is(MacroExpansionDeclSyntax.self)
                    || declaration.as(VariableDeclSyntax.self)?.bindings.contains { $0.initializer != nil } == true
            }
        }
    }

    internal func structurePathNamesFile(_ dotted: Swift::String) -> Swift::Bool {
        var name = dotted[...]
        if name.hasSuffix(" Tests") { name = name.dropLast(" Tests".count) }
        return !name.isEmpty && !name.contains(where: \.isWhitespace)
    }
#endif
