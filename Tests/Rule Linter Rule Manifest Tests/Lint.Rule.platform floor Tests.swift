#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Manifest

    extension `Lint.Rule Tests` {
        @Suite
        struct `platform floor Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`platform floor Tests` {
        static func observation(
            _ source: Swift::String,
            file: Swift::String = "Package.swift"
        ) -> Lint.Rule.Observation {
            Lint.Rule.`platform floor`.observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(file)), .warning)
        }
    }

    extension `Lint.Rule Tests`.`platform floor Tests`.Unit {
        @Test
        func `five platforms at 27 are clean`() {
            let observation = `Lint.Rule Tests`.`platform floor Tests`.observation(
                """
                let package = Package(
                    name: "Fixture",
                    platforms: [
                        .macOS(.v27),
                        .iOS(.v27),
                        .tvOS(.v27),
                        .watchOS(.v27),
                        .visionOS(.v27),
                    ]
                )
                """
            )
            #expect(observation.coverage == .measured)
            #expect(observation.findings.isEmpty)
        }

        @Test
        func `each missing or lower platform is flagged`() {
            let observation = `Lint.Rule Tests`.`platform floor Tests`.observation(
                """
                let package = Package(
                    name: "Fixture",
                    platforms: [.macOS(.v26), .iOS(.v27)]
                )
                """
            )
            #expect(observation.findings.count == 4)
            #expect(observation.findings[0].message.hasPrefix("[platform floor] [PACKAGE-PLATFORM-FLOOR]:"))
            #expect(observation.findings[0].message.contains("`.macOS` must use `.v27`, not `.v26`"))
        }
    }

    extension `Lint.Rule Tests`.`platform floor Tests`.`Edge Case` {
        @Test
        func `a package without platforms is flagged once`() {
            let observation = `Lint.Rule Tests`.`platform floor Tests`.observation(
                "let package = Package(name: \"Fixture\")"
            )
            #expect(observation.findings.count == 1)
        }

        @Test
        func `computed platforms are unmeasured`() {
            let observation = `Lint.Rule Tests`.`platform floor Tests`.observation(
                "let platforms: [SupportedPlatform] = []\nlet package = Package(name: \"Fixture\", platforms: platforms)"
            )
            #expect(observation.coverage != .measured)
            #expect(observation.findings.isEmpty)
        }

        @Test
        func `non-manifest files are inapplicable`() {
            let observation = `Lint.Rule Tests`.`platform floor Tests`.observation(
                "let package = Package(name: \"Fixture\")",
                file: "Sources/Fixture/Fixture.swift"
            )
            #expect(observation.applicability == .inapplicable)
        }
    }

    extension `Lint.Rule Tests`.`platform floor Tests`.Integration {
        @Test
        func `a versioned manifest is checked`() {
            let observation = `Lint.Rule Tests`.`platform floor Tests`.observation(
                "let package = Package(name: \"Fixture\", platforms: [.macOS(.v27), .iOS(.v27), .tvOS(.v27), .watchOS(.v27)])",
                file: "Package@swift-6.4.swift"
            )
            #expect(observation.findings.count == 1)
            #expect(observation.findings[0].message.contains("visionOS"))
        }
    }

    extension `Lint.Rule Tests`.`platform floor Tests`.Integration {
        static func repaired(_ source: Swift::String) -> Swift::String? {
            let proposal = Lint.Rule.`platform floor`.repair(Lint.Source.parsed(from: source, file: "Package.swift"))
            guard case .edits(let edits) = proposal, case .rewrite(_, let contents) = edits.first else {
                return nil
            }
            return contents
        }

        static let canonical = """
            [
                    .macOS(.v27),
                    .iOS(.v27),
                    .tvOS(.v27),
                    .watchOS(.v27),
                    .visionOS(.v27),
                ]
            """

        @Test
        func `repair rewrites a lower platform list`() {
            let repaired = Self.repaired(
                "let package = Package(\n    name: \"Fixture\",\n    platforms: [.macOS(.v26)],\n    products: []\n)"
            )
            #expect(
                repaired
                    == "let package = Package(\n    name: \"Fixture\",\n    platforms: \(Self.canonical),\n    products: []\n)"
            )
            #expect(repaired.map { `Lint.Rule Tests`.`platform floor Tests`.observation($0).findings.isEmpty } == true)
        }

        @Test
        func `repair keeps a platform the floor does not name`() {
            let repaired = Self.repaired(
                "let package = Package(\n    name: \"Fixture\",\n    platforms: [.macOS(.v26), .macCatalyst(.v27)],\n    products: []\n)"
            )
            #expect(repaired?.contains(".macCatalyst(.v27),\n") == true)
            #expect(repaired?.contains(".macOS(.v27),") == true)
            #expect(repaired.map { `Lint.Rule Tests`.`platform floor Tests`.observation($0).findings.isEmpty } == true)
        }

        @Test
        func `repair inserts platforms after the name`() {
            let repaired = Self.repaired("let package = Package(\n    name: \"Fixture\",\n    products: []\n)")
            #expect(
                repaired
                    == "let package = Package(\n    name: \"Fixture\",\n    platforms: \(Self.canonical),\n    products: []\n)"
            )
        }

        @Test
        func `repair leaves a floor-compliant manifest unchanged`() {
            let proposal = Lint.Rule.`platform floor`.repair(
                Lint.Source.parsed(
                    from: "let package = Package(name: \"Fixture\", platforms: [.macOS(.v27), .iOS(.v27), .tvOS(.v27), .watchOS(.v27), .visionOS(.v27)])",
                    file: "Package.swift"
                )
            )
            #expect(proposal == .unchanged)
        }
    }

    extension `Lint.Rule Tests`.`platform floor Tests`.`Edge Case` {
        @Test
        func `repair leaves non-manifest files unchanged`() {
            let proposal = Lint.Rule.`platform floor`.repair(
                Lint.Source.parsed(from: "let package = Package(name: \"Fixture\")", file: "Sources/Fixture/Fixture.swift")
            )
            #expect(proposal == .unchanged)
        }
    }

    extension `Lint.Rule Tests`.`platform floor Tests`.Integration {
        @Test
        func `repair inserts platforms after the default localization`() {
            let repaired = Self.repaired(
                "let package = Package(\n    name: \"Fixture\",\n    defaultLocalization: \"en\",\n    products: []\n)"
            )
            #expect(
                repaired
                    == "let package = Package(\n    name: \"Fixture\",\n    defaultLocalization: \"en\",\n    platforms: \(Self.canonical),\n    products: []\n)"
            )
        }
    }

    extension `Lint.Rule Tests`.`platform floor Tests`.`Edge Case` {
        @Test
        func `repair refuses platforms it cannot read, and names why`() {
            for (platforms, reason) in [
                ("shared", "`platforms:` is not an array literal"),
                ("[.macOS(.v26), other]", "a `platforms:` element is not `.platform(.version)`"),
                ("[.macOS(\"26.0\")]", "a `platforms:` element is not `.platform(.version)`"),
            ] {
                let source = Lint.Source.parsed(from: "let package = Package(name: \"Fixture\", platforms: \(platforms))", file: "Package.swift")
                let proposal = Lint.Rule.`platform floor`.repair(source)
                #expect(proposal == .refused(.ambiguousRepair(reason)))
                let observation = Lint.Rule.`platform floor`.observe(source, .warning)
                #expect(observation.coverage == .unmeasured(.unsupportedSourceShape(reason)))
            }
        }

        @Test
        func `a manifest that declares no package has no platforms to judge or repair`() {
            let source = "import PackageDescription\n"
            #expect(`Lint.Rule Tests`.`platform floor Tests`.observation(source).findings.isEmpty)
            #expect(`Lint.Rule Tests`.`platform floor Tests`.observation(source).coverage == .measured)
            let proposal = Lint.Rule.`platform floor`.repair(Lint.Source.parsed(from: source, file: "Package.swift"))
            #expect(proposal == .unchanged)
        }

        @Test
        func `repair changes the platforms and leaves every other character of the manifest`() {
            func repaired(_ source: Swift::String) -> Swift::String? {
                guard case .edits(let edits) = Lint.Rule.`platform floor`.repair(Lint.Source.parsed(from: source, file: "Package.swift")),
                    case .rewrite(_, let contents) = edits.first
                else { return nil }
                return contents
            }
            let floor = "[\n        .macOS(.v27),\n        .iOS(.v27),\n        .tvOS(.v27),\n        .watchOS(.v27),\n        .visionOS(.v27),\n    ]"
            #expect(
                repaired("// é\nlet package = Package(name: \"é\" /* a */ , platforms:  [.macOS(.v26)] /* b */ , targets: []) // c\n")
                    == "// é\nlet package = Package(name: \"é\" /* a */ , platforms:  \(floor) /* b */ , targets: []) // c\n"
            )
            #expect(
                repaired("let package = Package(name: \"é\" /* a */ , targets: []) // c\n")
                    == "let package = Package(name: \"é\",\n    platforms: \(floor) /* a */ , targets: []) // c\n"
            )
            #expect(repaired("let package = Package(name: \"é\")") == "let package = Package(name: \"é\",\n    platforms: \(floor))")
            #expect(repaired("let package = Package(targets: [])") == nil)
            #expect(
                repaired("let kit = name(1)\nlet package = Package(name: \"é\", platforms: [])")
                    == "let kit = name(1)\nlet package = Package(name: \"é\", platforms: \(floor))"
            )
        }
    }
#endif
