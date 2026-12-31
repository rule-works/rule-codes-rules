#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import Testing

    @testable import Rule_Linter_Rule_Structure

    extension `Lint.Rule Tests` {
        @Suite
        struct `bare file name Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
        }
    }

    extension `Lint.Rule Tests`.`bare file name Tests` {
        static let text = "extension Text { static func parse() {} }"

        static func proposal(_ file: String, files: [String: String] = [:]) -> Lint.Rule.Repair.Proposal {
            `Lint.Rule Tests`.`file shape fix Tests`.proposal(.`bare file name`, text, file: file, files: files)
        }
    }

    extension `Lint.Rule Tests`.`bare file name Tests`.Unit {
        @Test(arguments: [
            ("Sources/X/Text.`parse`.swift", "Sources/X/Text.parse.swift"),
            ("Sources/X/ISO.`32000`.Text.swift", "Sources/X/ISO.32000.Text.swift"),
            ("Tests/X Tests/Text.`parse` Tests.swift", "Tests/X Tests/Text.parse Tests.swift"),
        ])
        func `the repair takes the backticks out`(file: String, bare: String) {
            #expect(
                `Lint.Rule Tests`.`bare file name Tests`.proposal(file)
                    == .edits([.move(from: Path::Path(stringLiteral: file), to: Path::Path(stringLiteral: bare))])
            )
        }

        @Test
        func `the repair never makes two names that clash`() {
            let proposal = `Lint.Rule Tests`.`bare file name Tests`.proposal(
                "Sources/X/Text.`parse`.swift",
                files: ["Sources/X/Parse/Text.Parse.swift": "extension Text { struct Parse {} }"]
            )
            #expect(proposal == .unchanged)
        }
    }

    extension `Lint.Rule Tests`.`bare file name Tests`.`Edge Case` {
        @Test
        func `a clash is judged within the targets of the manifest`() throws {
            let manifest = """
                // swift-tools-version: 6.2
                import PackageDescription

                let package = Package(
                    name: "x",
                    targets: [
                        .testTarget(name: "A", path: "Tests/Allocations/A"),
                        .testTarget(name: "B", path: "Tests/Allocations/B"),
                    ]
                )
                """
            let root = try `Lint.Rule Tests`.`file shape fix Tests`.package(["Package.swift": manifest])
            func proposal(beside other: String) -> Lint.Rule.Repair.Proposal {
                `Lint.Rule Tests`.`file shape fix Tests`.proposal(
                    .`bare file name`,
                    "struct Value {}",
                    file: "Tests/Allocations/A/Text.`parse`.swift",
                    files: [other: "struct Value {}"],
                    root: root
                )
            }
            #expect(proposal(beside: "Tests/Allocations/A/Deep/Text.Parse.swift") == .unchanged)
            #expect(proposal(beside: "Tests/Allocations/B/Text.Parse.swift") != .unchanged)
        }
    }

    extension `Lint.Rule Tests`.`bare file name Tests`.`Edge Case` {
        static func findings(_ file: String, files: [String: String] = [:]) -> [Diagnostic.Record] {
            let control = Lint.Rule.Control(
                id: "probe",
                source: "struct Value {}",
                path: Path::Path(stringLiteral: file),
                expectation: .clean,
                files: Dictionary(uniqueKeysWithValues: files.map { (Path::Path(stringLiteral: $0.key), $0.value) })
            )
            let index = control.index(tree: Parser.parse(source: "struct Value {}")) { Parser.parse(source: $0) }
            let parsed = Lint.Source.parsed(
                from: "struct Value {}",
                file: Lint.Source.Name(file),
                path: Path::Path(stringLiteral: file),
                index: index
            )
            return Lint.Rule.`bare file name`.observe(parsed, .error).findings
        }

        @Test
        func `a name with backticks is a finding in sources and in tests, and nowhere else`() {
            #expect(Self.findings("Sources/X/Text.`parse`.swift").count == 1)
            #expect(Self.findings("Tests/X Tests/Text.`parse` Tests.swift").count == 1)
            #expect(Self.findings("Scripts/Text.`parse`.swift").isEmpty)
            #expect(Self.findings("Sources/X/Text.`parse`.md").isEmpty)
            #expect(Self.findings("Sources/X/Text.parse.swift").isEmpty)
        }

        @Test
        func `two names of one target that differ in capitals are a finding that names the other`() {
            let other = ["Sources/X/Deep/text.PARSE.swift": "struct Other {}"]
            let findings = Self.findings("Sources/X/Text.parse.swift", files: other)
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("Sources/X/Deep/text.PARSE.swift") == true)
            #expect(Self.findings("Sources/Y/Text.parse.swift", files: other).isEmpty)
        }

        @Test(arguments: ["Sources/X/Text.parse.swift", "Scripts/Text.`parse`.swift"])
        func `the repair leaves a bare name and a file outside sources and tests`(file: String) {
            #expect(`Lint.Rule Tests`.`bare file name Tests`.proposal(file) == .unchanged)
        }
    }
#endif
