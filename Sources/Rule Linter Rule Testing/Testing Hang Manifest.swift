#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import Package
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftParser
    internal import SwiftSyntax

    internal enum `Testing Hang Manifest` {
        case taken
        case written(Swift::String)
        case refused(Swift::String)
    }

    extension `Testing Hang Manifest` {
        private static let name = "Standard Library Extensions Test Support"
        private static let identity = "standard-library-extensions"
        private static let location = "https://github.com/rule-codes/standard-library-extensions"

        init(_ text: Swift::String, target: Swift::String, guards: [Lint.Source.Index.Import.Clause] = []) {
            let tree = Parser.parse(source: text)
            let manifest = Package.Manifest.Declaration(tree: tree)
            let edges = manifest.target(named: target)?.edges ?? []
            let calls = Lint.Syntax.collect(FunctionCallExprSyntax.self, in: tree)
            let traits = Self.traits(declaredBy: calls)
            let own = guards.last { $0.implies(Swift::Set(traits.keys)) }?.identifiers.intersection(traits.keys) ?? []
            let taken = edges.first { edge in
                switch edge.reference {
                case .product(let product, package: _): product == Self.name
                case .target(let local): local == Self.name
                }
            }
            if let taken {
                let enabling = Swift::Set(traits.keys.filter { !Self.closure(of: $0, in: traits).isDisjoint(with: taken.traits) })
                    .union(taken.traits)
                self =
                    if taken.traits.isEmpty || guards.contains(where: { $0.implies(enabling) }) {
                        .taken
                    } else {
                        Self.widened(text, calls: calls, target: target, to: own.isEmpty ? [] : own.union(taken.traits))
                    }
                return
            }
            let isLocal = manifest.products.contains { $0.name == Self.name }
            let condition = own.isEmpty ? "" : ", condition: \(Self.condition(own))"
            let dependency =
                isLocal
                ? ".target(name: \"\(Self.name)\")"
                : ".product(name: \"\(Self.name)\", package: \"\(Self.identity)\"\(condition))"

            guard let entry = Self.entry(of: target, in: calls) else {
                self = .refused("the manifest does not write the entry of the test target `\(target)` out")
                return
            }
            var insertions: [(offset: Swift::Int, text: Swift::String)] = []
            if let written = entry.arguments.first(where: { $0.label?.text == "dependencies" }) {
                guard let array = written.expression.as(ArrayExprSyntax.self) else {
                    self = .refused("the dependencies of the test target `\(target)` are not written as a list")
                    return
                }
                insertions.append(Self.insertion(of: dependency, into: array))
            } else if let name = entry.arguments.first(where: { $0.label?.text == "name" }), name.trailingComma != nil {
                insertions.append((name.endPositionBeforeTrailingTrivia.utf8Offset, " dependencies: [\(dependency)],"))
            } else if let name = entry.arguments.first(where: { $0.label?.text == "name" }) {
                insertions.append((name.endPositionBeforeTrailingTrivia.utf8Offset, ", dependencies: [\(dependency)]"))
            }

            let isRequired =
                !isLocal
                && !calls.contains { call in
                    Self.member(call) == "package"
                        && [Self.text(call, "url"), Self.text(call, "path")].contains { $0?.hasSuffix(Self.identity) == true }
                }
            if isRequired {
                guard
                    let root = calls.first(where: { $0.calledExpression.trimmedDescription == "Package" }),
                    let array = root.arguments.first(where: { $0.label?.text == "dependencies" })?.expression.as(ArrayExprSyntax.self)
                else {
                    self = .refused("the manifest does not write its package dependencies out as a list")
                    return
                }
                insertions.append(Self.insertion(of: ".package(url: \"\(Self.location)\", branch: \"main\")", into: array))
            }

            var bytes = Swift::Array(text.utf8)
            for insertion in insertions.sorted(by: { $0.offset > $1.offset }) {
                bytes.insert(contentsOf: insertion.text.utf8, at: insertion.offset)
            }
            self = .written(Swift::String(decoding: bytes, as: Swift::UTF8.self))
        }

        private static func widened(
            _ text: Swift::String,
            calls: [FunctionCallExprSyntax],
            target: Swift::String,
            to traits: Swift::Set<Swift::String>
        ) -> Self {
            let dependencies = entry(of: target, in: calls)?.arguments.first { $0.label?.text == "dependencies" }
            let call = dependencies?.expression.as(ArrayExprSyntax.self)?.elements
                .compactMap { $0.expression.as(FunctionCallExprSyntax.self) }
                .first { Self.text($0, "name") == name }
            let arguments = call.map { Swift::Array($0.arguments) } ?? []
            guard let index = arguments.firstIndex(where: { $0.label?.text == "condition" }), index > 0,
                let written = arguments[index].expression.as(FunctionCallExprSyntax.self),
                written.arguments.map({ $0.label?.text }) == ["traits"]
            else { return .refused("the condition of `\(name)` in the test target `\(target)` cannot be rewritten") }
            let end = arguments[index].expression.endPositionBeforeTrailingTrivia.utf8Offset
            let start =
                traits.isEmpty
                ? arguments[index - 1].expression.endPositionBeforeTrailingTrivia.utf8Offset
                : arguments[index].expression.positionAfterSkippingLeadingTrivia.utf8Offset
            var bytes = Swift::Array(text.utf8)
            bytes.replaceSubrange(start..<end, with: (traits.isEmpty ? "" : condition(traits)).utf8)
            return .written(Swift::String(decoding: bytes, as: Swift::UTF8.self))
        }

        private static func condition(_ traits: Swift::Set<Swift::String>) -> Swift::String {
            ".when(traits: [\(traits.sorted().map { "\"\($0)\"" }.joined(separator: ", "))])"
        }

        private static func entry(of target: Swift::String, in calls: [FunctionCallExprSyntax]) -> FunctionCallExprSyntax? {
            calls.first { member($0) == "testTarget" && text($0, "name") == target }
        }

        private static func traits(declaredBy calls: [FunctionCallExprSyntax]) -> [Swift::String: [Swift::String]] {
            func literals(_ argument: LabeledExprSyntax?) -> [Swift::String] {
                argument?.expression.as(ArrayExprSyntax.self)?.elements
                    .compactMap { $0.expression.as(StringLiteralExprSyntax.self)?.representedLiteralValue } ?? []
            }
            let root = calls.first { $0.calledExpression.trimmedDescription == "Package" }
            var traits = literals(root?.arguments.first { $0.label?.text == "traits" })
                .reduce(into: [Swift::String: [Swift::String]]()) { $0[$1] = [] }
            for call in calls where member(call) == "trait" {
                guard let name = text(call, "name") else { continue }
                traits[name] = literals(call.arguments.first { $0.label?.text == "enabledTraits" })
            }
            return traits
        }

        private static func closure(of trait: Swift::String, in traits: [Swift::String: [Swift::String]]) -> Swift::Set<Swift::String> {
            var pending = [trait]
            var seen: Swift::Set<Swift::String> = []
            while let next = pending.popLast() {
                guard seen.insert(next).inserted else { continue }
                pending.append(contentsOf: traits[next] ?? [])
            }
            return seen
        }

        private static func member(_ call: FunctionCallExprSyntax) -> Swift::String? {
            call.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text
        }

        private static func text(_ call: FunctionCallExprSyntax, _ label: Swift::String) -> Swift::String? {
            call.arguments.first { $0.label?.text == label }?.expression.as(StringLiteralExprSyntax.self)?.representedLiteralValue
        }

        private static func insertion(
            of element: Swift::String,
            into array: ArrayExprSyntax
        ) -> (offset: Swift::Int, text: Swift::String) {
            guard let last = array.elements.last else {
                return (array.leftSquare.endPositionBeforeTrailingTrivia.utf8Offset, element)
            }
            let end = last.endPositionBeforeTrailingTrivia.utf8Offset
            guard last.leadingTrivia.contains(where: \.isNewline) else {
                return (end, last.trailingComma == nil ? ", \(element)" : " \(element),")
            }
            let indent = Trivia(pieces: last.leadingTrivia.reversed().prefix(while: \.isSpaceOrTab).reversed()).description
            return (end, last.trailingComma == nil ? ",\n\(indent)\(element)" : "\n\(indent)\(element),")
        }
    }
#endif
