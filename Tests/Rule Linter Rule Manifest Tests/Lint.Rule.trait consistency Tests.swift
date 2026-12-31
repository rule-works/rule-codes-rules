#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import Testing

    @testable import Rule_Linter_Rule_Manifest

    extension `Lint.Rule Tests` {
        @Suite
        struct `trait consistency Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`trait consistency Tests` {
        static let manifest = """
            let package = Package(
                name: "swift-owner",
                traits: [
                    .trait(name: "Coder", enabledTraits: ["Parser"]),
                    .trait(name: "Parser"),
                    .trait(name: "Serializer"),
                ],
                dependencies: [
                    .package(url: "https://github.com/rule-codes/parser", branch: "main",
                             traits: [.trait(name: "Map", condition: .when(traits: ["Parser"]))]),
                ],
                targets: [
                    .target(
                        name: "Owner",
                        dependencies: [
                            .product(name: "Parser", package: "swift-parser"),
                            .product(name: "Checkpoint", package: "swift-checkpoint"),
                            .product(name: "Serializer", package: "swift-serializer", condition: .when(traits: ["Parser"])),
                        ]
                    ),
                ]
            )
            """

        static func index(_ files: [Swift::String: Swift::String]) -> Lint.Source.Index {
            var index = Lint.Source.Index.collect(from: Parser.parse(source: manifest), path: Path::Path(stringLiteral: "Package.swift"))
            for (path, source) in files { index.merge(.collect(from: Parser.parse(source: source), path: Path::Path(stringLiteral: path))) }
            return index
        }

        static func parsed(_ files: [Swift::String: Swift::String], manifest: Swift::String = manifest) -> Lint.Source.Parsed {
            Lint.Source.parsed(from: manifest, file: "Package.swift", index: index(files))
        }
    }

    extension `Lint.Rule Tests`.`trait consistency Tests`.Unit {
        @Test
        func `an unconditional dependency imported only under its traits is the interim, not a finding`() {
            let files = [
                "Sources/Owner/A.swift": "#if Coder\nimport Checkpoint\n#endif",
                "Sources/Owner/B.swift": "#if Parser && os(Linux)\nimport Checkpoint\n#endif",
            ]
            let observation = Lint.Rule.`trait consistency`.observe(`Lint.Rule Tests`.`trait consistency Tests`.parsed(files), .warning)
            #expect(observation.findings.isEmpty)
        }

        @Test
        func `a conditioned dependency imported outside its guard is flagged`() {
            let files = ["Sources/Owner/A.swift": "#if Serializer\nimport Serializer\n#endif"]
            let parsed = `Lint.Rule Tests`.`trait consistency Tests`.parsed(files)
            let observation = Lint.Rule.`trait consistency`.observe(parsed, .warning)
            #expect(observation.findings.count == 1)
            #expect(observation.findings[0].message.contains("Sources/Owner/A.swift:2"))
        }
    }

    extension `Lint.Rule Tests`.`trait consistency Tests`.`Edge Case` {
        @Test
        func `a guard implying the condition through enabled traits is enough`() {
            let files = ["Sources/Owner/A.swift": "#if Coder\nimport Serializer\n#endif"]
            let observation = Lint.Rule.`trait consistency`.observe(`Lint.Rule Tests`.`trait consistency Tests`.parsed(files), .warning)
            #expect(observation.findings.isEmpty)
        }

        @Test
        func `an import in another target is not this target's`() {
            let files = ["Sources/Other/A.swift": "#if Parser\nimport Parser\n#endif"]
            let observation = Lint.Rule.`trait consistency`.observe(`Lint.Rule Tests`.`trait consistency Tests`.parsed(files), .warning)
            #expect(observation.findings.isEmpty)
        }

        @Test
        func `an unused dependency is left to the unused-dependency warning`() {
            let observation = Lint.Rule.`trait consistency`.observe(`Lint.Rule Tests`.`trait consistency Tests`.parsed([:]), .warning)
            #expect(observation.findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`trait consistency Tests`.`Edge Case` {
        static func observation(
            _ target: Swift::String,
            traits: Swift::String = "[.trait(name: \"Kit\")]",
            source: Swift::String = "import Clock",
            at path: Swift::String = "Sources/Owner/A.swift",
            manifest: Swift::String = "Package.swift"
        ) -> Lint.Rule.Observation {
            let text = "let package = Package(name: \"owner\", traits: \(traits), targets: [\(target)])"
            let index = Lint.Source.Index.collect(from: Parser.parse(source: source), path: Path::Path(stringLiteral: path))
            return Lint.Rule.`trait consistency`.observe(Lint.Source.parsed(from: text, file: Lint.Source.Name(manifest), index: index), .warning)
        }

        static let gated = "[.product(name: \"Clock\", package: \"clock\", condition: .when(traits: [\"Kit\"]))]"

        @Test
        func `a target is read where its path or its kind puts it, below a nested manifest too`() {
            #expect(Self.observation(".target(name: \"Owner\", dependencies: \(Self.gated))").findings.count == 1)
            #expect(Self.observation(".target(name: \"Owner\", dependencies: \(Self.gated), path: \"./Kit\")", at: "Kit/A.swift").findings.count == 1)
            #expect(Self.observation(".testTarget(name: \"Owner\", dependencies: \(Self.gated))", at: "Tests/Owner/A.swift").findings.count == 1)
            #expect(
                Self.observation(".target(name: \"Owner\", dependencies: \(Self.gated))", at: "Leaf/Sources/Owner/A.swift", manifest: "Leaf/Package.swift")
                    .findings.count == 1
            )
        }

        @Test
        func `a dependency by name takes its condition too, and a target of the package takes none`() {
            let named = "[.byName(name: \"Clock\", condition: .when(traits: [\"Kit\"]))]"
            #expect(Self.observation(".target(name: \"Owner\", dependencies: \(named))").findings.count == 1)
            #expect(Self.observation(".target(name: \"Clock\"), .target(name: \"Owner\", dependencies: \(named))").findings.isEmpty)
            #expect(Self.observation(".target(name: \"Owner\", dependencies: [\"Clock\"])").findings.isEmpty)
            #expect(Self.observation(".target(name: \"Owner\", dependencies: [.target(name: \"Clock\")])").coverage == .measured)
        }

        @Test
        func `a package without traits, and a condition on a trait it lacks, are told apart`() {
            #expect(Self.observation(".target(name: \"Owner\", dependencies: \(Self.gated))", traits: "[]").findings.isEmpty)
            #expect(
                Self.observation(".target(name: \"Owner\", dependencies: \(Self.gated))", traits: "[.trait(name: \"Other\")]", source: "#if Other\nimport Clock\n#endif")
                    .findings.count == 1
            )
        }

        @Test
        func `traits that enable each other are read once`() {
            let traits = "[.trait(name: \"Kit\", enabledTraits: [\"Other\"]), .trait(name: \"Other\", enabledTraits: [\"Kit\", \"Gone\"])]"
            #expect(Self.observation(".target(name: \"Owner\", dependencies: \(Self.gated))", traits: traits, source: "#if Other\nimport Clock\n#endif").findings.isEmpty)
        }

        @Test
        func `a name a trait defines guards as the trait does`() {
            func findings(_ setting: Swift::String, targets: Swift::String = "") -> Swift::Int {
                Self.observation(
                    ".target(name: \"Owner\", dependencies: \(Self.gated), swiftSettings: [\(setting)])\(targets)",
                    source: "#if KIT\nimport Clock\n#endif"
                ).findings.count
            }
            #expect(findings(".define(\"KIT\", .when(traits: [\"Kit\"]))") == 0)
            #expect(findings(".define(\"KIT\", to: \"1\", .when(traits: [\"Kit\"]))") == 0)
            #expect(findings(".define(\"KIT\", .when(traits: [\"Kit\"]))", targets: ", .target(name: \"B\", swiftSettings: [.define(\"KIT\", .when(traits: [\"Other\"]))])") == 0)
            #expect(findings(".define(\"KIT\", .when(traits: [\"Other\"]))") == 1)
            #expect(findings(".define(\"KIT\", .when(platforms: [.linux]))") == 1)
        }

        @Test(arguments: [
            ("shared", "computed target dependencies of 'Owner'"),
            ("[kit]", "unhandled target dependency 'kit'"),
        ])
        func `a dependency the file does not spell out is unmeasured and named`(dependencies: Swift::String, shape: Swift::String) {
            let observation = Self.observation(".target(name: \"Owner\", dependencies: \(dependencies)), .target(name: \"B\", dependencies: other)")
            #expect(observation.coverage == .unmeasured(.unsupportedSourceShape(shape)))
        }
    }

    extension `Lint.Rule Tests`.`trait consistency Tests`.`Edge Case` {
        @Test
        func `the finding names the traits of the condition, and where the import stands`() {
            let observation = Self.observation(".target(name: \"Owner\", dependencies: \(Self.gated))")
            #expect(observation.findings.first?.message.contains("[\"Kit\"]") == true)
            #expect(observation.findings.first?.message.contains("Sources/Owner/A.swift:1") == true)
        }

        @Test
        func `a trait of a dependency is no trait of the package, and a dependency no target of it`() {
            func findings(_ package: Swift::String) -> Swift::Int {
                let index = Lint.Source.Index.collect(from: Parser.parse(source: "import Clock"), path: "Sources/Owner/A.swift")
                return Lint.Rule.`trait consistency`.observe(Lint.Source.parsed(from: package, file: "Package.swift", index: index), .warning).findings.count
            }
            let owner = ".target(name: \"Owner\", dependencies: \(Self.gated))"
            #expect(findings("let package = Package(name: \"owner\", dependencies: [.package(path: \"../clock\", traits: [.trait(name: \"Kit\")])], targets: [\(owner)])") == 0)
            #expect(findings("let package = Package(name: \"owner\", traits: [.trait(name: \"Kit\")], targets: [.target(name: \"B\", dependencies: [.target(name: \"Clock\")]), \(owner)])") == 1)
            #expect(findings("let package = Package(name: \"owner\", traits: [.trait(name: \"Kit\")])\npackage.targets.append(\(owner))") == 1)
        }
    }
#endif
