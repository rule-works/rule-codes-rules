#if Command
    import Foundation
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Rule_Linter_Rule_Product
    import Testing

    extension `Lint.Rule Tests` {
        @Suite
        struct `contract route Tests` {}
    }

    extension `Lint.Rule Tests`.`contract route Tests` {
        static let manifest = """
            let package = Package(name: "census", targets: [
                .target(name: "Census"),
                .target(name: "Census API", dependencies: ["Census"]),
                .target(name: "Census Remote", dependencies: ["Census", "Census API"]),
            ])
            """

        static let contract = """
            extension Census {
                @Interface
                public struct Directory: Directory.Interface, Sendable {
                    public protocol Interface {
                        func home(_ language: Language) async throws(Absence) -> Home
                        func party(id: Slug) async throws(Absence) -> Party
                        func labels() async throws(Absence) -> [Label]
                        func pinned() async -> Census.Directory
                    }
                }
                @Interface
                public struct Clock: Clock.Interface, Sendable {
                    public protocol Interface {
                        func now() async -> Instant
                    }
                }
            }
            """

        static let routes = """
            extension Census.Directory: HTTP.Routable {
                public static var router: some HTTP.Router.`Protocol`<Call> {
                    Optic.Case.Coder(Call.cases.party.prism, Call.cases.party.fold, absent: .mismatch) {
                        .post
                    }
                }
            }
            """

        static let remote = """
            extension Census.Directory {
                public init(remote client: HTTP.Client) { fatalError() }
            }
            """

        static func findings(files: [Swift::String: Swift::String]) throws -> [Diagnostic.Record] {
            let root = FileManager.default.temporaryDirectory.appendingPathComponent("contract-route-\(UUID().uuidString)").path
            defer { try? FileManager.default.removeItem(atPath: root) }
            let path = "Sources/Census/Census.Directory.swift"
            for (relative, text) in files.merging([path: contract], uniquingKeysWith: { $1 }) {
                let url = URL(fileURLWithPath: root + "/" + relative)
                try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
                try Data(text.utf8).write(to: url)
            }
            let parsed = Lint.Source.parsed(from: contract, file: Lint.Source.Name(root + "/" + path), path: Path::Path(stringLiteral: path))
            return Lint.Rule.`contract route`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`contract route Tests` {
        @Test
        func `each operation of a contract the remote answers with no route in the api is flagged`() throws {
            let findings = try Self.findings(files: [
                "Package.swift": Self.manifest,
                "Sources/Census API/Census.Directory+HTTP.Routable.swift": Self.routes,
                "Sources/Census Remote/Census.Directory.swift": Self.remote,
            ])
            #expect(findings.map(\.location.line) == [5, 7])
            #expect(findings.first?.message.contains("`Directory.home` has no route in `Census API`") == true)
        }

        @Test
        func `a contract whose router is derived needs no route case`() throws {
            let findings = try Self.findings(files: [
                "Package.swift": Self.manifest,
                "Sources/Census API/Census.Directory+HTTP.Interface.swift": "extension Census.Directory: HTTP.Interface {}",
                "Sources/Census Remote/Census.Directory.swift": Self.remote,
            ])
            #expect(findings.isEmpty)
        }

        @Test
        func `a contract the remote does not answer is not flagged`() throws {
            let findings = try Self.findings(files: [
                "Package.swift": Self.manifest,
                "Sources/Census API/Census.Directory+HTTP.Routable.swift": Self.routes,
                "Sources/Census Remote/Census.Other.swift": "extension Census.Other {}",
            ])
            #expect(findings.isEmpty)
        }

        @Test
        func `a product without a remote is not flagged`() throws {
            let manifest = """
                let package = Package(name: "census", targets: [.target(name: "Census"), .target(name: "Census API")])
                """
            let findings = try Self.findings(files: [
                "Package.swift": manifest,
                "Sources/Census API/Census.Directory+HTTP.Routable.swift": Self.routes,
            ])
            #expect(findings.isEmpty)
        }

        @Test
        func `every operation is flagged when the api routes none of the contract`() throws {
            let findings = try Self.findings(files: [
                "Package.swift": Self.manifest,
                "Sources/Census API/JSON.Body.swift": "struct Body {}",
                "Sources/Census Remote/Census.Directory.swift": Self.remote,
            ])
            #expect(findings.count == 3)
        }

        @Test
        func `a call without a route is flagged when a remote sends its client`() throws {
            let observation = try Lint.Rule.`contract route`.observation(
                """
                @Interface public struct Directory { public protocol Interface { func home() async; func party(id: Int) async; func other() async -> Kit.Directory; func me() async -> Self; var x: Int { get } }
                 public protocol Else { func no() } }
                @Interface public struct DirectoryStore { public protocol Interface { func home() async } }
                public struct Plain { public protocol Interface { func home() async } }
                @Interface public struct Clock { public protocol Interface { func now() async } }
                @Interface public struct ClockClient { public protocol Interface { func now() async } }
                @Interface public struct Made { public protocol Interface { func now() async } }
                """,
                at: "Sources/Census/A.swift",
                beside: [
                    "Package.swift": """
                    let package = Package(name: "census", targets: [.target(name: "Census"), .target(name: "Census API"), .target(name: "Census Remote")])
                    """,
                    "Sources/Census API/A.swift": """
                    extension Census.Directory: HTTP.Routable { static var router: R { a(Call.cases.party.prism); cases(x); b(cases) } }
                    extension Census.Directory { static var other: R { a(Call.cases.home.prism) } }
                    extension Census.Made: HTTP.Interface {}
                    struct X { extension Directory: HTTP.Routable { let y = Call.cases.home } }
                    """,
                    "Sources/Census Remote/A.swift": """
                    extension Census.Directory {}
                    extension Made {}
                    """,
                ]
            )
            #expect(observation.applicability == .applicable)
            #expect(
                observation.findings.differing(from: [
                    (6, "`ClockClient.now` has no route in `Census API`")
                ]) == []
            )
        }

        @Test
        func `every call lacks a route when no target declares routes`() throws {
            let observation = try Lint.Rule.`contract route`.observation(
                """
                @Interface public struct Directory { public protocol Interface { func home() async } }
                """,
                at: "Sources/Census/A.swift",
                beside: [
                    "Package.swift": """
                    let package = Package(name: "census", targets: [.target(name: "Census"), .target(name: "Census Remote")])
                    """,
                    "Sources/Census Remote/A.swift": """
                    extension Directory {}
                    """,
                ]
            )
            #expect(observation.applicability == .applicable)
            #expect(
                observation.findings.differing(from: [
                    (1, "`Directory.home` has no route in `Census API`")
                ]) == []
            )
        }

        @Test
        func `without a remote no route is needed`() throws {
            let observation = try Lint.Rule.`contract route`.observation(
                """
                @Interface public struct Directory { public protocol Interface { func home() async } }
                """,
                at: "Sources/Census/A.swift",
                beside: [
                    "Package.swift": """
                    let package = Package(name: "census", targets: [.target(name: "Census")])
                    """
                ]
            )
            #expect(observation.applicability == .inapplicable)
        }

        @Test
        func `the remote itself is not measured`() throws {
            let observation = try Lint.Rule.`contract route`.observation(
                """
                @Interface public struct Directory { public protocol Interface { func home() async } }
                """,
                at: "Sources/Census Remote/A.swift",
                beside: [
                    "Package.swift": """
                    let package = Package(name: "census", targets: [.target(name: "Census"), .target(name: "Census Remote")])
                    """
                ]
            )
            #expect(observation.applicability == .inapplicable)
        }
    }
#endif
