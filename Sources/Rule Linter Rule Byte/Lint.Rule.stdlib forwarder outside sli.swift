#if Command
    internal import Path
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `stdlib forwarder outside sli` = Lint.Rule(.`stdlib forwarder outside sli`) { source in
            guard !byteStdlibForwarderHostIsSLI(source.address) else { return [] }
            var positions: [AbsolutePosition] = []
            Lint.Syntax.walk(in: source.tree) { node in
                if let function = node.as(FunctionDeclSyntax.self),
                    byteFunctionHasDisfavoredOverload(function.attributes),
                    let enclosing = byteEnclosingExtension(node),
                    byteStdlibForwarderTypeIsStdlibType(enclosing.extendedType),
                    byteStdlibForwarderFunctionMentionsUInt8(function)
                        || byteStdlibForwarderExtensionConstraintMentionsUInt8(enclosing)
                {
                    positions.append(function.funcKeyword.positionAfterSkippingLeadingTrivia)
                } else if let initializer = node.as(InitializerDeclSyntax.self),
                    byteFunctionHasDisfavoredOverload(initializer.attributes),
                    let enclosing = byteEnclosingExtension(node),
                    byteStdlibForwarderTypeIsStdlibType(enclosing.extendedType),
                    byteStdlibForwarderInitializerMentionsUInt8(initializer)
                        || byteStdlibForwarderExtensionConstraintMentionsUInt8(enclosing)
                {
                    positions.append(initializer.initKeyword.positionAfterSkippingLeadingTrivia)
                }
                return .visitChildren
            }
            return positions.map { Lint.Rule.Site(at: $0) }
        }
    }

    private func byteStdlibForwarderHostIsSLI(_ file: Path::Path) -> Swift::Bool {
        let components = file.portable.split(separator: "/", omittingEmptySubsequences: true)
        let below = components.reversed().prefix { $0 != "Sources" }
        return below.count < components.count && below.last?.hasSuffix("Standard Library Integration") == true
    }

    private func byteStdlibForwarderFunctionMentionsUInt8(_ node: FunctionDeclSyntax) -> Swift::Bool {
        for parameter in node.signature.parameterClause.parameters {
            if byteTypeMentionsUInt8(parameter.type) {
                return true
            }
        }
        if let returnClause = node.signature.returnClause {
            if byteTypeMentionsUInt8(returnClause.type) {
                return true
            }
        }
        if let whereClause = node.genericWhereClause {
            if byteStdlibForwarderWhereClauseMentionsUInt8(whereClause) {
                return true
            }
        }
        return false
    }

    private func byteStdlibForwarderInitializerMentionsUInt8(
        _ node: InitializerDeclSyntax
    )
        -> Swift::Bool
    {
        for parameter in node.signature.parameterClause.parameters {
            if byteTypeMentionsUInt8(parameter.type) {
                return true
            }
        }
        if let whereClause = node.genericWhereClause {
            if byteStdlibForwarderWhereClauseMentionsUInt8(whereClause) {
                return true
            }
        }
        return false
    }

    private func byteStdlibForwarderWhereClauseMentionsUInt8(
        _ whereClause: GenericWhereClauseSyntax
    )
        -> Swift::Bool
    {
        for requirement in whereClause.requirements {
            if let sameType = requirement.requirement.as(SameTypeRequirementSyntax.self) {
                if let rightTS = Syntax(sameType.rightType).as(TypeSyntax.self),
                    byteTypeMentionsUInt8(rightTS)
                {
                    return true
                }
                if let leftTS = Syntax(sameType.leftType).as(TypeSyntax.self),
                    byteTypeMentionsUInt8(leftTS)
                {
                    return true
                }
            }
        }
        return false
    }

    private let byteStdlibForwarderStdlibTypeLeafNames: Swift::Set<Swift::String> = [
        "Array",
        "ContiguousArray",
        "ArraySlice",
        "Sequence",
        "Collection",
        "RangeReplaceableCollection",
        "BidirectionalCollection",
        "RandomAccessCollection",
        "MutableCollection",
        "Span",
        "MutableSpan",
        "RawSpan",
        "OutputSpan",
        "OutputRawSpan",
        "UnsafeBufferPointer",
        "UnsafeMutableBufferPointer",
        "UnsafeRawBufferPointer",
        "UnsafeMutableRawBufferPointer",
        "UnsafePointer",
        "UnsafeMutablePointer",
        "UnsafeRawPointer",
        "UnsafeMutableRawPointer",
        "String",
        "Substring",
        "StringProtocol",
        "Dictionary",
        "Set",
        "Range",
        "ClosedRange",
        "Optional",
        "Result",
    ]

    internal func byteEnclosingExtension(_ node: Syntax) -> ExtensionDeclSyntax? {
        var current: Syntax? = node.parent
        while let parent = current {
            if let extensionDecl = parent.as(ExtensionDeclSyntax.self) {
                return extensionDecl
            }
            current = parent.parent
        }
        return nil
    }

    private func byteStdlibForwarderExtensionConstraintMentionsUInt8(
        _ ext: ExtensionDeclSyntax
    )
        -> Swift::Bool
    {
        if let whereClause = ext.genericWhereClause,
            byteStdlibForwarderWhereClauseMentionsUInt8(whereClause)
        {
            return true
        }
        return byteTypeMentionsUInt8(ext.extendedType)
    }

    private func byteStdlibForwarderTypeIsStdlibType(_ type: TypeSyntax) -> Swift::Bool {
        if let memberType = type.as(MemberTypeSyntax.self) {
            if let baseIdentifier = memberType.baseType.as(IdentifierTypeSyntax.self),
                Lint.Syntax.Identifier.unescaped(baseIdentifier.name.text) == "Swift"
            {
                return true
            }
            return false
        }
        if let identifier = type.as(IdentifierTypeSyntax.self) {
            let leaf = Lint.Syntax.Identifier.unescaped(identifier.name.text)
            guard byteStdlibForwarderStdlibTypeLeafNames.contains(leaf) else { return false }
            let arguments = identifier.genericArgumentClause?.arguments ?? []
            return arguments.allSatisfy { argument in
                guard case .type(let argumentType) = argument.argument else { return true }
                return byteStdlibForwarderTypeIsStdlibType(argumentType)
                    || byteStdlibForwarderTypeIsStdlibScalar(argumentType)
            }
        }
        return false
    }

    private func byteStdlibForwarderTypeIsStdlibScalar(_ type: TypeSyntax) -> Swift::Bool {
        type.as(IdentifierTypeSyntax.self).map { byteStdlibForwarderStdlibScalarNames.contains(Lint.Syntax.Identifier.unescaped($0.name.text)) }
            == true
    }

    private let byteStdlibForwarderStdlibScalarNames: Swift::Set<Swift::String> = [
        "UInt8", "Int8", "UInt16", "Int16", "UInt32", "Int32", "UInt64", "Int64",
        "UInt", "Int", "Bool", "Character", "Double", "Float",
    ]
#endif
