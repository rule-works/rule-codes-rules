#if Command
    public import Lint
    public import Lint_Place
    internal import Lint_Rule_Scope
    internal import Rule_Definitions
    internal import SwiftSyntax

    extension Lint.Rule {
        public static let `raw octet` = Lint.Rule(.`raw octet`) { source in
            guard !Lint.Brand.owned(["Byte"], in: source) else { return [] }
            var sites: [Lint.Rule.Site] = []
            Lint.Syntax.walk(in: source.tree) { node in
                if let form = `Raw Octet`.form(of: node, in: source.index), `Raw Octet`.isDeclared(node, in: source.index) {
                    sites.append(Lint.Rule.Site(node, case: "collection of UInt8", ["form": form.written, "byte": form.byte]))
                }
                return .visitChildren
            }
            return sites
        }
    }

    internal enum `Raw Octet` {}

    extension `Raw Octet` {
        internal static let collections: Swift::Set<Swift::String> = [
            "Array", "ArraySlice", "ContiguousArray", "InlineArray", "Set", "Slice",
            "Span", "MutableSpan", "OutputSpan", "UnsafeBufferPointer", "UnsafeMutableBufferPointer",
            "Sequence", "Collection", "BidirectionalCollection", "RandomAccessCollection", "MutableCollection", "RangeReplaceableCollection",
            "LazySequenceProtocol", "LazyCollectionProtocol", "AnySequence", "AnyCollection", "AnyBidirectionalCollection", "AnyRandomAccessCollection",
            "AsyncSequence", "AsyncStream", "AsyncThrowingStream", "CollectionOfOne", "EmptyCollection", "Repeated",
            "IteratorProtocol", "AsyncIteratorProtocol", "AnyIterator",
        ]

        internal static func form(of node: Syntax, in index: Lint.Source.Index) -> (written: Swift::String, byte: Swift::String)? {
            guard let octet = octet(in: node, index: index) else { return nil }
            let written = node.trimmedDescription
            let start = octet.positionAfterSkippingLeadingTrivia.utf8Offset - node.positionAfterSkippingLeadingTrivia.utf8Offset
            let text = written.utf8
            let lower = text.index(text.startIndex, offsetBy: start)
            let upper = text.index(lower, offsetBy: octet.trimmedLength.utf8Length)
            return (oneLine(written), oneLine(Swift::String(written[..<lower]) + "Byte" + Swift::String(written[upper...])))
        }

        private static func octet(in node: Syntax, index: Lint.Source.Index) -> TypeSyntax? {
            if let array = node.as(ArrayTypeSyntax.self) { return octet(array.element) }
            if let array = node.as(InlineArrayTypeSyntax.self) { return octet(argument: array.element) }
            if let type = node.as(IdentifierTypeSyntax.self), isCollection(type.name, index) { return octet(type.genericArgumentClause) }
            if let type = node.as(MemberTypeSyntax.self), isCollection(type.name, index) { return octet(type.genericArgumentClause) }
            if let requirement = node.as(SameTypeRequirementSyntax.self) {
                if isElement(requirement.leftType.as(TypeSyntax.self)) { return requirement.rightType.as(TypeSyntax.self).flatMap(octet) }
                if isElement(requirement.rightType.as(TypeSyntax.self)) { return requirement.leftType.as(TypeSyntax.self).flatMap(octet) }
                return nil
            }
            if let alias = node.as(TypeAliasDeclSyntax.self), name(alias.name) == "Element" { return octet(alias.initializer.value) }
            if let type = node.as(AssociatedTypeDeclSyntax.self), name(type.name) == "Element" { return (type.initializer?.value).flatMap(octet) }
            return nil
        }

        private static func octet(_ clause: GenericArgumentClauseSyntax?) -> TypeSyntax? {
            clause?.arguments.lazy.compactMap { octet(argument: $0) }.first
        }

        private static func octet(argument: GenericArgumentSyntax) -> TypeSyntax? {
            argument.argument.as(TypeSyntax.self).flatMap(octet)
        }

        private static func octet(_ type: TypeSyntax) -> TypeSyntax? {
            if let optional = type.as(OptionalTypeSyntax.self) { return octet(optional.wrappedType) }
            if let tuple = type.as(TupleTypeSyntax.self), tuple.elements.count == 1, let only = tuple.elements.first { return octet(only.type) }
            if let identifier = type.as(IdentifierTypeSyntax.self) { return name(identifier.name) == "UInt8" ? type : nil }
            guard let member = type.as(MemberTypeSyntax.self) else { return nil }
            let base = Lint.Syntax.leaf(of: member.baseType)
            return (name(member.name) == "UInt8" && base == "Swift") || (name(member.name) == "CodeUnit" && base == "UTF8") ? type : nil
        }

        internal static func isCollection(_ token: TokenSyntax, _ index: Lint.Source.Index = .init()) -> Swift::Bool {
            let type = name(token)
            return collections.contains(type) || !collections.isDisjoint(with: index.protocols(reachableFrom: type))
        }

        private static func isElement(_ type: TypeSyntax?) -> Swift::Bool {
            if let identifier = type?.as(IdentifierTypeSyntax.self) { return name(identifier.name) == "Element" }
            return type?.as(MemberTypeSyntax.self).map { name($0.name) == "Element" } == true
        }

        private static func name(_ token: TokenSyntax) -> Swift::String { Lint.Syntax.Identifier.unescaped(token.text) }

        private static func oneLine(_ text: Swift::String) -> Swift::String {
            text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        }
    }

    extension `Raw Octet` {
        private static let fixing: Swift::Set<Swift::String> = ["_cdecl", "c", "_extern", "_silgen_name"]

        private static let required: [Swift::String: Swift::String] = ["_writeASCII": "TextOutputStream"]

        internal static func isDeclared(_ node: Syntax, in index: Lint.Source.Index) -> Swift::Bool {
            guard !isFixed(node) else { return false }
            return !Lint.Syntax.ancestors(of: node).contains { ancestor in
                ancestor.is(ExprSyntax.self) || ancestor.is(CodeBlockSyntax.self) || ancestor.is(AccessorBlockSyntax.self) || isFixed(ancestor)
                    || isRequired(ancestor, in: index)
            }
        }

        private static func isRequired(_ node: Syntax, in index: Lint.Source.Index) -> Swift::Bool {
            guard let function = node.as(FunctionDeclSyntax.self), let requiring = required[name(function.name)],
                let owner = Lint.Source.Index.owner(of: node)
            else { return false }
            return index.protocols(reachableFrom: owner).contains(requiring)
        }

        private static func isFixed(_ node: Syntax) -> Swift::Bool {
            if let type = node.as(AttributedTypeSyntax.self) { return type.attributes.contains { isConvention($0) } }
            guard let declaration = node.asProtocol((any WithAttributesSyntax).self), node.is(DeclSyntax.self) else { return false }
            let isMarked = declaration.attributes.contains { element in
                element.as(AttributeSyntax.self).flatMap { Lint.Syntax.leaf(of: $0.attributeName) }.map(fixing.contains) == true
            }
            let modifiers = node.asProtocol((any WithModifiersSyntax).self)?.modifiers
            return isMarked || modifiers?.contains { $0.name.tokenKind == .keyword(.override) } == true
        }

        private static func isConvention(_ element: AttributeListSyntax.Element) -> Swift::Bool {
            element.as(AttributeSyntax.self).flatMap { Lint.Syntax.leaf(of: $0.attributeName) } == "convention"
        }
    }
#endif
