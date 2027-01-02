#if Command
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftParser
    internal import SwiftSyntax

    extension Conversion {
        internal enum Manifest {}
    }

    extension Conversion.Manifest {
        internal static func packages(takenBy source: borrowing Lint.Source.Parsed) -> Swift::Set<Swift::String>? {
            text(for: source).map(packages(in:))
        }

        private static func text(for source: borrowing Lint.Source.Parsed) -> Swift::String? {
            let path = source.path.portable
            let nested = source.index.packages.filter { path.hasPrefix($0 + "/") }.max { $0.count < $1.count }
            if nested == nil, let manifest = source.index.manifest { return manifest }
            guard let root = Lint.Rule.Scope.File.root(of: source) else { return nil }
            return Lint.Rule.Scope.File.text(at: root + "/" + (nested.map { $0 + "/" } ?? "") + "Package.swift")
        }

        private static func packages(in manifest: Swift::String) -> Swift::Set<Swift::String> {
            var packages: Swift::Set<Swift::String> = []
            Lint.Syntax.walk(in: Conversion.parsed(manifest)) { node in
                guard let call = node.as(FunctionCallExprSyntax.self),
                    call.calledExpression.as(MemberAccessExprSyntax.self)?.declName.baseName.text == "package"
                else { return .visitChildren }
                for argument in call.arguments where argument.label?.text == "url" || argument.label?.text == "path" {
                    let address = argument.expression.as(StringLiteralExprSyntax.self)?.representedLiteralValue
                    guard let last = address?.split(separator: "/").last?.lowercased() else { continue }
                    packages.insert(last.hasSuffix(".git") ? Swift::String(last.dropLast(".git".count)) : last)
                }
                return .skipChildren
            }
            return packages
        }
    }
#endif
