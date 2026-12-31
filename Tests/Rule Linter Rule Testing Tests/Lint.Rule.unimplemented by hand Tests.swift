#if Command
    import Lint
    import Lint_Place
    import Lint_Rule
    import Rule_Linter_Rule_Testing
    import Testing
    import Path

    extension `Lint.Rule Tests` {
        @Suite
        struct `unimplemented by hand Tests` {
            static let report = "Interface::Interface.Unimplemented.value(output: Void.self, failure: Never.self, operation: \"a\")"

            static let long = [
                "let a = Census.Directory(home: { _ in \(report) })",
                "let a = Census.Directory(home: { _ in\n \(report)\n return .failure })",
                "let a: Directory = .init(home: { _ throws(Absence) in\n \(report)\n throw .unreadable })",
                "let a = Self(home: { _ in\n _ = \(report)\n })",
                "let a = Directory { _ in \(report) }",
                "let a = Directory(a: { _ in \(report) }, b: { _ in \(report) })",
                "let a = Directory { _ in .sample } other: { _ in \(report) }",
            ]

            static let other = [
                "let a = Census.Directory(answering: .unimplemented)",
                "let a = Census.Directory(home: { _ in .sample })",
                "let a = Census.Directory(home: { _ in\n \(report)\n count += 1 })",
                "func f() { record(\"a\") { \(report) } }",
                "func f() async { await capture.withValue(a) { \(report) } }",
            ]

            static func messages(_ source: Swift.String) -> [Swift.String] {
                let path: Path::Path = "Tests/Census Tests/A.swift"
                let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(path.portable), path: path)
                return Lint.Rule.`unimplemented by hand`.observe(parsed, .warning).findings.map(\.message)
            }

            @Test(arguments: long)
            func `the long form is reported once for each value built`(source: Swift.String) {
                let messages = Self.messages(source)
                #expect(messages.count == 1)
                #expect(messages.first?.contains("(answering: .unimplemented)`") == true)
            }

            @Test(arguments: other)
            func `the one line and closures that do something are not reported`(source: Swift.String) {
                #expect(Self.messages(source).isEmpty)
            }
        }
    }
#endif
