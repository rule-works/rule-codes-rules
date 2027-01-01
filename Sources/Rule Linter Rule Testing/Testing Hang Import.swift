#if Command
    internal import Lint
    internal import Package
    internal import Lint_Place
    internal import Lint_Rule_Scope
    internal import SwiftSyntax

    internal struct `Testing Hang Import` {
        let isWritten: Swift::Bool

        init(in tree: SourceFileSyntax) {
            isWritten = Lint.Syntax.contains(ImportDeclSyntax.self, in: tree, where: { $0.path.first?.name.text == Self.module })
        }
    }

    extension `Testing Hang Import` {
        static let product: Package::Package.Product.Name = .init(_unchecked: "Standard Library Extensions Test Support")
        static let module: Swift::String = "Standard_Library_Extensions_Test_Support"

        func added(to tree: SourceFileSyntax) -> Swift::String? {
            guard !isWritten else { return tree.description }
            let testing = Lint.Syntax.first(ImportDeclSyntax.self, in: tree, where: { $0.path.first?.name.text == "Testing" })
            guard let start = testing?.firstToken(viewMode: .sourceAccurate) else { return nil }
            let indent = Trivia(pieces: start.leadingTrivia.reversed().prefix(while: \.isSpaceOrTab).reversed())
            let line = Trivia(pieces: start.leadingTrivia + [.unexpectedText("import \(Self.module)\n")] + indent)
            return tree.tokens(viewMode: .sourceAccurate).map { ($0.id == start.id ? $0.with(\.leadingTrivia, line) : $0).description }.joined()
        }
    }
#endif
