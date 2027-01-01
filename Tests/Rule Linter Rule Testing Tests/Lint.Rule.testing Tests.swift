#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Testing

    @Suite
    struct `Lint.Rule.testing Tests` {
        static func messages(
            _ rule: Lint.Rule,
            _ source: Swift::String,
            at path: Path::Path = "Tests/Kit Tests/Kit Tests.swift",
            index: Lint.Source.Index = .init()
        ) -> [Swift::String] {
            rule.observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(path.portable), path: path, index: index), .warning).findings.map(\.message)
        }

        static func count(_ rule: Lint.Rule, _ body: Swift::String) -> Swift::Int {
            messages(rule, "@Test func `a`() async throws { \(body) }").count
        }

        static let license = Lint.Source.Index(license: .text("MIT License\n\nCopyright (c) 2026 Upstream Holder"))

        static let failing = """
            @testable import Kit
            @Test(.disabled(), .timeLimit(.minutes(1))) func a() async throws {
                try await Task.sleep(for: .seconds(1))
                #expect(html.contains("<p>"))
                try data.write(to: #filePath)
            }
            """

        @Test(arguments: [
            Lint.Rule.`suite per file`, .`testable import`, .`unfailing test`, .`test run trait`, .`real clock`, .`recorded reference`, .`partial rendering`,
        ])
        func `a file that is no test has no finding of a rule on tests`(rule: Lint.Rule) {
            let source = rule.id.underlying == "unfailing test" ? "@Test func a() {}" : Self.failing
            #expect(!Self.messages(rule, source).isEmpty)
            #expect(Self.messages(rule, source, at: "Sources/Kit/Kit.swift").isEmpty)
        }

        @Test(arguments: [Lint.Rule.`unchecked test`, .`untimed test`, .`test file suffix`])
        func `a file under an upstream's licence keeps its tests as they are`(rule: Lint.Rule) {
            let source = "@Test(.disabled()) func a() async throws { try await Task.sleep(for: .seconds(1)) }"
            #expect(Self.messages(rule, source, at: "Tests/Kit Tests/Kit.swift").count == 1)
            #expect(Self.messages(rule, source, at: "Tests/Kit Tests/Kit.swift", index: Self.license).isEmpty)
        }

        @Test
        func `a test file is asked for its source, and for that source's folder`() {
            func messages(_ path: Path::Path, _ sources: [Path::Path]) -> [Swift::String] {
                let imports = Swift::Dictionary(uniqueKeysWithValues: sources.map { ($0, [Lint.Source.Index.Import]()) })
                return Self.messages(.`test file source`, "@Test func `a`() {}", at: path, index: .init(imports: imports))
            }
            #expect(messages("Tests/Kit Tests/Case.swift", ["Sources/Kit/Kit.swift"]).first?.contains("`Case.swift`") == true)
            #expect(messages("Tests/Kit Tests/Kit Tests.swift", ["Sources/Kit/Kit.swift"]).isEmpty)
            #expect(messages("Tests/Kit Tests/Deep/Kit Tests.swift", ["Sources/Kit/Kit.swift"]).first?.contains("the target's own folder") == true)
            #expect(messages("Tests/Kit Tests/Kit Tests.swift", ["Sources/Kit/Deep/Er/Kit.swift"]).first?.contains("the folder `Deep/Er`") == true)
            #expect(messages("Tests/Kit Journeys/Kit Tests.swift", ["Sources/Kit/Deep/Kit.swift"]).isEmpty)
            #expect(messages("Tests/Kit Tests/Kit Tests.swift", []).isEmpty)
        }

        @Test
        func `an import is found by its attribute, and one with another is not`() {
            #expect(Self.messages(.`testable import`, "@_spi(Kit) import Kit").first?.contains("Kit") == true)
            #expect(Self.messages(.`testable import`, "@preconcurrency import Kit\nimport Other").isEmpty)
        }

        @Test
        func `a file of tests is asked for the suffix at its first test or suite`() {
            func position(_ source: Swift::String) -> AbsolutePosition? { testingFileSuffixFirstDeclaration(in: Parser.parse(source: source)) }
            #expect(position("struct A { func b() { struct C { @Test func d() {} } } }") == nil)
            #expect(position("struct A { @Testing.Test func b() {} }")?.utf8Offset == 11)
            #expect(position("struct A {}\n@Suite struct B { @Test func b() {} }")?.utf8Offset == 12)
            #expect(Self.messages(.`test file suffix`, "@Test func a() {}", at: "Tests/.hidden/Kit.swift").isEmpty)
            #expect(Self.messages(.`test file suffix`, "@Test func a() {}", at: "Sources/Kit/Kit.swift").isEmpty)
        }

        @Test(
            arguments: [
                ("sleepsHTTPRequest", "sleeps HTTP request"), ("test_a__b", "a b"), ("testLoads", "loads"), ("testing", "testing"),
                ("aB2C", "a B2 c"), ("___", nil), ("test_", nil), ("usesURL", "uses URL"),
            ] as [(Swift::String, Swift::String?)]
        )
        func `a name in one piece is read as a sentence`(name: Swift::String, sentence: Swift::String?) {
            #expect(testingFunctionSentence(name) == sentence)
        }

        @Test(arguments: [
            ("try helper()", 1), ("#expect(a == b)", 0), ("#expect(a, b) { true }", 0), ("#expect(throws: E.self) { }", 0), ("#warning(\"a\")", 1),
            ("#assertSnapshot(a)", 0), ("#expect((((1)) == 1))", 1), ("#expect((a == a))", 1), ("#expect((a == a, b))", 0), ("#expect(a && b)", 0), ("#expect(a == a && b)", 0), ("#expect(a < b)", 0),
            ("#expect(a.b == a.b)", 1), ("#expect(a == a == b)", 0), ("#expect(#b == #b)", 0), ("#expect(self == self)", 1), ("a[0].verify()", 0),
            ("a[0].load()", 1), ("{ }()", 1), ("Test.confirmation(a)", 0), ("Issue.other()", 1), ("KitLaws.check()", 0), ("Kit.Law.run()", 0), ("Kit<A>.Laws.run()", 0),
        ])
        func `a test fails only by an expectation that can`(body: Swift::String, count: Swift::Int) {
            #expect(Self.count(.`unfailing test`, body) == count, "\(body)")
        }

        @Test
        func `an expectation that cannot fail and none at all are told apart`() {
            #expect(Self.messages(.`unfailing test`, "@Test func `a`() { #expect(true) }").map { $0.contains("compares a literal") } == [true])
            #expect(Self.messages(.`unfailing test`, "@Test func `a`() { print(1) }").map { $0.contains("compares a literal") } == [false])
        }

        @Test
        func `a condition is told with the ones before it, where there are any`() {
            #expect(Self.messages(.`unchecked test`, "#if os(iOS)\n@Test func a() {}\n#endif").map { $0.contains(" after ") } == [false])
            let later = Self.messages(.`unchecked test`, "#if os(Linux)\n#elseif os(iOS)\n@Test func a() {}\n#endif")
            #expect(later.map { $0.contains("`#elseif os(iOS)` after `os(Linux)`") } == [true])
        }

        @Test
        func `an initializer that checks makes its type a helper, and a function without a body is none`() throws {
            #expect(Self.messages(.`unfailing test`, "struct Holds { init(_ a: Int) { #expect(a == 1) } }\n@Test func `a`() { Holds(1) }").isEmpty)
            #expect(Self.messages(.`unfailing test`, "struct Holds { init(_ a: Int) { print(a) } }\n@Test func `a`() { Holds(1) }").count == 1)
            #expect(Self.messages(.`unfailing test`, "protocol P { func hold(); init(); @Test func b() }\n@Test func `a`() { hold() }").count == 1)
            let fixture = try Lint.Source.Fixture(files: [
                "Tests/Kit Tests/Kit Tests.swift": "@Test func `a`() { hold() }", "Tests/Kit Tests/hold.swift": "func hold() { #expect(a) }",
            ])
            for _ in 0..<2 {
                #expect(Lint.Rule.`unfailing test`.observe(fixture.parsed("Tests/Kit Tests/Kit Tests.swift"), .warning).findings.isEmpty)
                try Lint.Source.Fixture.write("", to: fixture.root + "/Tests/Kit Tests/hold.swift")
            }
        }

        @Test(arguments: [
            ("#expect(html.contains(\"a\"))", 1), ("#expect(text.contains(\"a\"))", 0), ("html.contains(\"a\")", 0), ("let b = html.contains(\"a\")", 0),
            ("#log(html.contains(\"a\"))", 0), ("#expect(html.contains(a, b))", 0), ("#expect(html.contains(where: a))", 0), ("#expect(contains(\"a\"))", 0),
            ("#expect(html.count(\"a\"))", 0), ("#expect(page.contains(\"<p>\"))", 1), ("#expect(page.contains(\"p\"))", 0),
            ("#expect(error.message.contains(\"<p>\"))", 0), ("#expect(message.contains(\"<p>\"))", 0), ("#expect(.some.contains(\"<p>\"))", 1),
            ("#expect(try (render(a)).hasPrefix(\"a\"))", 1), ("#expect((try page.html).hasPrefix(\"a\"))", 1), ("#expect((await page.html).hasSuffix(\"a\"))", 1),
            ("#expect(page.html!.contains(\"a\"))", 1), ("#expect(html!.contains(\"a\"))", 1), ("#expect(html!!!!!!!.contains(\"a\"))", 1), ("#expect(html!!!!!!!!.contains(\"a\"))", 0),
            ("#expect(html?.contains(\"a\") == true)", 1),
            ("#expect((a, b).contains(\"a\"))", 0), ("#expect(#require(html).contains(\"a\"))", 1), ("#expect(#other(html).contains(\"a\"))", 0),
            ("let a = html; #expect(a.contains(\"a\"))", 1), ("let a = a; #expect(a.contains(\"a\"))", 0), ("let (a, b) = c; #expect(a.contains(\"a\"))", 0),
            ("let html = 1; #expect(html.contains(\"a\"))", 0), ("let a: Int; #expect(a.contains(\"a\"))", 0),
            ("#expect(html.trimmed.contains(\"a\"))", 1), ("#expect(.html.contains(\"a\"))", 1), ("#expect(page.a.b.contains(\"a\"))", 0),
            ("#expect(String(describing: html).contains(\"a\"))", 0), ("#expect(String(decoding: html, as: UTF8.self).contains(\"a\"))", 1),
            ("#expect(String(decoding: a, as: UTF8.self).contains(\"a\"))", 0), ("#expect(String(a).contains(\"a\"))", 1), ("#expect(String(\"a\").contains(\"a\"))", 0),
            ("#expect(String().contains(\"a\"))", 0), ("#expect(Array(html).contains(\"a\"))", 1), ("#expect(Kit.init(html).contains(\"a\"))", 1), ("#expect(Array().contains(\"a\"))", 0),
            ("#expect(html.lowercased().contains(\"a\"))", 1), ("#expect({ a }().contains(\"a\"))", 0), ("#expect(load(a).contains(\"a\"))", 0), ("#expect([a].contains(\"a\"))", 0),
            ("func inner() { #expect(html.contains(\"a\")) }", 1),
        ])
        func `a piece of what is rendered is found in an expectation`(body: Swift::String, count: Swift::Int) {
            #expect(Self.count(.`partial rendering`, body) == count, "\(body)")
            #expect(Self.messages(.`partial rendering`, "protocol P { func a() }").isEmpty)
        }

        @Test(arguments: [
            ("isRecording = true", 1), ("kit.isRecording = true", 1), ("isRecording = false", 0), ("isRecording == true", 0), ("other = true", 0), ("a = b = true", 0),
            ("snapshot(record: .all)", 1), ("snapshot(record: .never)", 0), ("snapshot(a)", 0), ("try data.write(to: #filePath)", 1), ("try data.write(to: url)", 0),
            ("{ }(#filePath)", 0), ("manager[0].createFile(#filePath)", 1), ("manager[0].write.now(#filePath)", 1), ("manager[0].read(#filePath)", 0),
            ("let url = #filePath; try data.write(to: url)", 1), ("let a = #file; let url = a; try data.write(to: url)", 1), ("let (a, b) = #file; try data.write(to: a)", 0),
            ("func url() -> URL { #filePath }; try data.write(to: url())", 1), ("func url() -> Void { #filePath }; try data.write(to: url())", 0),
            ("func url() { #filePath }; try data.write(to: url())", 0),
        ])
        func `a test that writes its own reference is found`(body: Swift::String, count: Swift::Int) {
            #expect(Self.count(.`recorded reference`, body) == count, "\(body)")
        }

        @Test(arguments: [
            ("@Test func a() {}", 0), ("@Test() func a() {}", 0), ("@available(*, deprecated) func a() {}", 0), ("@Test(.serialized) func a() {}", 1),
            ("@Test(arguments: [1]) func a() {}", 0), ("@Test(\"a\") func a() {}", 0), ("@Test(.tags(.a)) func a() {}", 0), ("@Test(.enabled(if: a)) func a() {}", 0),
            ("let isCI = environment[\"CI\"] != nil\n@Test(.enabled(if: isCI)) func a() {}", 1), ("func isCI() -> Bool { getenv(\"CI\") != nil }\n@Test(.disabled(if: isCI())) func a() {}", 1),
            ("func isCI() -> Bool { false }\n@Test(.disabled(if: isCI())) func a() {}", 0), ("@Test func isCI() { getenv(\"CI\") }\n@Test(.disabled(if: isCI())) func a() {}", 0),
            ("#if DEBUG\n@Test func a() {}\n#endif", 1), ("#if DEBUG\nlet a = 1\n#endif", 0), ("#if os(Linux)\n@Test func a() {}\n#endif", 0),
            ("#if os(Linux)\n@Test func a() {}\n#elseif DEBUG\n#else\n#endif", 1),
        ])
        func `a trait that hides how a test runs is found`(source: Swift::String, count: Swift::Int) {
            #expect(Self.messages(.`test run trait`, source).count == count, "\(source)")
        }

        @Test
        func `the repair of a time limit needs a test, an import and a limit`() {
            func proposal(_ source: Swift::String, at path: Path::Path = "Tests/Kit Tests/Kit Tests.swift") -> Lint.Rule.Repair.Proposal {
                Lint.Rule.`test run trait`.repair(Lint.Source.parsed(from: source, file: Lint.Source.Name(path.portable), path: path))
            }
            let hang = "import Standard_Library_Extensions_Test_Support\n"
            #expect(proposal(hang + "@Test(.timeLimit(.minutes(1))) func a() {}", at: "Tests/Kit Live Tests/Kit Tests.swift") == .unchanged)
            #expect(proposal(hang + "@Test(.timeLimit(.minutes(1))) func a() {}", at: "Sources/Kit/Kit.swift") == .unchanged)
            #expect(proposal(hang + "@available(*, deprecated) @Test(.serialized) func a() {}") == .unchanged)
            #expect(
                proposal(hang + "@Test( .timeLimit(.minutes(1)), .hang /* a */ ) func a() {}")
                    == .edits([.rewrite(path: "Tests/Kit Tests/Kit Tests.swift", contents: hang + "@Test( .hang /* a */ ) func a() {}")])
            )
            #expect(`Testing Hang Import`(in: Parser.parse(source: "import Kit")).added(to: Parser.parse(source: "import Kit")) == nil)
        }

        @Test(arguments: [
            ("let end = Dispatch.DispatchTime.now()", 1), ("let end = clock.now", 0), ("let end = .now", 0), ("let end = other.sleep", 0), ("Kit.Thread.sleep(1)", 1), ("[a].sleep(1)", 0),
            ("other(1)", 0), ("{ }()", 0), ("Date { }", 0), ("Date(timeIntervalSince1970: 1)", 0),
        ])
        func `a clock is known by its own name behind any module`(body: Swift::String, count: Swift::Int) {
            #expect(Self.count(.`real clock`, body) == count, "\(body)")
        }

        @Test(arguments: ["struct Date {}", "final class Date {}", "enum Date {}", "typealias Date = Int"])
        func `a date the file declares is its own`(declaration: Swift::String) {
            #expect(Self.messages(.`real clock`, "\(declaration)\n@Test func `a`() { let start = Date() }").isEmpty)
            #expect(Self.messages(.`real clock`, "typealias Day = Int\n@Test func `a`() { let start = Date() }").count == 1)
        }

        @Test(arguments: [
            ("@Test(.disabled) func a() {}", 1), ("@Test(.disabled(\"why\")) func a() {}", 1), ("@Test(.disabled(if: a)) func a() {}", 0),
            ("@Test(.enabled(if: false)) func a() {}", 1), ("@Test(.enabled(if: true)) func a() {}", 0), ("@Test(.enabled(if: a)) func a() {}", 0),
            ("@Test(.enabled) func a() {}", 0), ("@Test(.enabled(\"a\", if: false)) func a() {}", 0), ("@Test(.tags(.a)) func a() {}", 0),
            ("@Test(Trait.disabled) func a() {}", 0), ("@Test(name: .disabled, \"a\") func a() {}", 0), ("@Test func a() {}", 0),
            ("@Testing.Test(.disabled()) func a() {}", 1), ("@available(*, deprecated) @Test(.disabled()) func a() {}", 1),
            ("@Suite(.disabled()) struct A {}", 1), ("@Suite(.disabled(\"https://github.com/a/b/issues/1\")) struct A {}", 0),
        ])
        func `a test that never runs is found`(source: Swift::String, count: Swift::Int) {
            #expect(Self.messages(.`unchecked test`, source).count == count, "\(source)")
        }

        @Test
        func `a disabled test that files a bug without an issue is a note`() {
            func severities(_ source: Swift::String) -> [Diagnostic.Severity] {
                Lint.Rule.`unchecked test`.observe(Lint.Source.parsed(from: source, file: "Tests/Kit Tests/Kit Tests.swift"), .warning).findings.map(\.severity)
            }
            #expect(severities("@Test(.disabled(), .bug(id: 1)) func a() {}") == [.note])
            #expect(severities("@Suite(.disabled(), .bug(id: 1)) struct A {}") == [.note])
            #expect(severities("@Test(.disabled()) func a() {}") == [.warning])
            #expect(severities("@Suite(.disabled()) struct A {}") == [.warning])
        }

        @Test(arguments: [
            ("final class A: XCTestCase {\n#if os(iOS)\nfunc testA() {}\n#endif\n}", 1), ("final class A: Base {\n#if os(iOS)\nfunc testA() {}\n#endif\n}", 0),
            ("final class A {\n#if os(iOS)\nfunc testA() {}\n#endif\n}", 0), ("#if os(iOS)\nfunc testA() {}\n#endif", 0),
            ("final class A: XCTestCase {\n#if os(iOS)\nfunc testA(b: Int) {}\nfunc other() {}\n#endif\n}", 0),
            ("#if os(iOS)\nfinal class A: XCTestCase { func b() { func testA() {} } }\n#endif", 0),
            ("extension A {\n#if os(iOS)\nfunc testA() {}\n#endif\n}", 0),
        ])
        func `a test method of XCTest is known by its class`(source: Swift::String, count: Swift::Int) {
            #expect(Self.messages(.`unchecked test`, source).count == count, "\(source)")
        }

        @Test(arguments: [
            ("for await a in b {}", 1), ("for a in b {}", 0), ("Socket<Int>.bind()", 1), ("Socket.Error.make()", 0), ("Socket.Listener()", 0), ("Kernel.IO.read()", 1), ("Kernel.Memory.read()", 0),
            ("File.other()", 0), ("read(a)", 1), ("func read() {}; read()", 0), ("#if A\nfunc read() {}\n#endif\nread()", 0), ("let a = 1; read(a)", 1), ("if a { func read() {} }; read()", 1),
            ("queue.wait()", 1), ("let a = DispatchGroup()", 1), ("link.receive()", 0), ("{ }()", 0), ("(a + b).c()", 0),
        ])
        func `a test that can hang is found by what it waits on`(body: Swift::String, count: Swift::Int) {
            #expect(Self.messages(.`untimed test`, "@Test func `a`() { \(body) }").count == count, "\(body)")
        }

        @Test(arguments: [
            ("await link.receive()", "awaits"), ("try await link.receive()", "awaits"), ("await (try unsafe link.receive())", "is `async`"), ("await try link.receive()", "awaits"),
            ("await unsafe link.receive()", "awaits"), ("await other()", "is `async`"), ("link.receive(await other())", "is `async`"),
        ])
        func `a call is awaited through what stands between`(body: Swift::String, signal: Swift::String) {
            let messages = Self.messages(.`untimed test`, "@Test func `a`() async throws { \(body) }")
            #expect(messages.count == 1)
            #expect(messages.first?.contains(signal) == true, "\(messages)")
        }

        @Test
        func `a helper is followed to what it waits on, once, and one without a body to nothing`() {
            func count(_ helpers: Swift::String) -> Swift::Int { Self.messages(.`untimed test`, helpers + "\n@Test func `a`() { hold() }").count }
            #expect(count("func hold() { inner() }\nfunc inner() { hold(); queue.wait() }") == 1)
            #expect(count("func hold() { inner() }\nfunc inner() { hold() }") == 0)
            #expect(count("protocol P { func hold() }") == 0)
        }

        @Test
        func `a limit on a suite holds for the tests in it and in its extensions`() {
            func count(_ source: Swift::String) -> Swift::Int { Self.messages(.`untimed test`, source).count }
            let body = "{ @Test func `a`() async {} }"
            #expect(count("@Suite(.timeLimit(.minutes(1))) struct A { struct B \(body) }") == 0)
            #expect(count("@Suite(.timeLimit(.minutes(1))) struct A {}\nextension A.B \(body)") == 0)
            #expect(count("@Suite(.timeLimit(.minutes(1))) struct A {}\nextension B.A \(body)") == 1)
            #expect(count("@Suite(.serialized) struct A \(body)") == 1)
        }
    }
#endif
