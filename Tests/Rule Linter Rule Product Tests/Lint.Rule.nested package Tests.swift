#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing
    import Text

    @testable import Rule_Linter_Rule_Product

    extension `Lint.Rule Tests` {
        @Suite
        struct `nested package Tests` {
            @Test
            func `a leaf without a heavy package and with a stray name gives two findings`() {
                let findings = Lint.Rule.`nested package`.findings(
                    """
                    let package = Package(
                        name: "app",
                        dependencies: [.package(name: "nl.census", path: "..")],
                        targets: [.target(name: "NL Census App", dependencies: [.product(name: "NL Census", package: "nl.census")])]
                    )
                    """,
                    at: "app/Package.swift"
                )
                #expect(findings.count == 2)
                #expect(findings.last?.message.contains("`nl-census-app`") == true)
            }

            @Test
            func `an instance tool leaf with a driver is clean`() {
                let findings = Lint.Rule.`nested package`.findings(
                    """
                    let package = Package(
                        name: "nl-census-cli",
                        dependencies: [
                            .package(name: "nl.census", path: ".."),
                            .package(url: "https://github.com/rule-codes/sqlite", branch: "main"),
                        ],
                        targets: [.executableTarget(name: "NL Census Tool")]
                    )
                    """,
                    at: "nl-census-cli/Package.swift"
                )
                #expect(findings.isEmpty)
            }

            func findings(checkouts: [Swift::String: Swift::String]) throws -> [Diagnostic.Record] {
                let leaf = """
                    let package = Package(
                        name: "census-server",
                        dependencies: [
                            .package(name: "census", path: ".."),
                            .package(url: "https://github.com/rule-codes/postgresql", branch: "main"),
                            .package(url: "https://github.com/rule-law/nl.census", branch: "main"),
                        ],
                        targets: [.target(name: "Census Server", dependencies: [.product(name: "PostgreSQL", package: "postgresql")])]
                    )
                    """
                var files = ["census/census-server/Package.swift": leaf]
                for (identity, manifest) in checkouts { files[identity + "/Package.swift"] = manifest }
                let fixture = try Lint.Source.Fixture(files: files)
                let parsed = Lint.Source.parsed(
                    from: leaf,
                    file: Lint.Source.Name(fixture.root + "/census/census-server/Package.swift"),
                    path: Path::Path(stringLiteral: "census-server/Package.swift")
                )
                return Lint.Rule.`nested package`.observe(parsed, .warning).findings
            }

            @Test
            func `a leaf naming a repository that depends on its root is flagged`() throws {
                let findings = try findings(checkouts: [
                    "nl.census": "let package = Package(name: \"nl.census\", dependencies: [.package(url: \"https://github.com/rule-codes/census\", branch: \"main\")])",
                    "postgresql": "let package = Package(name: \"postgresql\")",
                ])
                #expect(findings.count == 1)
                #expect(findings.first?.location.line == 6)
                #expect(findings.first?.message.contains("`nl.census` depends on `census`") == true)
            }

            @Test
            func `a leaf whose dependencies do not depend on its root, or are not checked out, is clean`() throws {
                #expect(try findings(checkouts: ["nl.census": "let package = Package(name: \"nl.census\")"]).isEmpty)
                #expect(try findings(checkouts: [:]).isEmpty)
            }

            @Test
            func `a leaf without a literal name is flagged with the names it may have`() {
                let observation = Lint.Rule.`nested package`.observation(
                    """
                    let package = Package(name: name, targets: [.systemLibrary(name: "C")])
                    """,
                    at: "census-server/Package.swift"
                )
                #expect(observation.applicability == .applicable)
                #expect(
                    observation.findings.differing(from: [
                        (1, "The folder `census-server` holds the package ``")
                    ]) == []
                )
            }

            @Test
            func `a leaf that links a heavy product has its reason`() {
                let observation = Lint.Rule.`nested package`.observation(
                    """
                    let package = Package(name: "census-server", targets: [.target(name: "A", dependencies: ["B", .product(name: "NIOCore", package: "swift-nio")]), .target(name: "B")])
                    """,
                    at: "census-server/Package.swift"
                )
                #expect(observation.applicability == .applicable)
                #expect(observation.findings.map(\.message) == [])
            }

            @Test
            func `a leaf whose folder and name differ is flagged with the name of its root`() {
                let observation = Lint.Rule.`nested package`.observation(
                    """
                    let package = Package(name: "census-server", dependencies: [.package(name: "nl.census", path: ".."), .package(url: "https://github.com/a/sqlite", branch: "main")])
                    """,
                    at: "census-app/Package.swift"
                )
                #expect(observation.applicability == .applicable)
                #expect(
                    observation.findings.differing(from: [
                        (1, "The folder `census-app` holds the package `census-server`")
                    ]) == []
                )
            }

            @Test
            func `a manifest without a package is not measured as a leaf`() {
                let observation = Lint.Rule.`nested package`.observation(
                    """
                    let x = 1
                    """,
                    at: "census-server/Package.swift"
                )
                #expect(observation.applicability == .inapplicable)
            }

            @Test
            func `a root that names its own root is measured as a leaf`() {
                let observation = Lint.Rule.`nested package`.observation(
                    """
                    let package = Package(name: "census-server", dependencies: [.package(name: "census", path: ".."), .package(url: "https://github.com/a/sqlite", branch: "main")])
                    """,
                    at: "Package.swift"
                )
                #expect(observation.applicability == .applicable)
                #expect(observation.findings.map(\.message) == [])
            }

            @Test
            func `a leaf without a name in a folder without a name is not flagged`() {
                let observation = Lint.Rule.`nested package`.observation(
                    """
                    let package = Package(dependencies: [.package(path: "..")])
                    """,
                    at: "Package.swift"
                )
                #expect(observation.applicability == .applicable)
                #expect(observation.findings.map(\.message) == [])
            }

            @Test
            func `a root is not measured as a leaf`() {
                let observation = Lint.Rule.`nested package`.observation(
                    """
                    let package = Package(name: "census")
                    """,
                    at: "Package.swift"
                )
                #expect(observation.applicability == .inapplicable)
            }

            @Test
            func `a dependency that itself depends on the root is flagged from its checkout`() throws {
                let observation = try Lint.Rule.`nested package`.observation(
                    """
                    let package = Package(name: "leaf-server", dependencies: [.package(name: "leaf", path: ".."), .package(url: "https://github.com/a/sqlite", branch: "main"), .package(url: "https://github.com/a/other", branch: "main"), .package(path: "../near")])
                    """,
                    at: "Package.swift",
                    in: "leaf-server",
                    beside: [
                        "leaf-server/.build/checkouts/other/Package.swift": """
                        let package = Package(name: "other", dependencies: [.package(name: "leaf", path: "../tree")])
                        """,
                        "leaf-server/.build/checkouts/sqlite/Package.swift": """
                        let package = Package(name: "sqlite")
                        """,
                    ]
                )
                #expect(observation.applicability == .applicable)
                #expect(
                    observation.findings.differing(from: [
                        (1, "`other` depends on `leaf`")
                    ]) == []
                )
            }

            @Test
            func `a file without a folder is of the folder of the run only where it is named from there`() {
                func root(_ file: Swift::String) -> Swift::String? {
                    productRepositoryRoot(Lint.Source.parsed(from: "let a = 1", file: Lint.Source.Name(file), path: "Package.swift"))
                }
                #expect(root("./Package.swift") == ".")
                #expect(root("Other.swift") == nil)
            }

            @Test
            func `a manifest read from its own folder has no name for the folder`() {
                let observation = Lint.Rule.`nested package`.observation(
                    """
                    let package = Package(name: name, dependencies: [.package(path: "..")])
                    """,
                    at: "Package.swift",
                    named: "./Package.swift"
                )
                #expect(
                    observation.findings.differing(from: [
                        (1, "`` links no heavy package"),
                        (1, "The leaf is the package ``; name both the repository's name plus `-app`"),
                    ]) == []
                )
            }
        }
    }
#endif
