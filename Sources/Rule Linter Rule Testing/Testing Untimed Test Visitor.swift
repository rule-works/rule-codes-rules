#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal struct `Testing Untimed Test Visitor` {
        private var tests: [(node: FunctionDeclSyntax, context: [Swift::String])] = []
        private var limited: Swift::Set<[Swift::String]>
        private var functions: [Swift::String: [FunctionDeclSyntax]] = [:]

        init(in tree: some SyntaxProtocol, limited suites: Swift::Set<[Swift::String]> = []) {
            limited = suites
            Lint.Syntax.walk(in: tree) { node in
                if let function = node.as(FunctionDeclSyntax.self) {
                    if `Testing Unchecked Test Visitor`.attribute(function.attributes, named: "Test") != nil {
                        tests.append((function, Self.context(of: Syntax(function))))
                    } else {
                        functions[`Testing Unchecked Test Visitor`.plain(function.name), default: []].append(function)
                    }
                    return .skipChildren
                }
                if let type = Self.type(node),
                    let suite = `Testing Unchecked Test Visitor`.attribute(type.attributes, named: "Suite"),
                    Self.limits(suite)
                {
                    limited.insert(Self.context(of: node, including: true))
                }
                return .visitChildren
            }
        }
    }

    extension `Testing Untimed Test Visitor` {

        func untimed() -> [Lint.Rule.Site] {
            tests.compactMap { node, context in
                if testingAttribute(node.attributes, named: "Test").map(Self.limits) == true { return nil }
                if testingPrefixes(context).contains(where: limited.contains) { return nil }
                let awaits = node.signature.effectSpecifiers?.asyncSpecifier != nil
                guard let signal = signal(of: node) ?? (awaits ? "is `async`" : nil) else { return nil }
                let name = `Testing Unchecked Test Visitor`.plain(node.name)
                return Lint.Rule.Site(node.name, case: "no time limit", ["name": name, "signal": signal])
            }
        }

        private func signal(of test: FunctionDeclSyntax) -> Swift::String? {
            var visited: Swift::Set<SyntaxIdentifier> = [test.id]
            var level: [FunctionDeclSyntax] = [test]
            while !level.isEmpty {
                let scans = level.compactMap(\.body).map { `Testing Untimed Test Signal`(helpers: Swift::Set(functions.keys), in: $0) }
                if let found = scans.compactMap(\.found).first { return found }
                level = scans.flatMap(\.called).compactMap { functions[$0] }.joined().filter { visited.insert($0.id).inserted }
            }
            return nil
        }

        static func limits(_ attribute: AttributeSyntax) -> Swift::Bool {
            `Testing Unchecked Test Visitor`.traits(of: attribute).contains { name, _ in ["hang", "timeLimit"].contains(name) }
        }

        static func components(_ text: Swift::String) -> [Swift::String] {
            var parts: [Swift::String] = []
            var part = ""
            var quoted = false
            var depth = 0
            for character in text {
                switch character {
                case "`": quoted = !quoted
                case "<" where !quoted: depth &+= 1
                case ">" where !quoted: if depth > 0 { depth -= 1 }

                case "." where !quoted && depth == 0:
                    parts.append(part)
                    part = ""

                case " " where !quoted, "\n" where !quoted: continue
                default: if depth == 0 { part.append(character) }
                }
            }
            parts.append(part)
            return parts
        }

        private static func type(_ node: Syntax) -> (attributes: AttributeListSyntax, name: TokenSyntax)? {
            Lint.Scope.Declaration.nominal(node).map { ($0.attributes, $0.name) }
        }

        static func context(of node: Syntax, including: Swift::Bool = false) -> [Swift::String] {
            var enclosing: [Syntax] = []
            var current = including ? node : node.parent
            while let candidate = current {
                enclosing.append(candidate)
                current = candidate.parent
            }
            var context: [Swift::String] = []
            for candidate in enclosing.reversed() {
                if let extensionDecl = candidate.as(ExtensionDeclSyntax.self) {
                    context = components(extensionDecl.extendedType.trimmedDescription)
                } else if let type = type(candidate) {
                    context += [`Testing Unchecked Test Visitor`.plain(type.name)]
                }
            }
            return context
        }
    }
#endif
