#if Command
    import Lint
    import Lint_Place
    import Rule_Linter_Rule_Product
    import Testing

    extension `Lint.Rule Tests` {
        @Suite
        struct `shell store Tests` {
            @Test
            func `each shell target that depends on a store is flagged, and its tests are not`() {
                let findings = Lint.Rule.`shell store`.findings(
                    """
                    let package = Package(name: "census-cli", dependencies: [.package(name: "census", path: "..")], targets: [
                        .target(name: "Census CLI", dependencies: [
                            .product(name: "Census", package: "census"),
                            .product(name: "Census Store", package: "census"),
                        ]),
                        .testTarget(name: "Census CLI Tests", dependencies: [.product(name: "Census Store", package: "census")]),
                    ])
                    """,
                    at: "census-cli/Package.swift"
                )
                #expect(findings.map(\.location.line) == [4])
                #expect(findings.first?.message.contains("`Census CLI` depends on `Census Store`") == true)
            }

            @Test
            func `the root's command and mcp are shells, and its use case and test support are not`() {
                let findings = Lint.Rule.`shell store`.findings(
                    """
                    let package = Package(name: "census", targets: [
                        .target(name: "Census MCP", dependencies: ["Census Store"]),
                        .target(name: "Census Survey", dependencies: ["Census Store"]),
                        .target(name: "Census Test Support", dependencies: ["Census Store"]),
                        .target(name: "Store", dependencies: ["Census Store"]),
                    ])
                    """,
                    at: "Package.swift"
                )
                #expect(findings.map(\.location.line) == [2])
            }

            @Test
            func `the store and the test support of a leaf are no shell targets`() {
                let findings = Lint.Rule.`shell store`.findings(
                    """
                    let package = Package(name: "census-cli", dependencies: [.package(name: "census", path: "..")], targets: [
                        .target(name: "Census Test Support", dependencies: [.product(name: "Census Store", package: "census")]),
                        .target(name: "Census Local Store", dependencies: [.product(name: "Census Store", package: "census")]),
                        .target(name: "Census CLI", dependencies: [.product(name: "Census Store", package: "census")]),
                    ])
                    """,
                    at: "census-cli/Package.swift"
                )
                #expect(findings.map(\.location.line) == [4])
            }

            @Test
            func `a film leaf is no shell`() {
                let findings = Lint.Rule.`shell store`.findings(
                    """
                    let package = Package(name: "census-film", dependencies: [.package(name: "census", path: "..")], targets: [
                        .target(name: "Census Film", dependencies: [.product(name: "Census Store", package: "census")]),
                    ])
                    """,
                    at: "census-film/Package.swift"
                )
                #expect(findings.isEmpty)
            }
            @Test
            func `a server or app leaf that opens the database over its driver composes the store`() {
                let server = Lint.Rule.`shell store`.findings(
                    """
                    let package = Package(name: "noticeboard-server", dependencies: [.package(name: "noticeboard", path: "..")], targets: [
                        .target(name: "Noticeboard Server", dependencies: [
                            .product(name: "Noticeboard Store", package: "noticeboard"),
                            .product(name: "PostgreSQL", package: "postgresql"),
                        ]),
                        .executableTarget(name: "noticeboard-server", dependencies: [.target(name: "Noticeboard Server")]),
                    ])
                    """,
                    at: "noticeboard-server/Package.swift"
                )
                let app = Lint.Rule.`shell store`.findings(
                    """
                    let package = Package(name: "noticeboard-app", dependencies: [.package(name: "noticeboard", path: "..")], targets: [
                        .target(name: "Noticeboard App", dependencies: [
                            .product(name: "Noticeboard Store", package: "noticeboard"),
                            .product(name: "SQLite", package: "sqlite"),
                        ]),
                        .target(name: "Noticeboard SwiftUI", dependencies: [.product(name: "Noticeboard Store", package: "noticeboard")]),
                    ])
                    """,
                    at: "noticeboard-app/Package.swift"
                )
                #expect(server.isEmpty)
                #expect(app.map(\.location.line) == [6])
            }

            @Test
            func `a command line leaf or a root shell with a driver still calls the store`() {
                let cli = Lint.Rule.`shell store`.findings(
                    """
                    let package = Package(name: "census-cli", dependencies: [.package(name: "census", path: "..")], targets: [
                        .target(name: "Census CLI", dependencies: [
                            .product(name: "Census Store", package: "census"), .product(name: "SQLite", package: "sqlite"),
                        ]),
                    ])
                    """,
                    at: "census-cli/Package.swift"
                )
                let root = Lint.Rule.`shell store`.findings(
                    """
                    let package = Package(name: "census", targets: [
                        .target(name: "Census Server", dependencies: ["Census Store", .product(name: "PostgreSQL", package: "postgresql")]),
                    ])
                    """,
                    at: "Package.swift"
                )
                #expect(cli.map(\.location.line) == [3])
                #expect(root.map(\.location.line) == [2])
            }

            @Test
            func `a shell in the root that depends on a store is flagged`() {
                let observation = Lint.Rule.`shell store`.observation(
                    """
                    let package = Package(name: "census", targets: [
                     .target(name: "Census App", dependencies: ["Census Store"]),
                     .target(name: "Server"),
                     .target(name: "Command", dependencies: ["Store", "Census"]),
                     .target(name: "Store", dependencies: ["Census Store"]),
                    ])
                    """,
                    at: "Package.swift"
                )
                #expect(observation.applicability == .applicable)
                #expect(
                    observation.findings.differing(from: [
                        (2, "`Census App` depends on `Census Store`"),
                        (4, "`Command` depends on `Store`"),
                    ]) == []
                )
            }

            @Test
            func `only the target that links the database driver may hold the store`() {
                let observation = Lint.Rule.`shell store`.observation(
                    """
                    let package = Package(name: "census_server", dependencies: [.package(name: "census", path: "..")], targets: [
                     .target(name: "Census Server", dependencies: ["Census Store", .product(name: "PostgreSQL", package: "postgresql")]),
                     .target(name: "Census Page", dependencies: ["Census Store"]),
                     .target(name: "Census Plain"),
                    ])
                    """,
                    at: "census_server/Package.swift"
                )
                #expect(observation.applicability == .applicable)
                #expect(
                    observation.findings.differing(from: [
                        (3, "`Census Page` depends on `Census Store`")
                    ]) == []
                )
            }

            @Test
            func `a package without a literal name has no store of its own`() {
                let observation = Lint.Rule.`shell store`.observation(
                    """
                    let package = Package(name: name, dependencies: [.package(name: "census", path: "..")], targets: [.target(name: "Census Page", dependencies: ["Census Store"])])
                    """,
                    at: "census-server/Package.swift"
                )
                #expect(observation.applicability == .applicable)
                #expect(observation.findings.map(\.message) == [])
            }
        }
    }
#endif
