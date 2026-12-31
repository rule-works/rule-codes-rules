#if Command
    import Foundation
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Rule_Linter_Rule_Product
    import Testing

    @Suite
    struct `Lint.Rule.area direction Tests` {}

    extension `Lint.Rule.area direction Tests` {
        static let manifest = """
            let areas = ["Party", "Offering", "Account", "Issue"]
            let package = Package(name: "census", targets: [.target(name: "Census")])
            """

        static func findings(
            _ source: Swift::String,
            at path: Swift::String,
            files: [Swift::String: Swift::String]
        ) throws -> [Diagnostic.Record] {
            let root = FileManager.default.temporaryDirectory.appendingPathComponent("area-direction-\(UUID().uuidString)").path
            defer { try? FileManager.default.removeItem(atPath: root) }
            for (relative, text) in files.merging([path: source], uniquingKeysWith: { $1 }) {
                let url = URL(fileURLWithPath: root + "/" + relative)
                try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                try Data(text.utf8).write(to: url)
            }
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(root + "/" + path), path: Path::Path(stringLiteral: path))
            return Lint.Rule.`area direction`.observe(parsed, .warning).findings
        }

        @Test
        func `the areas are read from the manifest of the product`() throws {
            let findings = try Self.findings(
                "extension Census.Offering {\n    var party: Census.Party? { nil }\n    var issue: Census.Issue? { nil }\n}",
                at: "Sources/Census/Census.Offering.swift",
                files: ["Package.swift": Self.manifest]
            )
            #expect(findings.map(\.location.line) == [3])
            #expect(findings.first?.message.contains("before `Census.Issue`") == true)
        }

        @Test
        func `the file of the root itself is of no area`() throws {
            let findings = try Self.findings(
                "extension Census {\n    var issue: Census.Issue? { nil }\n}",
                at: "Sources/Census/Census.swift",
                files: ["Package.swift": Self.manifest]
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `a leaf package takes the areas of the product it wraps`() throws {
            let findings = try Self.findings(
                "extension Census.Party {\n    func issue() -> Census.Issue.ID { .init() }\n}",
                at: "census-server/Sources/Census Server/Census.Party+Server.swift",
                files: ["Package.swift": Self.manifest, "census-server/Package.swift": ".package(path: \"..\")"]
            )
            #expect(findings.map(\.location.line) == [2])
        }

        @Test
        func `a product that declares no areas has no direction`() throws {
            let findings = try Self.findings(
                "extension Census.Party { var issue: Census.Issue? { nil } }",
                at: "Sources/Census/Census.Party.swift",
                files: ["Package.swift": "let package = Package(name: \"census\")"]
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `the controls hold`() {
            for outcome in Lint.Rule.`area direction`.outcomes() {
                #expect(outcome.holds, "\(outcome)")
            }
        }

        @Test
        func `every reference to an area declared later is flagged, however it is written`() throws {
            let observation = try Lint.Rule.`area direction`.observation(
                """
                extension Census.Party {
                    var a: Census.Issue { Census.Issue() }
                    var b: Rule.Census.Issue { Rule.Census.Issue.first }
                    var c: Census.Party { Census.Party() }
                    var d: Other.Issue { Other.Issue() }
                    var e: Offering { Offering() }
                    var f: Issue { x.Issue }
                }
                """,
                at: "Sources/Census/Census.Party.swift",
                beside: [
                    "Package.swift": """
                    import PackageDescription
                    let other = 1, name = areas
                    let areas = ["Party", "Offering", "Issue"]
                    """
                ]
            )
            #expect(observation.applicability == .applicable)
            #expect(
                observation.findings.differing(from: [
                    (2, "This file is of `Census.Party`, which comes before `Census.Issue`"),
                    (2, "This file is of `Census.Party`, which comes before `Census.Issue`"),
                    (3, "This file is of `Census.Party`, which comes before `Census.Issue`"),
                    (3, "This file is of `Census.Party`, which comes before `Census.Issue`"),
                    (6, "This file is of `Census.Party`, which comes before `Census.Offering`"),
                    (6, "This file is of `Census.Party`, which comes before `Census.Offering`"),
                    (7, "This file is of `Census.Party`, which comes before `Census.Issue`"),
                ]) == []
            )
        }

        @Test
        func `a name that the file declares is not the area of the same name`() throws {
            let observation = try Lint.Rule.`area direction`.observation(
                """
                struct Offering {}
                enum Issue {}
                class Account {}
                actor Shelf {}
                protocol Reader {}
                typealias Writer = Int
                func f<Maker>(_ a: Offering, _ b: Issue, _ c: Account, _ d: Shelf, _ e: Reader, _ f: Writer, _ g: Maker, _ h: Closer) {}
                """,
                at: "Sources/Census/Census.Party.swift",
                beside: [
                    "Package.swift": """
                    let areas = ["Party", "Offering", "Issue", "Account", "Shelf", "Reader", "Writer", "Maker", "Closer"]
                    """
                ]
            )
            #expect(observation.applicability == .applicable)
            #expect(
                observation.findings.differing(from: [
                    (7, "This file is of `Census.Party`, which comes before `Census.Closer`")
                ]) == []
            )
        }

        @Test
        func `the direction is measured in Swift only`() throws {
            let observation = try Lint.Rule.`area direction`.observation(
                """
                extension Census.Party { var a: Census.Issue { x } }
                """,
                at: "Sources/Census/Census.Party.md",
                beside: [
                    "Package.swift": """
                    let areas = ["Party", "Issue"]
                    """
                ]
            )
            #expect(observation.applicability == .inapplicable)
        }

        @Test
        func `a file of no area is not measured`() throws {
            let observation = try Lint.Rule.`area direction`.observation(
                """
                extension Census.Home { var a: Census.Issue { x } }
                """,
                at: "Sources/Census/Census.Home.swift",
                beside: [
                    "Package.swift": """
                    let areas = ["Party", "Issue"]
                    """
                ]
            )
            #expect(observation.applicability == .inapplicable)
        }

        @Test
        func `a leaf whose root states no areas is not measured`() throws {
            let observation = try Lint.Rule.`area direction`.observation(
                """
                extension Census.Party { var a: Census.Issue { x } }
                """,
                at: "Sources/Census/Census.Party.swift",
                beside: [
                    "Package.swift": """
                    let package = Package(name: "a", dependencies: [.package(path: "..")])
                    """
                ]
            )
            #expect(observation.applicability == .inapplicable)
        }

        @Test
        func `a leaf takes the areas of its root`() throws {
            let observation = try Lint.Rule.`area direction`.observation(
                """
                extension Census.Party { var a: Census.Issue { x } }
                """,
                at: "Sources/Census Server/Census.Party+Server.swift",
                in: "leaf",
                beside: [
                    "leaf/Package.swift": """
                    let package = Package(name: "a", dependencies: [.package(path: "..")])
                    """,
                    "Package.swift": """
                    let areas = ["Party", "Issue"]
                    """,
                ]
            )
            #expect(observation.applicability == .applicable)
            #expect(
                observation.findings.differing(from: [
                    (1, "This file is of `Census.Party`, which comes before `Census.Issue`")
                ]) == []
            )
        }
    }
#endif
