#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import Package
    internal import Rule_Linter_Rule_Manifest
    internal import SwiftParser
    internal import SwiftSyntax

    internal enum TestingHangManifest {
        case taken
        case written(Swift::String)
        case refused(Swift::String)
    }

    extension TestingHangManifest {
        private static let name = "Standard Library Extensions Test Support"
        private static let identity = "standard-library-extensions"
        private static let location = "https://github.com/rule-codes/standard-library-extensions"

        init(_ text: Swift::String, target: Swift::String) {
            let tree = Parser.parse(source: text)
            let manifest = Package.Manifest.Declaration(tree: tree)
            let edges = manifest.target(named: target)?.edges ?? []
            let isTaken = edges.contains { edge in
                switch edge.reference {
                case .product(let product, package: _): product == Self.name
                case .target(let local): local == Self.name
                }
            }
            if isTaken {
                self = .taken
                return
            }
            let isLocal = manifest.products.contains { $0.name == Self.name }
            let gates = Swift::Set(
                edges.filter { if case .product = $0.reference { true } else { false } }.map(\.traits)
            )
            let traits = gates.count == 1 ? gates.flatMap(\.self) : []
            let condition = traits.isEmpty ? "" : ", condition: .when(traits: [\(traits.map { "\"\($0)\"" }.joined(separator: ", "))])"
            let dependency =
                isLocal
                ? ".target(name: \"\(Self.name)\")"
                : ".product(name: \"\(Self.name)\", package: \"\(Self.identity)\"\(condition))"

            let calls = Lint.Syntax.collect(FunctionCallExprSyntax.self, in: tree)
            guard
                let entry = calls.first(where: { call in
                    Self.member(call) == "testTarget" && Self.text(call, "name") == target
                })
            else {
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
