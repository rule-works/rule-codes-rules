#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import Testing

    @testable import Rule_Linter_Rule_Testing

    @Suite struct `Lint.Rule.test run trait Tests` {
        @Test(arguments: [
            ("@Suite(.timeLimit(.minutes(1))) struct A {}", "@Suite(.hang) struct A {}"),
            ("@Test(.timeLimit(.minutes(1)), arguments: [1]) func a(b: Int) {}", "@Test(.hang, arguments: [1]) func a(b: Int) {}"),
            ("@Test(.tags(.x), .timeLimit(.minutes(1))) func a() {}", "@Test(.tags(.x), .hang) func a() {}"),
            ("@Test(.serialized, .timeLimit(.minutes(1)), .bug(id: 1))\nfunc a() {}", "@Test(.serialized, .hang, .bug(id: 1))\nfunc a() {}"),
            ("@Test(.hang, .timeLimit(.minutes(1))) func a() {}", "@Test(.hang) func a() {}"),
            ("@Test(.timeLimit(.minutes(1)), .hang) func a() {}", "@Test(.hang) func a() {}"),
        ])
        func `the repair writes hang in the place of a time limit and changes nothing else`(old: Swift::String, new: Swift::String) {
            let path: Path::Path = "Tests/Fixture Tests/Stack Tests.swift"
            let imports = "import Standard_Library_Extensions_Test_Support\nimport Testing\n"
            let parsed = Lint.Source.parsed(from: imports + old, file: "Tests/Fixture Tests/Stack Tests.swift", path: path)
            #expect(Lint.Rule.`test run trait`.repair(parsed) == .edits([.rewrite(path: path, contents: imports + new)]))
        }

        @Test func `the import of hang goes before the import of Testing, with its indentation`() {
            let tree = Parser.parse(source: "#if canImport(Testing)\n    import Core\n    import Testing\n#endif\n")
            #expect(
                TestingHangImport(in: tree).added(to: tree)
                    == "#if canImport(Testing)\n    import Core\n    import Standard_Library_Extensions_Test_Support\n    import Testing\n#endif\n"
            )
        }

        @Test func `a file whose target does not take the product of hang is not repaired`() {
            let path: Path::Path = "Tests/Fixture Tests/Stack Tests.swift"
            let source = "import Testing\n@Suite(.timeLimit(.minutes(1))) struct A {}"
            let parsed = Lint.Source.parsed(from: source, file: "Tests/Fixture Tests/Stack Tests.swift", path: path)
            #expect(Lint.Rule.`test run trait`.repair(parsed) == .unchanged)
        }

        @Test func `hang is no finding, and a time limit names it`() {
            func findings(_ trait: Swift::String) -> [Diagnostic.Record] {
                let parsed = Lint.Source.parsed(from: "@Suite(\(trait)) struct A {}", file: "Tests/Fixture Tests/A Tests.swift")
                return Lint.Rule.`test run trait`.observe(parsed, .note).findings
            }
            #expect(findings(".hang").isEmpty)
            #expect(findings(".timeLimit(.minutes(1))").map { $0.message.contains("`.hang`") } == [true])
        }

        @Test func `serialized is for a person to take out`() {
            let parsed = Lint.Source.parsed(
                from: "@Suite(.serialized) struct A {}",
                file: "Tests/Fixture Tests/A Tests.swift",
                path: "Tests/Fixture Tests/A Tests.swift"
            )
            #expect(Lint.Rule.`test run trait`.repair(parsed) == .unchanged)
        }
    }
#endif
