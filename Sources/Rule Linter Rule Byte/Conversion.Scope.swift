#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    extension Conversion {
        internal enum Scope {}
    }

    extension Conversion.Scope {
        internal static func shadows(_ name: Swift::String, at node: some SyntaxProtocol, in index: Lint.Source.Index) -> Swift::Bool {
            let around = Lint.Syntax.ancestors(of: node)
            let isDeclaredHere = around.last.map { file in
                Lint.Syntax.contains(DeclSyntax.self, in: file, where: { type($0) == name })
            }
            if isDeclaredHere == true { return true }
            let nested = Swift::Set(index.kinds.keys.filter { $0.hasSuffix("." + name) }.map { $0.filter { $0 != "`" } })
            guard !nested.isEmpty else { return false }
            let path = around.reversed().flatMap { ancestor in
                (ancestor.as(ExtensionDeclSyntax.self).map { Conversion.canonical($0.extendedType) } ?? ancestor.as(DeclSyntax.self).flatMap(type))
                    .map { $0.split(separator: ".").map(Swift::String.init) } ?? []
            }
            return path.indices.contains { nested.contains((path[...$0] + [name]).joined(separator: ".")) }
        }

        private static func type(_ declaration: DeclSyntax) -> Swift::String? {
            let name = Lint.Scope.Declaration.type(Syntax(declaration))?.name ?? declaration.as(TypeAliasDeclSyntax.self)?.name
            return name.map { Lint.Syntax.Identifier.unescaped($0.text) }
        }

        internal static func isOwned(_ operand: Syntax) -> Swift::Bool {
            guard let value = operand.as(ExprSyntax.self).map(Conversion.bare) else { return true }
            if let unwrapped = value.as(ForceUnwrapExprSyntax.self) { return isOwned(Syntax(unwrapped.expression)) }
            guard let name = value.as(DeclReferenceExprSyntax.self)?.baseName.text else { return true }
            let conventions: Swift::Set<Swift::String> = ["borrowing", "consuming"]
            return !Lint.Syntax.ancestors(of: value).contains { ancestor in
                if name == "self" { return ancestor.as(FunctionDeclSyntax.self)?.modifiers.contains { conventions.contains($0.name.text) } == true }
                let clause = ancestor.as(FunctionDeclSyntax.self)?.signature.parameterClause ?? ancestor.as(InitializerDeclSyntax.self)?.signature.parameterClause
                return clause?.parameters.contains { parameter in
                    (parameter.secondName ?? parameter.firstName).text == name
                        && parameter.type.as(AttributedTypeSyntax.self)?.specifiers.contains { conventions.contains($0.trimmedDescription) } == true
                } == true
            }
        }

        internal static func stated(at node: ExprSyntax) -> Swift::String? {
            guard let initializer = node.parent?.as(InitializerClauseSyntax.self) else { return nil }
            let type = initializer.parent?.as(PatternBindingSyntax.self)?.typeAnnotation?.type ?? initializer.parent?.as(FunctionParameterSyntax.self)?.type
            return type.map { Conversion.canonical($0) }
        }

        internal static func holds(_ kind: Conversion.Kind, for operand: ExprSyntax, in index: Lint.Source.Index) -> Swift::Bool {
            let node = Conversion.bare(operand)
            switch kind {
            case .string:
                let type = type(of: node)
                return type == "Swift.String" || (type == "String" && !shadows("String", at: node, in: index))

            case .characters:
                guard let type = type(of: node) else { return false }
                if type == "Swift.String" || bounds(of: type, at: node).contains("StringProtocol") { return true }
                return ["String", "Substring"].contains(type) && !shadows(type, at: node, in: index)

            case .bytes:
                return type(of: node).map(lists(of: "Byte").contains) == true

            case .octets:
                return type(of: node).map(lists(of: "UInt8").contains) == true

            case .growable:
                guard let type = type(of: node) else { return false }
                return lists(of: "Byte").contains(type) || bounds(of: type, at: node).contains("RangeReplaceableCollection")

            case .list:
                return node.is(ArrayExprSyntax.self)

            case .integer:
                return node.is(IntegerLiteralExprSyntax.self)

            case .integers:
                return node.as(ArrayExprSyntax.self)?.elements.allSatisfy { $0.expression.is(IntegerLiteralExprSyntax.self) } == true

            case .unsigned:
                return type(of: node) == "UInt"

            case .collection:
                if node.is(ArrayExprSyntax.self) { return true }
                guard let type = type(of: node) else { return false }
                return Conversion.Collected.isCollection(type) || !bounds(of: type, at: node).isDisjoint(with: Conversion.Collected.protocols)

            case .parseable:
                return Conversion.Parsed.isParseable(node, in: index)

            case .literal(let text):
                return node.as(IntegerLiteralExprSyntax.self)?.literal.text == text
            }
        }

        private static func lists(of element: Swift::String) -> [Swift::String] {
            ["[\(element)]", "ArraySlice<\(element)>", "ContiguousArray<\(element)>"]
        }
    }

    extension Conversion.Scope {
        internal static func type(of node: ExprSyntax, depth: Swift::Int = 0) -> Swift::String? {
            guard depth < 6 else { return nil }
            let node = Conversion.bare(node)
            if node.is(StringLiteralExprSyntax.self) { return "Swift.String" }
            if let unwrapped = node.as(ForceUnwrapExprSyntax.self) { return type(of: unwrapped.expression, depth: depth + 1) }
            if let sequence = node.as(SequenceExprSyntax.self) { return cast(sequence) ?? joined(sequence) }
            if let call = node.as(FunctionCallExprSyntax.self) { return result(of: call) }
            if let reference = node.as(DeclReferenceExprSyntax.self) {
                let name = Lint.Syntax.Identifier.unescaped(reference.baseName.text)
                return name == "self" ? extended(around: node) : local(name, around: node, depth: depth)
            }
            guard let member = node.as(MemberAccessExprSyntax.self), let base = member.base?.as(DeclReferenceExprSyntax.self)?.baseName.text,
                base == "self" || base == "Self"
            else { return nil }
            return property(Lint.Syntax.Identifier.unescaped(member.declName.baseName.text), around: node, depth: depth)
        }

        private static func cast(_ sequence: SequenceExprSyntax) -> Swift::String? {
            guard sequence.elements.count == 3, let operation = sequence.elements.dropFirst().first?.as(UnresolvedAsExprSyntax.self),
                operation.questionOrExclamationMark == nil
            else { return nil }
            return sequence.elements.last?.as(TypeExprSyntax.self).map { spelled($0.type) }
        }

        private static func joined(_ sequence: SequenceExprSyntax) -> Swift::String? {
            let isText = sequence.elements.allSatisfy { element in
                element.is(StringLiteralExprSyntax.self) || element.as(BinaryOperatorExprSyntax.self)?.operator.text == "+"
            }
            return isText ? "Swift.String" : nil
        }

        private static func result(of call: FunctionCallExprSyntax) -> Swift::String? {
            let callee = Conversion.callee(of: call)
            let name = Conversion.canonical(callee)
            let known = ["String", "Substring", "UInt"] + lists(of: "Byte") + lists(of: "UInt8")
            if known.contains(name) { return name == "String" ? text(callee) : name }
            guard let member = callee.as(MemberAccessExprSyntax.self), member.base != nil else { return nil }
            switch member.declName.baseName.text {
            case "lowercased", "uppercased": return call.arguments.isEmpty && call.trailingClosure == nil ? "Swift.String" : nil
            case "joined": return call.arguments.map(\.label?.text) == ["separator"] ? "Swift.String" : nil
            default: return nil
            }
        }

        private static func spelled(_ type: TypeSyntax) -> Swift::String {
            if let optional = type.as(OptionalTypeSyntax.self) { return spelled(optional.wrappedType) }
            if let attributed = type.as(AttributedTypeSyntax.self) { return spelled(attributed.baseType) }
            return text(type)
        }

        private static func text(_ type: some SyntaxProtocol) -> Swift::String {
            ["Swift.String", "Swift::String"].contains(type.trimmedDescription) ? "Swift.String" : Conversion.canonical(type)
        }

        private static func local(_ name: Swift::String, around node: some SyntaxProtocol, depth: Swift::Int) -> Swift::String? {
            let around = Lint.Syntax.ancestors(of: node)
            guard let member = around.first(where: { $0.parent?.is(MemberBlockItemSyntax.self) == true }) ?? around.last else { return nil }
            var introduced: [Swift::String?] = []
            Lint.Syntax.walk(in: member) { syntax in
                if syntax.is(MemberBlockSyntax.self) { return .skipChildren }
                introduced += introductions(of: name, by: syntax, depth: depth)
                return .visitChildren
            }
            guard !introduced.isEmpty else { return property(name, around: node, depth: depth) }
            return only(introduced)
        }

        private static func introductions(of name: Swift::String, by syntax: Syntax, depth: Swift::Int) -> [Swift::String?] {
            func isNamed(_ token: TokenSyntax) -> Swift::Bool { Lint.Syntax.Identifier.unescaped(token.text) == name }
            if let pattern = syntax.as(IdentifierPatternSyntax.self), isNamed(pattern.identifier) {
                if let binding = pattern.parent?.as(PatternBindingSyntax.self) { return [type(of: binding, depth: depth)] }
                guard let binding = pattern.parent?.as(OptionalBindingConditionSyntax.self) else { return [nil] }
                if let annotation = binding.typeAnnotation { return [spelled(annotation.type)] }
                return binding.initializer.map { [type(of: $0.value, depth: depth + 1)] } ?? []
            }
            if let parameter = syntax.as(FunctionParameterSyntax.self), isNamed(parameter.secondName ?? parameter.firstName) {
                return [parameter.ellipsis == nil ? spelled(parameter.type) : nil]
            }
            if let parameter = syntax.as(ClosureParameterSyntax.self), isNamed(parameter.secondName ?? parameter.firstName) {
                return [parameter.type.map { spelled($0) }]
            }
            if let parameter = syntax.as(ClosureShorthandParameterSyntax.self), isNamed(parameter.name) { return [nil] }
            return []
        }

        private static func only(_ types: [Swift::String?]) -> Swift::String? {
            guard let first = types.first, types.allSatisfy({ $0 == first }) else { return nil }
            return first
        }

        private static func type(of binding: PatternBindingSyntax, depth: Swift::Int) -> Swift::String? {
            if let annotation = binding.typeAnnotation { return spelled(annotation.type) }
            return binding.initializer.flatMap { type(of: $0.value, depth: depth + 1) }
        }

        private static func property(_ name: Swift::String, around node: some SyntaxProtocol, depth: Swift::Int) -> Swift::String? {
            let enclosing = owner(around: node)
            guard let file = Lint.Syntax.ancestors(of: node).last else { return nil }
            var types: [Swift::String?] = []
            Lint.Syntax.walk(in: file) { syntax in
                if syntax.is(CodeBlockSyntax.self) || syntax.is(ClosureExprSyntax.self) || syntax.is(AccessorBlockSyntax.self) { return .skipChildren }
                guard let binding = syntax.as(PatternBindingSyntax.self),
                    binding.pattern.as(IdentifierPatternSyntax.self).map({ Lint.Syntax.Identifier.unescaped($0.identifier.text) }) == name,
                    owner(around: binding) == enclosing
                else { return .visitChildren }
                types.append(type(of: binding, depth: depth))
                return .skipChildren
            }
            return only(types)
        }

        private static func owner(around node: some SyntaxProtocol) -> Swift::String? {
            guard let parent = Lint.Syntax.ancestors(of: node).first(where: { $0.is(MemberBlockSyntax.self) })?.parent else { return nil }
            if let extended = parent.as(ExtensionDeclSyntax.self) { return Lint.Syntax.leaf(of: extended.extendedType) }
            return Lint.Scope.Declaration.type(parent)?.name.text
        }

        private static func extended(around node: some SyntaxProtocol) -> Swift::String? {
            Lint.Syntax.ancestors(of: node).first { $0.is(MemberBlockSyntax.self) }?.parent?.as(ExtensionDeclSyntax.self)
                .map { Conversion.canonical($0.extendedType) }
        }
    }

    extension Conversion.Scope {
        private static func bounds(of type: Swift::String, at node: some SyntaxProtocol) -> Swift::Set<Swift::String> {
            let plain = words.reduce(type) { $0.hasPrefix($1) ? Swift::String($0.dropFirst($1.count)) : $0 }
            if plain.hasPrefix("some ") { return protocols(Swift::String(plain.dropFirst("some ".count))) }
            var bounds: Swift::Set<Swift::String> = []
            for ancestor in Lint.Syntax.ancestors(of: node) {
                let generic = ancestor.asProtocol((any WithGenericParametersSyntax).self)
                for parameter in generic?.genericParameterClause?.parameters ?? [] where parameter.name.text == plain {
                    if let inherited = parameter.inheritedType { bounds.formUnion(protocols(Conversion.canonical(inherited))) }
                }
                let clause = generic?.genericWhereClause ?? ancestor.as(ExtensionDeclSyntax.self)?.genericWhereClause
                for requirement in clause?.requirements ?? [] {
                    guard let conformance = requirement.requirement.as(ConformanceRequirementSyntax.self),
                        Conversion.canonical(conformance.leftType) == plain
                    else { continue }
                    bounds.formUnion(protocols(Conversion.canonical(conformance.rightType)))
                }
            }
            return bounds
        }

        private static let words = ["inout ", "borrowing ", "consuming ", "sending "]

        private static func protocols(_ text: Swift::String) -> Swift::Set<Swift::String> {
            Swift::Set(text.split(separator: "&").map { Swift::String($0.prefix { $0 != "<" }) })
        }
    }
#endif
