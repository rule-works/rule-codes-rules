#if Command
    import Lint
    import Lint_Place
    import Rule_Linter_Rule_Product
    import Testing
    import Text

    extension `Lint.Rule Tests` {
        @Suite
        struct `heavy dependency Tests` {
            @Test
            func `a driver, a server bridge and a system library in a root are flagged`() {
                let findings = Lint.Rule.`heavy dependency`.findings(
                    """
                    let package = Package(
                        name: "census",
                        targets: [
                            .target(name: "Census Store", dependencies: [.product(name: "SQLite", package: "sqlite")]),
                            .target(name: "Census Site", dependencies: [.product(name: "HTTP Server Hummingbird", package: "http-server")]),
                            .systemLibrary(name: "CSQLite"),
                            .target(name: "Census", dependencies: [.product(name: "SQL", package: "sql")]),
                            .testTarget(name: "Census Store Tests", dependencies: [.product(name: "SQLite", package: "sqlite")]),
                        ]
                    )
                    """,
                    at: "Package.swift"
                )
                #expect(findings.map(\.location.line) == [4, 5, 6])
                #expect(findings.first?.message.contains("`Census Store` links `SQLite` of `sqlite`") == true)
            }

            @Test
            func `a leaf is not judged`() {
                let observation = Lint.Rule.`heavy dependency`.observation(
                    """
                    let package = Package(
                        name: "census-server",
                        dependencies: [.package(name: "census", path: "..")],
                        targets: [.target(name: "Census Server", dependencies: [.product(name: "PostgreSQL", package: "postgresql")])]
                    )
                    """,
                    at: "census-server/Package.swift"
                )
                #expect(observation.applicability == .inapplicable)
            }

            @Test
            func `test support in a shipped root target is flagged, in a test support target it is not`() {
                let findings = Lint.Rule.`heavy dependency`.findings(
                    """
                    let package = Package(
                        name: "nl.census",
                        targets: [
                            .target(name: "NL Census", dependencies: [.product(name: "Census Test Support", package: "census")]),
                            .target(name: "NL Census Site", dependencies: ["NL Census Test Support"]),
                            .target(name: "NL Census Test Support", dependencies: [.product(name: "Census Test Support", package: "census")]),
                            .testTarget(name: "NL Census Tests", dependencies: ["NL Census Test Support"]),
                        ]
                    )
                    """,
                    at: "Package.swift"
                )
                #expect(findings.map(\.location.line) == [4, 5])
                #expect(findings.last?.message.contains("`NL Census Site` links `NL Census Test Support`") == true)
            }

            @Test
            func `every package of the nio and hummingbird families is heavy`() {
                let findings = Lint.Rule.`heavy dependency`.findings(
                    """
                    let package = Package(
                        name: "census",
                        targets: [
                            .target(name: "Census Mail", dependencies: [.product(name: "NIOIMAP", package: "swift-nio-imap")]),
                            .target(name: "Census Socket", dependencies: [.product(name: "HummingbirdWSClient", package: "hummingbird-websocket-client")]),
                        ]
                    )
                    """,
                    at: "Package.swift"
                )
                #expect(findings.count == 2)
            }

            @Test
            func `a root links no heavy package, no test support and no heavy trait`() {
                let observation = Lint.Rule.`heavy dependency`.observation(
                    """
                    let package = Package(name: "census", dependencies: [
                     .package(url: "https://github.com/a/Census-Kit.git", branch: "main", traits: ["Census", "SQLite"]),
                     .package(url: "https://github.com/a/other", branch: "main", traits: ["Swift-NIO"]),
                     .package(path: "../near", traits: [.trait(name: "GRDB")]),
                     .package(name: "near", traits: ["Vapor"]),
                     .package(url: address, traits: ["Vapor"]),
                     .other(url: "https://github.com/a/near", traits: ["Vapor"]), .package(url: "https://github.com/a/named", traits: [vapor, .nio]),
                    ], targets: [
                     .target(name: "Census", dependencies: [
                      .product(name: "Kit", package: "census-kit"), .product(name: "Near", package: "near"),
                      .product(name: "Kit Test Support", package: "census-kit"), "Census Test Support",
                      .product(name: "GRDB", package: "GRDB.swift"),
                      .product(name: "NIOCore", package: "swift-nio"), .product(name: "Hummingbird", package: "hummingbird"),
                      .product(name: "HTTP Server Hummingbird", package: "http-server"), .product(name: "HTTP Server", package: "http-server"),
                     ]),
                     .target(name: "Census Test Support", dependencies: [.product(name: "Kit Test Support", package: "census-kit")]),
                     .testTarget(name: "Census Tests", dependencies: ["Census Test Support", .product(name: "Other", package: "other")]),
                     .systemLibrary(name: "CThing"),
                     .target(name: "Test Support"),
                     .target(name: "Census Core", dependencies: ["Census"]),
                    ])
                    """,
                    at: "Package.swift"
                )
                #expect(observation.applicability == .applicable)
                #expect(
                    observation.findings.differing(from: [
                        (11, "`Census` links `Kit Test Support` of `census-kit`"),
                        (11, "`Census` links `Census Test Support`"),
                        (12, "`Census` links `GRDB` of `GRDB.swift`"),
                        (13, "`Census` links `NIOCore` of `swift-nio`"),
                        (13, "`Census` links `Hummingbird` of `hummingbird`"),
                        (14, "`Census` links `HTTP Server Hummingbird` of `http-server`"),
                        (18, "`CThing` is a system library"),
                        (2, "The root asks `census-kit` for its trait `SQLite`, which every consumer then resolves"),
                        (4, "The root asks `near` for its trait `GRDB`, which every consumer then resolves"),
                    ]) == []
                )
            }

            @Test
            func `a leaf that names its root may link a heavy package`() {
                let observation = Lint.Rule.`heavy dependency`.observation(
                    """
                    let package = Package(name: "census-server", dependencies: [.package(name: "census", path: "..")], targets: [
                     .target(name: "Census Server", dependencies: [.product(name: "NIOCore", package: "swift-nio")])])
                    """,
                    at: "Package.swift"
                )
                #expect(observation.applicability == .inapplicable)
            }

            @Test
            func `a nested package may link a heavy package`() {
                let observation = Lint.Rule.`heavy dependency`.observation(
                    """
                    let package = Package(name: "census-server", targets: [
                     .target(name: "Census Server", dependencies: [.product(name: "NIOCore", package: "swift-nio")])])
                    """,
                    at: "census-server/Package.swift"
                )
                #expect(observation.applicability == .inapplicable)
            }
        }
    }
#endif
