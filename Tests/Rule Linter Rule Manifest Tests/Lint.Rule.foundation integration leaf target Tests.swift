#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Manifest

    extension `Lint.Rule Tests` {
        @Suite
        struct `foundation integration leaf target Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`foundation integration leaf target Tests` {
        static func findings(
            source: Swift::String,
            file: Swift::String = "Package.swift"
        ) -> [Diagnostic
            .Record]
        {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`foundation integration leaf target`.observe(parsed, .warning).findings
        }

        static func observation(source: Swift::String) -> Lint.Rule.Observation {
            let parsed = Lint.Source.parsed(from: source, file: "Package.swift")
            return Lint.Rule.`foundation integration leaf target`.observe(parsed, .warning)
        }
    }

    extension `Lint.Rule Tests`.`foundation integration leaf target Tests`.Unit {
        @Test
        func `sanctioned shape - own leaf product, no incoming edge - is NOT flagged`() {
            let source = """
                let package = Package(
                  name: "swift-structured-queries",
                  products: [
                    .library(
                      name: "Structured Queries",
                      targets: ["Structured Queries"]
                    ),
                    .library(
                      name: "Structured Queries Foundation Integration",
                      targets: ["Structured Queries Foundation Integration"]
                    ),
                  ],
                  targets: [
                    .target(
                      name: "Structured Queries",
                      dependencies: []
                    ),
                    .target(
                      name: "Structured Queries Foundation Integration",
                      dependencies: [
                        "Structured Queries",
                      ]
                    ),
                  ]
                )
                """
            let findings = `Lint.Rule Tests`.`foundation integration leaf target Tests`.findings(source: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `a singleton executable Foundation Integration product is NOT flagged`() {
            let source = """
                let package = Package(
                  name: "x",
                  products: [
                    .library(name: "X", targets: ["X"]),
                    .executable(
                      name: "x-foundation-integration",
                      targets: ["X Foundation Integration"]
                    ),
                  ],
                  targets: [
                    .target(name: "X", dependencies: []),
                    .executableTarget(
                      name: "X Foundation Integration",
                      dependencies: ["X"]
                    ),
                  ]
                )
                """
            let findings = `Lint.Rule Tests`.`foundation integration leaf target Tests`.findings(source: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `non-manifest file is NOT scanned`() {
            let source = """
                .target(
                    name: "X Foundation Integration",
                    dependencies: []
                )
                """
            let findings = `Lint.Rule Tests`.`foundation integration leaf target Tests`.findings(
                source: source,
                file: "Sources/X/Notes.swift"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `target not named Foundation Integration is NOT flagged regardless of shape`() {
            let source = """
                let package = Package(
                  name: "x",
                  products: [
                    .library(name: "Core", targets: ["Core", "Support"])
                  ],
                  targets: [
                    .target(name: "Core", dependencies: []),
                    .target(name: "Support", dependencies: ["Core"]),
                  ]
                )
                """
            let findings = `Lint.Rule Tests`.`foundation integration leaf target Tests`.findings(source: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `empty file produces no findings`() {
            let findings = `Lint.Rule Tests`.`foundation integration leaf target Tests`.findings(source: "")
            #expect(findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`foundation integration leaf target Tests`.Unit {
        @Test
        func `Foundation Integration target folded into a shared product is flagged`() {
            let source = """
                let package = Package(
                  name: "x",
                  products: [
                    .library(
                      name: "X",
                      targets: ["X", "X Foundation Integration"]
                    )
                  ],
                  targets: [
                    .target(name: "X", dependencies: []),
                    .target(name: "X Foundation Integration", dependencies: ["X"]),
                  ]
                )
                """
            let findings = `Lint.Rule Tests`.`foundation integration leaf target Tests`.findings(source: source)
            #expect(findings.count == 1)
            if findings.count == 1 {
                #expect(findings[0].identifier == "foundation integration leaf target")
            }
        }

        @Test
        func `Foundation Integration target folded into a shared executable product is flagged`() {
            let source = """
                let package = Package(
                  name: "x",
                  products: [
                    .executable(
                      name: "x",
                      targets: ["X", "X Foundation Integration"]
                    ),
                  ],
                  targets: [
                    .executableTarget(name: "X", dependencies: []),
                    .executableTarget(name: "X Foundation Integration", dependencies: ["X"]),
                  ]
                )
                """
            let findings = `Lint.Rule Tests`.`foundation integration leaf target Tests`.findings(source: source)
            #expect(findings.count == 1)
        }

        @Test
        func `a non Foundation Integration executable product does not satisfy the leaf product`() {
            let source = """
                let package = Package(
                  name: "x",
                  products: [
                    .executable(name: "x", targets: ["X"]),
                  ],
                  targets: [
                    .executableTarget(name: "X", dependencies: []),
                    .executableTarget(name: "X Foundation Integration", dependencies: ["X"]),
                  ]
                )
                """
            let findings = `Lint.Rule Tests`.`foundation integration leaf target Tests`.findings(source: source)
            #expect(findings.count == 1)
        }

        @Test
        func `Foundation Integration target with no product at all is flagged`() {
            let source = """
                let package = Package(
                  name: "x",
                  products: [
                    .library(name: "X", targets: ["X"])
                  ],
                  targets: [
                    .target(name: "X", dependencies: []),
                    .target(name: "X Foundation Integration", dependencies: ["X"]),
                  ]
                )
                """
            let findings = `Lint.Rule Tests`.`foundation integration leaf target Tests`.findings(source: source)
            #expect(findings.count == 1)
        }

        @Test
        func `Foundation Integration target depended on by a core target is flagged`() {
            let source = """
                let package = Package(
                  name: "x",
                  products: [
                    .library(name: "X", targets: ["X"]),
                    .library(name: "X Foundation Integration", targets: ["X Foundation Integration"]),
                  ],
                  targets: [
                    .target(name: "X", dependencies: ["X Foundation Integration"]),
                    .target(name: "X Foundation Integration", dependencies: []),
                  ]
                )
                """
            let findings = `Lint.Rule Tests`.`foundation integration leaf target Tests`.findings(source: source)
            #expect(findings.count == 1)
        }

        @Test
        func `Foundation Integration executable depended on by a core target is flagged`() {
            let source = """
                let package = Package(
                  name: "x",
                  products: [
                    .library(name: "X", targets: ["X"]),
                    .executable(
                      name: "x-foundation-integration",
                      targets: ["X Foundation Integration"]
                    ),
                  ],
                  targets: [
                    .target(name: "X", dependencies: ["X Foundation Integration"]),
                    .executableTarget(name: "X Foundation Integration", dependencies: []),
                  ]
                )
                """
            let findings = `Lint.Rule Tests`.`foundation integration leaf target Tests`.findings(source: source)
            #expect(findings.count == 1)
        }

        @Test
        func `incoming edge via the dot-target spelling is flagged`() {
            let source = """
                let package = Package(
                  name: "x",
                  products: [
                    .library(name: "X", targets: ["X"]),
                    .library(name: "X Foundation Integration", targets: ["X Foundation Integration"]),
                  ],
                  targets: [
                    .target(name: "X", dependencies: [.target(name: "X Foundation Integration")]),
                    .target(name: "X Foundation Integration", dependencies: []),
                  ]
                )
                """
            let findings = `Lint.Rule Tests`.`foundation integration leaf target Tests`.findings(source: source)
            #expect(findings.count == 1)
        }

        @Test
        func `incoming edge from a Test Support target is flagged`() {
            let source = """
                let package = Package(
                  name: "x",
                  products: [
                    .library(name: "X", targets: ["X"]),
                    .library(name: "X Foundation Integration", targets: ["X Foundation Integration"]),
                  ],
                  targets: [
                    .target(name: "X", dependencies: []),
                    .target(name: "X Foundation Integration", dependencies: ["X"]),
                    .target(
                      name: "X Test Support",
                      dependencies: ["X Foundation Integration"]
                    ),
                  ]
                )
                """
            let findings = `Lint.Rule Tests`.`foundation integration leaf target Tests`.findings(source: source)
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`foundation integration leaf target Tests`.`Edge Case` {
        @Test
        func `computed product target list is unmeasured`() {
            let source = """
                let package = Package(
                  name: "x",
                  products: [.library(name: "X Foundation Integration", targets: targets)],
                  targets: [.target(name: "X Foundation Integration")]
                )
                """
            let observation = `Lint.Rule Tests`.`foundation integration leaf target Tests`.observation(
                source: source
            )
            guard case .unmeasured = observation.coverage else {
                Issue.record("computed product target list was accepted as measured")
                return
            }
        }

        @Test
        func `Foundation Integration target that is both non-leaf and depended-on reports once`() {
            let source = """
                let package = Package(
                  name: "x",
                  products: [
                    .library(name: "X", targets: ["X", "X Foundation Integration"])
                  ],
                  targets: [
                    .target(name: "X", dependencies: ["X Foundation Integration"]),
                    .target(name: "X Foundation Integration", dependencies: []),
                  ]
                )
                """
            let findings = `Lint.Rule Tests`.`foundation integration leaf target Tests`.findings(source: source)
            #expect(findings.count == 1)
        }

        @Test
        func `two independent Foundation Integration targets are tracked independently`() {
            let source = """
                let package = Package(
                  name: "x",
                  products: [
                    .library(name: "Good", targets: ["Good"]),
                    .library(
                      name: "Good Foundation Integration",
                      targets: ["Good Foundation Integration"]
                    ),
                    .library(name: "Bad", targets: ["Bad"]),
                  ],
                  targets: [
                    .target(name: "Good", dependencies: []),
                    .target(name: "Good Foundation Integration", dependencies: ["Good"]),
                    .target(name: "Bad", dependencies: []),
                    .target(name: "Bad Foundation Integration", dependencies: ["Bad"]),
                  ]
                )
                """
            let findings = `Lint.Rule Tests`.`foundation integration leaf target Tests`.findings(source: source)
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`foundation integration leaf target Tests`.`Edge Case` {
        static func observation(_ dependencies: Swift::String, name: Swift::String = "\"Kit\"") -> Lint.Rule.Observation {
            `Lint.Rule Tests`.`foundation integration leaf target Tests`.observation(
                source: """
                    extension String { static let kit: Self = "Kit Foundation Integration" }
                    extension Target.Dependency {
                        static var integration: Self { .target(name: .kit) }
                        static var clock: Self { .product(name: "Clock", package: "clock") }
                        static var loop: Self { .loop }
                    }
                    let package = Package(
                        name: "kit",
                        products: [.library(name: .kit, targets: [.kit])],
                        targets: [
                            .target(name: .kit),
                            .target(name: \(name), dependencies: \(dependencies)),
                        ]
                    )
                    """
            )
        }

        @Test(arguments: ["[.integration]", "[.target(name: .kit)]", "[.byName(name: .kit)]", "[.byName(.kit)]", "[\"Kit Foundation Integration\"]"])
        func `a target that takes the integration is an edge into it, however it is written`(dependencies: Swift::String) {
            let observation = Self.observation(dependencies)
            #expect(observation.coverage == .measured)
            #expect(observation.findings.map(\.location.line) == [11])
        }

        @Test(arguments: ["[]", "[.clock]", "[.product(name: \"Clock\", package: \"clock\")]", "[.plugin(name: \"Plug\")]", "[\"Other\"]"])
        func `any other dependency is no edge into it`(dependencies: Swift::String) {
            let observation = Self.observation(dependencies)
            #expect(observation.coverage == .measured)
            #expect(observation.findings.isEmpty)
        }

        @Test(arguments: [
            ("[\"Kit \\(name)\"]", "interpolated target dependency '\"Kit \\(name)\"'"),
            ("[.missing]", "unresolved target dependency accessor 'missing'"),
            ("[.loop]", "unresolved target dependency accessor 'loop'"),
            ("[make()]", "unhandled target dependency 'make()'"),
            ("[.make()]", "unhandled target dependency '.make()'"),
            ("[Kit.dependency]", "unhandled target dependency 'Kit.dependency'"),
            ("shared", "computed target dependencies 'shared'"),
            ("[.target(name: .missing)]", "unresolved manifest string accessor 'missing'"),
        ])
        func `a dependency the file does not spell out is unmeasured and named`(dependencies: Swift::String, shape: Swift::String) {
            #expect(Self.observation(dependencies).coverage == .unmeasured(.unsupportedSourceShape(shape)))
        }

        @Test
        func `a target or a product whose name is not known is left out`() {
            let target = Self.observation("[.integration]", name: ".missing")
            #expect(target.findings.isEmpty)
            #expect(target.coverage != .measured)
            let product = `Lint.Rule Tests`.`foundation integration leaf target Tests`.observation(
                source: """
                    let package = Package(name: "kit", products: [
                        .library(name: "Kit Foundation Integration", targets: [.missing, "Kit Foundation Integration"]),
                    ], targets: [.target(name: "Kit Foundation Integration")])
                    """
            )
            #expect(product.findings.isEmpty)
            #expect(product.coverage != .measured)
        }

        @Test
        func `a test target that takes the integration is no edge into it`() {
            let findings = `Lint.Rule Tests`.`foundation integration leaf target Tests`.findings(
                source: """
                    let package = Package(name: "kit", products: [
                        .library(name: "Kit Foundation Integration", targets: ["Kit Foundation Integration"]),
                    ], targets: [
                        .target(name: "Kit Foundation Integration"),
                        .testTarget(name: "Kit Tests", dependencies: ["Kit Foundation Integration"]),
                    ])
                    """
            )
            #expect(findings.isEmpty)
        }
    }
#endif
