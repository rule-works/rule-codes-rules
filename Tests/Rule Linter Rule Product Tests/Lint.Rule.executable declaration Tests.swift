#if Command
    import Lint
    import Lint_Place
    import Lint_Rule
    import Rule_Linter_Rule_Product
    import Testing

    extension `Lint.Rule Tests` {
        @Suite
        struct `executable declaration Tests` {
            @Test
            func `a host holds nothing but its entry point`() {
                let observation = Lint.Rule.`executable declaration`.observation(
                    """
                    import Census
                    let x = 1
                    #if DEBUG
                    func hidden() {}
                    #endif
                    @main struct Main {}
                    @Other struct Else {}
                    struct Routes {}
                    func serve() {}
                    extension Census.Page {}
                    infix operator <>
                    print(x)
                    init() {}
                    """,
                    at: "Hosts/census/main.swift"
                )
                #expect(observation.applicability == .applicable)
                #expect(
                    observation.findings.differing(from: [
                        (7, "`Else` in `Hosts` belongs in a library target"),
                        (8, "`Routes` in `Hosts` belongs in a library target"),
                        (9, "`serve` in `Hosts` belongs in a library target"),
                        (10, "`extension Census.Page` in `Hosts` belongs in a library target"),
                        (11, "`<>` in `Hosts` belongs in a library target"),
                        (13, "`initializerDecl` in `Hosts` belongs in a library target"),
                    ]) == []
                )
            }

            @Test
            func `a declaration beside the entry point of an executable is flagged`() throws {
                let observation = try Lint.Rule.`executable declaration`.observation(
                    """
                    struct Routes {}
                    @main enum Main {}
                    """,
                    at: "Sources/census/Main.swift",
                    beside: [
                        "Package.swift": """
                        let package = Package(name: "census", targets: [.executableTarget(name: "census"), .target(name: "Census")])
                        """
                    ]
                )
                #expect(observation.applicability == .applicable)
                #expect(
                    observation.findings.differing(from: [
                        (1, "`Routes` in `census` belongs in a library target")
                    ]) == []
                )
            }

            @Test
            func `the executable of a nested package is measured by its own manifest`() throws {
                let observation = try Lint.Rule.`executable declaration`.observation(
                    """
                    struct Routes {}
                    """,
                    at: "tools/Sources/census/Main.swift",
                    beside: [
                        "tools/Package.swift": """
                        let package = Package(name: "tools", targets: [.executableTarget(name: "census")])
                        """
                    ]
                )
                #expect(observation.applicability == .applicable)
                #expect(
                    observation.findings.differing(from: [
                        (1, "`Routes` in `census` belongs in a library target")
                    ]) == []
                )
            }

            @Test
            func `a library is not measured as an executable`() throws {
                let observation = try Lint.Rule.`executable declaration`.observation(
                    """
                    struct Routes {}
                    """,
                    at: "Sources/Census/A.swift",
                    beside: [
                        "Package.swift": """
                        let package = Package(name: "census", targets: [.executableTarget(name: "census"), .target(name: "Census")])
                        """
                    ]
                )
                #expect(observation.applicability == .inapplicable)
            }

            @Test
            func `a file without a target is not measured as an executable`() throws {
                let observation = try Lint.Rule.`executable declaration`.observation(
                    """
                    struct Routes {}
                    """,
                    at: "Sources/A.swift",
                    beside: [
                        "Package.swift": """
                        let package = Package(name: "census", targets: [.executableTarget(name: "A.swift")])
                        """
                    ]
                )
                #expect(observation.applicability == .inapplicable)
            }

            @Test
            func `without a manifest nothing is known to be an executable`() {
                let observation = Lint.Rule.`executable declaration`.observation(
                    """
                    struct Routes {}
                    """,
                    at: "Sources/census/Main.swift"
                )
                #expect(observation.applicability == .inapplicable)
            }

            @Test
            func `the controls hold`() {
                for outcome in Lint.Rule.`executable declaration`.outcomes() {
                    #expect(outcome.holds, "\(outcome)")
                }
            }
        }
    }
#endif
