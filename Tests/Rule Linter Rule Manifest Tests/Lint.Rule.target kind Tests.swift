#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing
    import Text

    @testable import Rule_Linter_Rule_Manifest

    extension `Lint.Rule Tests` {
        @Suite
        struct `target kind Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
        }
    }

    extension `Lint.Rule Tests`.`target kind Tests` {
        static func observation(_ source: Swift::String) -> Lint.Rule.Observation {
            Lint.Rule.`target kind`.observe(Lint.Source.parsed(from: source, file: "Package.swift"), .warning)
        }
    }

    extension `Lint.Rule Tests`.`target kind Tests`.Unit {
        @Test
        func `a system library not named Shims is flagged`() {
            let observation = `Lint.Rule Tests`.`target kind Tests`.observation(
                """
                let package = Package(
                    name: "swift-owner",
                    products: [.library(name: "Owner", targets: ["Owner"])],
                    targets: [
                        .target(name: "Owner", dependencies: ["CZlib"]),
                        .systemLibrary(name: "CZlib"),
                    ]
                )
                """
            )
            #expect(observation.findings.count == 1)
            #expect(observation.findings.first?.location.line == 6)
            #expect(observation.findings.first?.message.contains("`CZlib` is a C target") == true)
        }

        @Test
        func `a dynamic product and a vended executable without a trait are each flagged`() {
            let observation = `Lint.Rule Tests`.`target kind Tests`.observation(
                """
                let package = Package(
                    name: "swift-owner",
                    products: [
                        .library(name: "Owner", type: .dynamic, targets: ["Owner"]),
                        .executable(name: "owner", targets: ["Owner Tool"]),
                    ],
                    targets: [.target(name: "Owner"), .executableTarget(name: "Owner Tool")]
                )
                """
            )
            #expect(observation.findings.count == 2)
            #expect(observation.findings.map(\.location.line) == [4, 5])
        }

        static func command(
            _ dependencies: Swift::String,
            target: Swift::String = "Owner CLI",
            library: Swift::String = ""
        ) -> Lint.Rule.Observation {
            `Lint.Rule Tests`.`target kind Tests`.observation(
                """
                let package = Package(
                    name: "swift-owner",
                    products: [
                        .library(name: "Owner", targets: ["Owner"]),
                        .executable(name: "owner", targets: ["\(target)"]),
                    ],
                    traits: ["Command"],
                    targets: [
                        .target(name: "Owner", dependencies: [\(library)]),
                        .executableTarget(name: "\(target)", dependencies: [\(dependencies)]),
                    ]
                )
                """
            )
        }

        static let parser = #".product(name: "ArgumentParser", package: "swift-argument-parser")"#

        static let gatedParser =
            #".product(name: "ArgumentParser", package: "swift-argument-parser", condition: .when(traits: ["Command"]))"#

        @Test
        func `a command behind a trait is clean`() {
            let observation = Self.command(#""Owner", "# + Self.gatedParser)
            #expect(observation.findings.isEmpty)
            #expect(observation.applicability == .applicable)
        }

        @Test
        func `a dependency the library also uses needs no trait in the command`() {
            let observation = Self.command(
                Self.parser + #", .target(name: "Owner", condition: .when(traits: ["Command"]))"#,
                library: Self.parser
            )
            #expect(observation.findings.isEmpty)
        }

        @Test
        func `a command without a trait is flagged`() {
            #expect(Self.command(#""Owner", "# + Self.parser).findings.map(\.location.line) == [5])
            #expect(Self.command(#""Owner""#).findings.count == 1)
        }

        @Test
        func `a command with one dependency outside the trait is flagged`() {
            let ungated = #", .product(name: "Path", package: "path")"#
            #expect(Self.command(Self.gatedParser + ungated).findings.count == 1)
        }

        @Test
        func `a fixture that a product vends is flagged`() {
            let observation = Self.command(Self.gatedParser, target: "Owner Fixture")
            #expect(observation.findings.map(\.location.line) == [5])
        }

        @Test
        func `a static library product and a fixture executable are clean`() {
            let observation = `Lint.Rule Tests`.`target kind Tests`.observation(
                """
                let package = Package(
                    name: "swift-owner",
                    products: [.library(name: "Owner", type: .static, targets: ["Owner"])],
                    targets: [
                        .target(name: "Owner"),
                        .target(name: "Owner Shims", cSettings: [.define("OWNER")]),
                        .executableTarget(name: "Owner Fixture"),
                    ]
                )
                """
            )
            #expect(observation.findings.isEmpty)
            #expect(observation.applicability == .applicable)
        }
    }

    extension `Lint.Rule Tests`.`target kind Tests`.`Edge Case` {
        @Test
        func `a package with no library product is not judged`() {
            let observation = `Lint.Rule Tests`.`target kind Tests`.observation(
                """
                let package = Package(
                    name: "owner",
                    products: [.executable(name: "owner", targets: ["Owner"])],
                    targets: [.executableTarget(name: "Owner")]
                )
                """
            )
            #expect(observation.applicability == .inapplicable)
        }
    }

    extension `Lint.Rule Tests`.`target kind Tests`.`Edge Case` {
        @Test
        func `a package that depends on the one above it is passed over`() {
            let observation = `Lint.Rule Tests`.`target kind Tests`.observation(
                """
                let package = Package(
                    name: "swift-owner",
                    products: [.library(name: "Owner", type: .dynamic, targets: ["Owner"])],
                    dependencies: [.package(path: "..")],
                    targets: [.target(name: "Owner")]
                )
                """
            )
            #expect(observation.findings.isEmpty)
            #expect(observation.applicability == .inapplicable)
        }

        @Test
        func `a target with a folder of headers on disk is a C target`() throws {
            let fixture = try Lint.Source.Fixture(files: [
                "Package.swift": """
                let package = Package(
                    name: "swift-owner",
                    products: [.library(name: "Owner", targets: ["Owner"])],
                    targets: [.target(name: "Owner"), .target(name: "Owner C"), .target(name: "Owner Shims"), .target(name: "Bad\u{0}Name")]
                )
                """,
                "Sources/Owner/Owner.swift": "",
                "Sources/Owner C/include/owner.h": "",
                "Sources/Owner Shims/include/owner.h": "",
            ])
            let findings = Lint.Rule.`target kind`.observe(fixture.parsed("Package.swift"), .warning).findings
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("`Owner C` is a C target") == true)
        }

        @Test
        func `a command that reaches a target twice, and a product that names no target, are read once`() {
            func findings(_ command: Swift::String, condition: Swift::String = ", condition: .when(traits: [\"Command\"])") -> [Swift::String] {
                `Lint.Rule Tests`.`target kind Tests`.observation(
                    """
                    let package = Package(
                        name: "swift-owner",
                        products: [
                            .library(name: "Owner", targets: ["Owner", "Ghost"]),
                            .executable(name: "owner", targets: [\(command)]),
                        ],
                        traits: ["Command"],
                        targets: [
                            .target(name: "Owner"),
                            .target(name: "Owner A", dependencies: ["Owner B"]),
                            .target(name: "Owner B", dependencies: [
                                .product(name: "Path", package: "path"\(condition)),
                            ]),
                            .executableTarget(name: "Owner CLI", dependencies: [
                                "Owner A", "Owner B", .target(name: "Owner", condition: .when(traits: ["Command"])),
                            ]),
                        ]
                    )
                    """
                ).findings.map(\.message)
            }
            #expect(findings("\"Owner CLI\"").isEmpty)
            #expect(findings("\"Owner CLI\", \"Ghost\"").count == 1)
            #expect(findings("").count == 1)
            #expect(findings("\"Owner CLI\"", condition: "").count == 1)
        }
    }
#endif
