#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    extension Conversion {
        internal enum Parsed {}
    }

    extension Conversion.Parsed {
        private static let integers: Swift::Set<Swift::String> = ["Int", "Int8", "Int16", "Int32", "Int64", "UInt", "UInt16", "UInt32", "UInt64"]

        internal static func isParseable(_ type: ExprSyntax, in index: Lint.Source.Index) -> Swift::Bool {
            let around = Lint.Syntax.ancestors(of: type)
            guard sees(around, in: index) else { return false }
            let name = spelled(type)
            if integers.contains(name) { return !Conversion.Scope.shadows(name, at: type, in: index) }
            let owners = enclosing(around)
            guard name != "self", name != "Self" else {
                return !isOwnInitializer(around) && owners.last.map { conforms($0, in: index) } == true
            }
            return (owners.map { $0 + "." + name } + [name]).contains { conforms($0, in: index) }
        }

        private static func conforms(_ type: Swift::String, in index: Lint.Source.Index) -> Swift::Bool {
            index.conformances[type]?.contains("Parseable") == true
        }

        private static func sees(_ around: [Syntax], in index: Lint.Source.Index) -> Swift::Bool {
            let module = "ASCII_Grammar"
            let exports = index.imports.contains { path, imports in
                path.portable.split(separator: "/").last == "exports.swift" && imports.contains { $0.module == module && $0.clauses.isEmpty }
            }
            let held = conditions(around)
            return exports
                || around.last.map { file in
                    Lint.Syntax.contains(
                        ImportDeclSyntax.self,
                        in: file,
                        where: { $0.path.trimmedDescription == module && conditions(Lint.Syntax.ancestors(of: $0)).isSubset(of: held) }
                    )
                } == true
        }

        private static func conditions(_ around: [Syntax]) -> Swift::Set<Swift::String> {
            Swift::Set(
                around.compactMap { ancestor in
                    guard let clause = ancestor.as(IfConfigClauseSyntax.self) else { return nil }
                    return clause.poundKeyword.text + " " + (clause.condition?.trimmedDescription ?? "\(clause.position.utf8Offset)")
                }
            )
        }

        private static func isOwnInitializer(_ around: [Syntax]) -> Swift::Bool {
            around.contains { ancestor in
                ancestor.as(InitializerDeclSyntax.self)?.signature.parameterClause.parameters.first?.firstName.text == "ascii"
            }
        }

        private static func enclosing(_ around: [Syntax]) -> [Swift::String] {
            let names = around.reversed().flatMap { ancestor in
                if let extended = ancestor.as(ExtensionDeclSyntax.self) { return spelled(extended.extendedType).split(separator: ".").map(Swift::String.init) }
                return Lint.Scope.Declaration.type(ancestor).map { [$0.name.text] } ?? []
            }
            return names.indices.map { names[...$0].joined(separator: ".") }
        }

        private static func spelled(_ node: some SyntaxProtocol) -> Swift::String {
            node.tokens(viewMode: .sourceAccurate).map(\.text).joined()
        }
    }
#endif
