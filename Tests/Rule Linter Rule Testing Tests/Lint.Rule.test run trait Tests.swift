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

        @Test(arguments: [
            (
                "@Suite(.hang) struct A { @Test(.timeLimit(.minutes(1))) func a() {} }",
                "@Suite(.hang) struct A { @Test func a() {} }"
            ),
            (
                "@Suite(.timeLimit(.minutes(1))) struct A { @Test(.timeLimit(.minutes(30)), arguments: [1]) func a(b: Int) {} }",
                "@Suite(.hang) struct A { @Test(arguments: [1]) func a(b: Int) {} }"
            ),
            (
                "@Suite(.hang) struct A { @Suite(.timeLimit(.minutes(1))) struct B {} }",
                "@Suite(.hang) struct A { @Suite struct B {} }"
            ),
            (
                "@Suite(.hang) struct A {}\nextension A { @Test(.tags(.x), .timeLimit(.minutes(1))) func a() {} }",
                "@Suite(.hang) struct A {}\nextension A { @Test(.tags(.x)) func a() {} }"
            ),
            (
                "@Suite(.hang) struct A {}\nstruct B { @Test(.timeLimit(.minutes(1))) func a() {} }",
                "@Suite(.hang) struct A {}\nstruct B { @Test(.hang) func a() {} }"
            ),
        ])
        func `the repair removes a time limit that the suite already has`(old: Swift::String, new: Swift::String) {
            let path: Path::Path = "Tests/Fixture Tests/Stack Tests.swift"
            let imports = "import Standard_Library_Extensions_Test_Support\nimport Testing\n"
            let parsed = Lint.Source.parsed(from: imports + old, file: "Tests/Fixture Tests/Stack Tests.swift", path: path)
            #expect(Lint.Rule.`test run trait`.repair(parsed) == .edits([.rewrite(path: path, contents: imports + new)]))
        }

        @Test(arguments: [
            ("@Test(.timeLimit(.minutes(30))) func a() {}", "longer than the 10 minutes"),
            ("@Test(.timeLimit(.minutes(limit))) func a() {}", "not written there as a number"),
        ])
        func `a limit that hang does not stand for is kept with its reason`(source: Swift::String, reason: Swift::String) {
            let path: Path::Path = "Tests/Fixture Tests/Stack Tests.swift"
            let imports = "import Standard_Library_Extensions_Test_Support\nimport Testing\n"
            let parsed = Lint.Source.parsed(from: imports + source, file: "Tests/Fixture Tests/Stack Tests.swift", path: path)
            #expect(Lint.Rule.`test run trait`.repair(parsed) == .unchanged)
            #expect(Lint.Rule.`test run trait`.observe(parsed, .note).findings.map { $0.message.contains(reason) } == [true])
        }

        private static let issue = #".bug("https://github.com/owner/name/issues/1")"#

        @Test(arguments: [
            "@Test(.timeLimit(.minutes(30)), \(Self.issue)) func a() {}",
            "@Suite(.serialized, \(Self.issue)) struct A {}",
            "@Suite(.hang) struct A { @Test(.timeLimit(.minutes(30)), \(Self.issue)) func a() {} }",
        ])
        func `a trait that cannot go and names its issue is no finding and stays`(source: Swift::String) {
            let path: Path::Path = "Tests/Fixture Tests/Stack Tests.swift"
            let imports = "import Standard_Library_Extensions_Test_Support\nimport Testing\n"
            let parsed = Lint.Source.parsed(from: imports + source, file: "Tests/Fixture Tests/Stack Tests.swift", path: path)
            #expect(Lint.Rule.`test run trait`.observe(parsed, .note).findings.isEmpty)
            #expect(Lint.Rule.`test run trait`.repair(parsed) == .unchanged)
        }

        @Test(arguments: [
            "@Test(.timeLimit(.minutes(30))) func a() {}",
            "@Suite(.serialized) struct A {}",
            "@Test(.timeLimit(.minutes(30)), .bug(id: 1)) func a() {}",
            "@Suite(.serialized, .bug(\"https://github.com/owner/name\")) struct A {}",
            "@Suite(\(Self.issue)) struct A { @Test(.timeLimit(.minutes(30))) func a() {} }",
            "@Test(.timeLimit(.minutes(limit)), \(Self.issue)) func a() {}",
            "@Test(.timeLimit(.minutes(1)), \(Self.issue)) func a() {}",
        ])
        func `a trait without an issue of its own, or one that can go, is found`(source: Swift::String) {
            let parsed = Lint.Source.parsed(from: source, file: "Tests/Fixture Tests/A Tests.swift")
            #expect(Lint.Rule.`test run trait`.observe(parsed, .note).findings.count == 1)
        }

        @Test func `the repair adds the product of hang to the test target that lacks it`() throws {
            let folder = try Lint.Source.Fixture.temporary(prefix: "test-run-trait-")
            defer { Lint.Source.Fixture.remove(folder) }
            let manifest = """
                let package = Package(
                    name: "kit",
                    dependencies: [
                        .package(url: "https://github.com/rule-codes/byte", branch: "main"),
                    ],
                    targets: [
                        .testTarget(
                            name: "Kit Tests",
                            dependencies: [
                                .product(name: "Byte", package: "byte"),
                            ]
                        )
                    ]
                )
                """
            let source = "import Testing\n@Suite(.timeLimit(.minutes(1))) struct A {}"
            let relative = "Tests/Kit Tests/A.swift"
            try Lint.Source.Fixture.write(manifest, to: folder + "/Package.swift")
            try Lint.Source.Fixture.write(source, to: folder + "/" + relative)
            let parsed = Lint.Source.parsed(
                from: source,
                file: Lint.Source.Name(folder + "/" + relative),
                path: Path::Path(stringLiteral: relative)
            )
            let written =
                manifest
                .replacing(
                    "branch: \"main\"),",
                    with: "branch: \"main\"),\n        .package(url: \"https://github.com/rule-codes/standard-library-extensions\", branch: \"main\"),"
                )
                .replacing(
                    "package: \"byte\"),",
                    with: "package: \"byte\"),\n                .product(name: \"Standard Library Extensions Test Support\", "
                        + "package: \"standard-library-extensions\"),"
                )
            #expect(
                Lint.Rule.`test run trait`.repair(parsed)
                    == .edits([
                        .rewrite(
                            path: Path::Path(stringLiteral: relative),
                            contents: "import Standard_Library_Extensions_Test_Support\nimport Testing\n@Suite(.hang) struct A {}"
                        ),
                        .rewrite(path: "Package.swift", contents: written),
                    ])
            )
        }

        private static let written: [(manifest: Swift::String, part: Swift::String)] = [
            (
                #"let p = Package(name: "k", products: [.library(name: "Standard Library Extensions Test Support", targets: [])], targets: [.testTarget(name: "Kit Tests", dependencies: [])])"#,
                #"dependencies: [.target(name: "Standard Library Extensions Test Support")]"#
            ),
            (
                #"let p = Package(name: "k", dependencies: [], targets: [.testTarget(name: "Kit Tests")])"#,
                #"dependencies: [.package(url: "https://github.com/rule-codes/standard-library-extensions", branch: "main")], targets: [.testTarget(name: "Kit Tests", dependencies: [.product(name: "Standard Library Extensions Test Support", package: "standard-library-extensions")])])"#
            ),
            (
                #"let p = Package(name: "k", traits: ["T"], dependencies: [.package(path: "../standard-library-extensions")], targets: [.testTarget(name: "Kit Tests", dependencies: [.product(name: "A", package: "a", condition: .when(traits: ["T"]))])])"#,
                #"package: "standard-library-extensions")])])"#
            ),
        ]

        @Test(arguments: Self.written)
        func `the product of hang is written as the manifest needs it`(manifest: Swift::String, part: Swift::String) {
            guard case .written(let written) = `Testing Hang Manifest`(manifest, target: "Kit Tests") else {
                Issue.record("the manifest was not written")
                return
            }
            #expect(written.contains(part), "\(written)")
        }

        private static let gated = """
            let p = Package(
                name: "k",
                traits: [.trait(name: "Iterator"), .trait(name: "Sequence", enabledTraits: ["Iterator"]), "Shear"],
                dependencies: [.package(url: "https://github.com/rule-codes/standard-library-extensions", branch: "main")],
                targets: [
                    .testTarget(
                        name: "Kit Tests",
                        dependencies: [
                            .product(name: "Iterator", package: "iterator", condition: .when(traits: ["Sequence"])),
                        ]
                    )
                ]
            )
            """

        private static let added = ".product(name: \"Standard Library Extensions Test Support\", package: \"standard-library-extensions\""

        private static func written(
            _ manifest: Swift::String,
            beside source: Swift::String
        ) throws -> Swift::String? {
            let folder = try Lint.Source.Fixture.temporary(prefix: "test-run-trait-")
            defer { Lint.Source.Fixture.remove(folder) }
            let relative = "Tests/Kit Tests/A.swift"
            try Lint.Source.Fixture.write(manifest, to: folder + "/Package.swift")
            try Lint.Source.Fixture.write(source, to: folder + "/" + relative)
            let parsed = Lint.Source.parsed(
                from: source,
                file: Lint.Source.Name(folder + "/" + relative),
                path: Path::Path(stringLiteral: relative)
            )
            guard case .edits(let edits) = Lint.Rule.`test run trait`.repair(parsed) else { return nil }
            for case .rewrite("Package.swift", let contents) in edits { return contents }
            return manifest
        }

        @Test(arguments: [
            ("", "", ""),
            ("#if Sequence\n", "\n#endif", ", condition: .when(traits: [\"Sequence\"])"),
            ("#if Shear\n", "\n#endif", ", condition: .when(traits: [\"Shear\"])"),
            ("#if os(Linux)\n", "\n#endif", ""),
        ])
        func `the condition of the product follows the file that imports it`(
            before: Swift::String,
            after: Swift::String,
            condition: Swift::String
        ) throws {
            let source = before + "import Testing\n@Suite(.timeLimit(.minutes(1))) struct A {}" + after
            let written = try #require(try Self.written(Self.gated, beside: source))
            #expect(written.contains(Self.added + condition + ")"), "\(written)")
        }

        @Test(arguments: [
            ("", "", ""),
            ("#if Shear\n", "\n#endif", ", condition: .when(traits: [\"Sequence\", \"Shear\"])"),
            ("#if Sequence\n", "\n#endif", ", condition: .when(traits: [\"Sequence\"])"),
        ])
        func `a condition that does not cover a further file is widened for it`(
            before: Swift::String,
            after: Swift::String,
            condition: Swift::String
        ) throws {
            let taken = Self.gated.replacing(
                "dependencies: [\n                .product(",
                with: "dependencies: [\n                \(Self.added), condition: .when(traits: [\"Sequence\"])),\n                .product("
            )
            try #require(taken != Self.gated)
            let source = before + "import Testing\n@Suite(.timeLimit(.minutes(1))) struct A {}" + after
            let written = try #require(try Self.written(taken, beside: source))
            #expect(written.contains(Self.added + condition + ")"), "\(written)")
        }

        @Test func `a manifest that does not write the dependencies out is left with its reason`() {
            let manifest = "let p = Package(name: \"k\", targets: [.testTarget(name: \"Kit Tests\", dependencies: shared)])"
            guard case .refused(let reason) = `Testing Hang Manifest`(manifest, target: "Kit Tests") else {
                Issue.record("the manifest was not refused")
                return
            }
            #expect(reason.contains("not written as a list"))
        }

        @Test func `a counted test loses its time limit, as the generated suite watches it`() {
            let path: Path::Path = "Tests/Allocations/Kit/Kit Counted Tests.swift"
            let source = "#if !DEBUG\nextension Allocations {\n    @Test(.timeLimit(.minutes(1))) func a() {}\n}\n#endif"
            let parsed = Lint.Source.parsed(from: source, file: "Tests/Allocations/Kit/Kit Counted Tests.swift", path: path)
            #expect(Lint.Rule.`test run trait`.observe(parsed, .note).findings.count == 1)
            #expect(
                Lint.Rule.`test run trait`.repair(parsed)
                    == .edits([
                        .rewrite(path: path, contents: source.replacing("@Test(.timeLimit(.minutes(1)))", with: "@Test"))
                    ])
            )
        }

        @Test func `the import of hang goes before the import of Testing, with its indentation`() {
            let tree = Parser.parse(source: "#if canImport(Testing)\n    import Core\n    import Testing\n#endif\n")
            #expect(
                `Testing Hang Import`(in: tree).added(to: tree)
                    == "#if canImport(Testing)\n    import Core\n    import Standard_Library_Extensions_Test_Support\n    import Testing\n#endif\n"
            )
        }

        @Test func `a file whose target does not take the product of hang is not repaired`() {
            let path: Path::Path = "Tests/Fixture Tests/Stack Tests.swift"
            let source = "import Testing\n@Suite(.timeLimit(.minutes(1))) struct A {}"
            let parsed = Lint.Source.parsed(from: source, file: "Tests/Fixture Tests/Stack Tests.swift", path: path)
            #expect(
                Lint.Rule.`test run trait`.repair(parsed)
                    == .refused(.unsupportedSourceShape("the manifest of this test target could not be read"))
            )
        }

        @Test func `hang is no finding, and a time limit names it`() {
            func findings(_ trait: Swift::String) -> [Diagnostic.Record] {
                let parsed = Lint.Source.parsed(from: "@Suite(\(trait)) struct A {}", file: "Tests/Fixture Tests/A Tests.swift")
                return Lint.Rule.`test run trait`.observe(parsed, .note).findings
            }
            #expect(findings(".hang").isEmpty)
            #expect(findings(".timeLimit(.minutes(1))").map { $0.message.contains("`.hang`") } == [true])
        }

        @Test func `optimized is the place of a test that an optimized build alone holds`() {
            func findings(_ source: Swift::String) -> [Diagnostic.Record] {
                let parsed = Lint.Source.parsed(from: source, file: "Tests/Fixture Tests/A Tests.swift")
                return Lint.Rule.`test run trait`.observe(parsed, .note).findings
            }
            #expect(findings("@Suite(.optimized) struct A {}").isEmpty)
            #expect(findings("#if !DEBUG\n@Test func a() {}\n#endif").map { $0.message.contains("`.optimized`") } == [true])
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
