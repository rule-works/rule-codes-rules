#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Testing

    @Suite
    struct `Lint.Rule.testing suites Tests` {
        static let path = "Tests/Kit Tests/Stack Tests.swift"

        static func proposal(
            _ files: [Swift::String: Swift::String],
            at path: Swift::String = path,
            indexed: Swift::Bool = false
        ) throws -> Lint.Rule.Repair.Proposal {
            let fixture = try Lint.Source.Fixture(files: files)
            var index = Lint.Source.Index()
            for (path, text) in files where indexed { index.merge(.collect(from: Parser.parse(source: text), path: Path::Path(stringLiteral: path))) }
            for path in files.keys where index.imports[Path::Path(stringLiteral: path)] == nil { index.imports[Path::Path(stringLiteral: path)] = [] }
            let parsed = fixture.parsed(path)
            return Lint.Rule.`suite per file`.repair(
                Lint.Source.Parsed(file: parsed.file, path: parsed.path, tree: parsed.tree, converter: parsed.converter, index: index)
            )
        }

        static func contents(_ source: Swift::String) throws -> Swift::String? {
            guard case .edits(let edits) = try proposal([path: source, "Sources/Kit/Stack.swift": ""]), case .rewrite(_, let contents) = edits.first
            else { return nil }
            return contents
        }

        @Test(arguments: [
            ("@Suite struct Test { @Test func `a`() {} }", "@Suite struct `Stack Tests` {\n    @Test func `a`() {} \n}\n"),
            ("print(1)\n@Suite struct Test {\n    @Test func `a`() {}\n}", "print(1)\n\n@Suite struct `Stack Tests` {\n    @Test func `a`() {}\n}\n"),
            ("func b() {}\n@Test func `a`() {}\nlet c = 1", "func b() {}\n\n@Suite struct `Stack Tests` {\n@Test func `a`() {}\n}\nlet c = 1\n"),
            ("@MainActor struct Test {\n    @Test func `a`() {}\n}", "@MainActor\n@Suite struct `Stack Tests` {\n    @Test func `a`() {}\n}\n"),
            (
                "@Suite struct Test {\n    let b: Int\n    init() { b = 1 }\n    @Test func `a`() {}\n}",
                "@Suite struct `Stack Tests` {\n    let b: Int\n    init() { b = 1 }\n    @Test func `a`() {}\n}\n"
            ),
            (
                "@Suite struct Test {\n    static let b = 1\n    func c(_ d: Int) {}\n    func c(_ d: String) {}\n    @Test func `a`() {}\n}",
                "@Suite struct `Stack Tests` {\n    static let b = 1\n    func c(_ d: Int) {}\n    func c(_ d: String) {}\n    @Test func `a`() {}\n}\n"
            ),
            ("@Suite enum Test {\n    struct Case {}\n    @Test static func `a`() {}\n}", "@Suite struct `Stack Tests` {\n    struct Case {}\n    @Test static func `a`() {}\n}\n"),
            (
                "@Suite struct Test {\n#if A\n    static let b = 1\n#endif\n    @Test func `a`() {}\n}",
                "@Suite struct `Stack Tests` {\n#if A\n    static let b = 1\n#endif\n    @Test func `a`() {}\n}\n"
            ),
            (
                "struct Other {}\nextension Other { struct More {} }\n@Suite struct Test {\n    @Test func `a`() {}\n}",
                "struct Other {}\nextension Other { struct More {} }\n\n@Suite struct `Stack Tests` {\n    @Test func `a`() {}\n}\n"
            ),
            ("@Suite(.serialized) struct Test {\n    @Test(arguments: [1]) func `a`(b: Int) {}\n}", "@Suite(.serialized) struct `Stack Tests` {\n    @Test(arguments: [1]) func `a`(b: Int) {}\n}\n"),
        ])
        func `what a file holds beside its suite stays, and the suite's own members go along`(old: Swift::String, new: Swift::String) throws {
            #expect(try Self.contents(old) == new)
        }

        @Test(arguments: [
            "let a = 1", "@Suite final class Test { @Test func `a`() {} }", "@Suite struct Test<Value> { @Test func `a`() {} }", "@Suite enum Test: Error { @Test static func `a`() {} }",
            "@Suite struct Test { @Suite final class More { @Test func `a`() {} } }", "@Suite struct Test {\n#if A\n@Test func `a`() {}\n#endif\n@Test func `b`() {}\n}",
            "@Suite enum Test { case one; @Test static func `a`() {} }", "extension Host { @Suite final class Shape { @Test func `a`() {} } }",
            "// why\n@Suite struct Test { @Test func `a`() {} }", "/// why\nextension Test { @Suite struct More { @Test func `a`() {} } }",
            "@Suite struct Test {}\nextension Test: Error { @Test func `a`() {} }", "@Suite struct Test {}\nextension Test where A == B { @Test func `a`() {} }",
            "@Suite struct Test {}\n@MainActor extension Test { @Test func `a`() {} }", "@Suite struct Test {}\nprivate extension Test { @Test func `a`() {} }",
            "extension Host { @Suite struct Shape { @Test func `a`() {} }; static let b = 1 }", "@Suite struct Test { @Suite struct Unit {}; @Test func `a`() { Unit() } }",
            "@Suite struct Test { let b = 1; @Suite struct Unit { let b = 1; @Test func `a`() {} } }",
            "@Suite struct Test { static let b = 1; @Suite struct Unit { static let b = 1; @Test func `a`() {} } }",
            "@MainActor @Suite struct Test { @Test func `a`() {} }\n@Suite struct More { @Test func `b`() {} }",
            "@MainActor @Suite struct Test { @MainActor @Suite struct More { @Test func `b`() {} } }",
            "@Suite struct Test { @Test func `a`() {} }\nextension Other { @Test func `b`() {} }",
            "@Suite struct Test { struct Case {}; @Suite struct Unit { struct Case {}; @Test func `a`() {} } }",
        ])
        func `a merge that cannot be sure is left to a person`(source: Swift::String) throws {
            #expect(try Self.contents(source) == nil, "\(source)")
        }

        @Test
        func `a file moves to the one source its suites name, unless another file is there`() throws {
            func moved(_ files: Swift::String..., at path: Swift::String = "Tests/Kit Tests/Topic Tests.swift") throws -> Path::Path? {
                var texts = Swift::Dictionary(uniqueKeysWithValues: files.map { ($0, "") })
                texts[path] = "extension Stack.Item {\n    @Suite struct Test {\n        @Test func `a`() {}\n    }\n}\n"
                guard case .edits(let edits) = try Self.proposal(texts, at: path), case .move(_, let to) = edits.last else { return nil }
                return to
            }
            #expect(try moved("Sources/Kit/Values/Stack.Item.swift") == "Tests/Kit Tests/Values/Stack.Item Tests.swift")
            #expect(try moved("Sources/Kit/Values/Stack.Item.swift", "Tests/Kit Tests/Values/Stack.Item Tests.swift") == nil)
            #expect(try moved("Sources/Kit/Other.swift") == nil)
            #expect(try moved("Sources/Kit/Stack.Item.swift", "Sources/Kit/Deep/Stack.Item.swift") == nil)
            #expect(try moved("Sources/Kit/Values/Stack.Item.swift", at: "Tests/Kit Journeys/Topic Tests.swift") == "Tests/Kit Journeys/Stack.Item Tests.swift")
            #expect(try moved() == nil)
        }

        @Test
        func `a suite that reads a member or a type of the suite around it stays`() throws {
            func isKept(_ body: Swift::String, host: Swift::String = "@Suite public struct Host { public static let shared = 1; struct Case {} }") throws -> Swift::Bool {
                try Self.proposal(
                    [
                        Self.path: "extension Host {\n    @Suite struct Shape {\n        @Test func `a`() { \(body) }\n    }\n}\n",
                        "Tests/Kit Tests/Host.swift": host, "Sources/Kit/Stack.swift": "",
                    ],
                    indexed: true
                ) == .unchanged
            }
            #expect(try isKept("use(shared)"))
            #expect(try isKept("let a: Case"))
            #expect(try !isKept("use(other.shared)"))
            #expect(try !isKept("use(1)"))
            #expect(try !isKept("use(shared)", host: "func b() { struct Host { static let shared = 1 } }"))
        }

        @Test
        func `another file keeps a suite's name by writing it as code would, not in passing`() throws {
            func isKept(_ other: Swift::String) throws -> Swift::Bool {
                try Self.proposal([
                    Self.path: "@Suite struct `Old Tests` { @Test func `a`() {} }", "Tests/Kit Tests/More Tests.swift": other, "Sources/Kit/Stack.swift": "",
                ]) == .unchanged
            }
            #expect(try isKept("extension `Old Tests` {}"))
            #expect(try isKept("extension `Stack Tests` {}"))
            #expect(try !isKept("// beside the Old Tests"))
        }

        @Test
        func `a suite is told that it is nested, or that it is named otherwise`() {
            func messages(_ source: Swift::String) -> [Swift::String] {
                Lint.Rule.`suite per file`.observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(Self.path)), .warning).findings.map(\.message)
            }
            let nested = messages("@Suite struct `Stack Tests` { @Suite struct Unit {} }")
            #expect(nested.map { $0.contains("is nested;") } == [true])
            let named = messages("@Suite struct Unit {}")
            #expect(named.map { $0.contains("is nested;") } == [false])
            #expect(messages("let a = 1").isEmpty)
        }

        @Test
        func `the repair of a name leaves a second test that would take the same one`() {
            let source = "@Test func loadsPage() {}\n@Test func loads_Page() {}\n"
            let proposal = Lint.Rule.`test function naming`.repair(Lint.Source.parsed(from: source, file: "Tests/Kit Tests/A.swift", path: "Tests/Kit Tests/A.swift"))
            #expect(proposal == .edits([.rewrite(path: "Tests/Kit Tests/A.swift", contents: "@Test func `loads page`() {}\n@Test func loads_Page() {}\n")]))
        }

        @Test
        func `a file that is not on disk is repaired from what it holds`() {
            let source = "extension Host {\n    @Suite struct Shape {\n        @Test func `a`() {}\n    }\n}\n"
            let path = Path::Path(stringLiteral: Self.path)
            let proposal = Lint.Rule.`suite per file`.repair(Lint.Source.parsed(from: source, file: Lint.Source.Name(Self.path), path: path))
            #expect(proposal == .edits([.rewrite(path: path, contents: "@Suite struct `Stack Tests` {\n        @Test func `a`() {}\n}\n")]))
            let other = Lint.Rule.`suite per file`.repair(Lint.Source.parsed(from: source, file: "Sources/Kit/Stack.swift", path: "Sources/Kit/Stack.swift"))
            #expect(other == .unchanged)
        }

        @Test(arguments: [
            ("struct Performance { @Test func a() {} }", 1), ("struct Performance { func a() {}; let b = 1 }", 0),
            ("struct Performance {\n#if A\n@Test\n#endif\n@available(*, deprecated) func a() {} }", 0),
            ("@Suite struct Performance {}", 1), ("@Suite(.serialized) struct Performance {}", 0), ("@Suite(.tags(.a)) struct Performance {}", 1),
            ("@available(*, deprecated) @Suite(.serialized) struct Performance {}", 0),
            ("@Suite struct Other {}", 0),
        ])
        func `a suite of measurements runs one after another`(source: Swift::String, count: Swift::Int) {
            #expect(Lint.Rule.`performance suite serialized`.observe(Lint.Source.parsed(from: source, file: "Tests/Kit Tests/A.swift"), .warning).findings.count == count, "\(source)")
        }

        @Test(arguments: [
            ("struct Performance { @Test func a() {} }", 1), ("struct Performance { @Test(.timed()) func a() {} }", 0), ("struct Performance { @Test(.serialized) func a() {} }", 1),
            ("struct Performance { @Test(timed()) func a() {} }", 1), ("struct Performance { @available(*, deprecated) func a() {} }", 0),
            ("struct Performance { @available(*, deprecated) @Test func a() {} }", 1),
            ("struct Performance {\n/// [BENCH-003]\n@Test func a() {} }", 0), ("struct Performance {\n// other\n@Test func a() {} }", 1),
            ("// [BENCH-003]\nextension A.Performance { @Test func a() {} }", 0),
            ("extension A.Performance { @Test func a() {} }", 1), ("extension Performance.A { @Test func a() {} }", 0),
        ])
        func `a measurement states that it is timed`(source: Swift::String, count: Swift::Int) {
            #expect(Lint.Rule.`benchmark timed required`.observe(Lint.Source.parsed(from: source, file: "Tests/Kit Tests/A.swift"), .warning).findings.count == count, "\(source)")
        }

        @Test(arguments: [
            ("@available(*, deprecated) @Test(\"a b\") func `a b`() {}", "@available(*, deprecated) @Test func `a b`() {}"),
            ("#if A\n@Test\n#endif\n@Test(\"a b\") func `a b`() {}", "#if A\n@Test\n#endif\n@Test func `a b`() {}"),
            ("@Test(\"a b\",\n    .hang) func `a b`() {}", "@Test(\n    .hang) func `a b`() {}"), ("@Test(\"a b\", /* c */ .hang) func `a b`() {}", "@Test( /* c */ .hang) func `a b`() {}"),
            ("@Test(/* c */ \"a b\") func `a b`() {}", "@Test/* c */  func `a b`() {}"),
        ])
        func `a display name that repeats the name goes, and what stands around it stays`(old: Swift::String, new: Swift::String) {
            let rewriter = TestingDisplayNameStringRewriter()
            #expect(rewriter.visit(Parser.parse(source: old)).description == new)
            #expect(rewriter.changed)
        }

        @Test(arguments: [
            "@Test(\"a b\" c) func `a b`() {}", "@Test(; \"a b\") func `a b`() {}", "@Test(; \"a b\", .hang) func `a b`() {}", "@Test(\"a c\") func `a b`() {}", "@Test(name: \"a b\") func `a b`() {}",
            "@Test(.hang, \"a b\") func `a b`() {}", "@Test(\"a \\(b)\") func `a b`() {}", "@Test() func `a b`() {}", "@Test func `a b`() {}", "@Test(\"++\") func `++`() {}",
        ])
        func `a display name that cannot go without a loss stays`(source: Swift::String) {
            let rewriter = TestingDisplayNameStringRewriter()
            #expect(rewriter.visit(Parser.parse(source: source)).description == source)
            #expect(!rewriter.changed)
        }

        @Test
        func `a text can be a name when it holds a letter and no sign a name cannot`() {
            #expect(displayNameCanBeRawIdentifier("a + b"))
            for text in ["", " ", "+", "a`b", "a\\b", "a\tb", "a\nb"] { #expect(!displayNameCanBeRawIdentifier(text), "\(text)") }
        }
    }
#endif
