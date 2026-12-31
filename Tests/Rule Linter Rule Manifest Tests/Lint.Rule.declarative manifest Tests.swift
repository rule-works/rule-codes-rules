#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Manifest

    extension `Lint.Rule Tests` {
        @Suite
        struct `declarative manifest Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`declarative manifest Tests` {
        static func observation(
            _ source: Swift::String,
            file: Swift::String = "Package.swift"
        ) -> Lint.Rule.Observation {
            Lint.Rule.`declarative manifest`.observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(file)), .warning)
        }

        static let package = """
            // swift-tools-version: 6.4
            import PackageDescription

            let shared: [SwiftSetting] = [.strictMemorySafety()]

            let package = Package(
                name: "Fixture",
                products: [.library(name: "Core", targets: ["Core"])],
                targets: [.target(name: "Core", swiftSettings: shared)]
            )

            """
    }

    extension `Lint.Rule Tests`.`declarative manifest Tests`.Unit {
        @Test
        func `a literal manifest is clean`() {
            #expect(`Lint.Rule Tests`.`declarative manifest Tests`.observation(`Lint.Rule Tests`.`declarative manifest Tests`.package).findings.isEmpty)
        }

        @Test
        func `products mapped from their names are flagged at the closure`() {
            let source =
                `Lint.Rule Tests`.`declarative manifest Tests`.package + """
                    package.products += [
                        "Core WebKit",
                    ].map { .library(name: $0, targets: [$0]) }

                    """
            let findings = `Lint.Rule Tests`.`declarative manifest Tests`.observation(source).findings
            #expect(findings.count == 1)
            #expect(findings.first?.message.hasPrefix("[declarative manifest]: a closure") == true)
        }

        @Test
        func `a top-level loop other than the settings tail is flagged`() {
            let source =
                `Lint.Rule Tests`.`declarative manifest Tests`.package + """
                    for target in extraTargets {
                        target.swiftSettings = shared
                    }

                    """
            #expect(`Lint.Rule Tests`.`declarative manifest Tests`.observation(source).findings.count == 1)
        }

        @Test
        func `a var is flagged`() {
            let source = "import PackageDescription\n\nvar names = [\"Core\"]\n\nlet package = Package(name: \"Fixture\")\n"
            #expect(`Lint.Rule Tests`.`declarative manifest Tests`.observation(source).findings.count == 1)
        }

        @Test
        func `top-level control flow is flagged`() {
            let source = "import PackageDescription\n\nlet package = Package(name: \"Fixture\")\n\nif true {\n    package.targets = []\n}\n"
            #expect(`Lint.Rule Tests`.`declarative manifest Tests`.observation(source).findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`declarative manifest Tests`.Unit {
        @Test
        func `a Target.Dependency accessor extension is flagged by name`() {
            let source = """
                extension Target.Dependency {
                    static var owner: Self { .product(name: "Owner", package: "swift-owner") }
                }

                let package = Package(name: "Fixture", targets: [.target(name: "A", dependencies: [.owner])])
                """
            let findings = `Lint.Rule Tests`.`declarative manifest Tests`.observation(source).findings
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("`extension Target.Dependency`") == true)
        }

        @Test
        func `a String name-constant extension is flagged by name`() {
            let source = """
                extension String {
                    static let owner: Self = "Owner"
                }

                let package = Package(name: "Fixture", targets: [.target(name: .owner)])
                """
            let findings = `Lint.Rule Tests`.`declarative manifest Tests`.observation(source).findings
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("`extension String`") == true)
        }

        @Test
        func `dependencies and names written as literals are clean`() {
            let source = """
                let package = Package(
                    name: "Fixture",
                    targets: [
                        .target(name: "A", dependencies: [.product(name: "Owner", package: "swift-owner"), .target(name: "B")]),
                        .target(name: "B"),
                    ]
                )
                """
            #expect(`Lint.Rule Tests`.`declarative manifest Tests`.observation(source).findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`declarative manifest Tests`.`Edge Case` {
        @Test
        func `the canonical settings tail is exempt`() {
            let source = `Lint.Rule Tests`.`declarative manifest Tests`.package + manifestCanonicalSettingsTail
            #expect(`Lint.Rule Tests`.`declarative manifest Tests`.observation(source).findings.isEmpty)
        }

        @Test
        func `appends and #if blocks the parser reads are clean`() {
            let source =
                `Lint.Rule Tests`.`declarative manifest Tests`.package + """
                    #if canImport(Darwin)
                    package.products += [.library(name: "Core WebKit", targets: ["Core WebKit"])]
                    package.targets.append(.target(name: "Core WebKit"))
                    #endif

                    """
            #expect(`Lint.Rule Tests`.`declarative manifest Tests`.observation(source).findings.isEmpty)
        }

        @Test
        func `a closure inside an #if block is flagged`() {
            let source =
                `Lint.Rule Tests`.`declarative manifest Tests`.package + """
                    #if os(macOS)
                    package.targets += ["A"].map { .target(name: $0) }
                    #endif

                    """
            #expect(`Lint.Rule Tests`.`declarative manifest Tests`.observation(source).findings.count == 1)
        }

        @Test
        func `a file that is not a manifest is not applicable`() {
            let observation = `Lint.Rule Tests`.`declarative manifest Tests`.observation(
                "let names = [\"A\"].map { $0 }",
                file: "Sources/Core/Names.swift"
            )
            #expect(observation.findings.isEmpty)
            #expect(observation.applicability == .inapplicable)
        }
    }

    extension `Lint.Rule Tests`.`declarative manifest Tests`.Integration {
        @Test
        func `the rule's controls hold`() {
            for outcome in Lint.Rule.`declarative manifest`.outcomes() { #expect(outcome.holds, "\(outcome)") }
        }
    }

    extension `Lint.Rule Tests`.`declarative manifest Tests`.`Edge Case` {
        @Test(arguments: [
            ("func make() -> [Target] { [] }", "a function"),
            ("extension Package { }", "an extension"),
            ("make()", "top-level control flow or a computed statement"),
            ("struct Kit {}", "a declaration other than `let`"),
            ("package.name += \"a\" + \"b\"", "top-level control flow or a computed statement"),
            ("package.targets - extra", "top-level control flow or a computed statement"),
            ("targets += extra", "top-level control flow or a computed statement"),
            ("make().targets += extra", "top-level control flow or a computed statement"),
            ("targets.append(extra)", "top-level control flow or a computed statement"),
            ("for target in extra.targets {}", "a loop other than the settings tail"),
            ("for target in package.products {}", "a loop other than the settings tail"),
            ("for target in targets {}", "a loop other than the settings tail"),
            ("while true {}", "a loop other than the settings tail"),
            ("repeat {} while true", "a loop other than the settings tail"),
        ])
        func `a statement that is no declaration of the package is a program, named by what it is`(
            statement: Swift::String,
            construct: Swift::String
        ) {
            let source = `Lint.Rule Tests`.`declarative manifest Tests`.package + statement + "\n"
            let findings = `Lint.Rule Tests`.`declarative manifest Tests`.observation(source).findings
            #expect(findings.count == 1)
            #expect(findings.first?.message.hasPrefix("[declarative manifest]: \(construct)") == true, "\(findings.map(\.message))")
        }

        @Test
        func `a constant and an append to a part of the package are declarations, but for the closures in them`() {
            func findings(_ statement: Swift::String) -> Swift::Int {
                `Lint.Rule Tests`.`declarative manifest Tests`.observation(
                    `Lint.Rule Tests`.`declarative manifest Tests`.package + statement + "\n"
                ).findings.count
            }
            #expect(findings("package.targets += extra") == 0)
            #expect(findings("package.targets.append(extra)") == 0)
            #expect(findings("let extra = names.map { $0 }") == 1)
        }
    }
#endif
