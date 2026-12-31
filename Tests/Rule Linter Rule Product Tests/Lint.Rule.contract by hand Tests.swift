#if Command
    import Lint
    import Lint_Place
    import Rule_Linter_Rule_Product
    import Testing
    import Text

    extension `Lint.Rule Tests` {
        @Suite
        struct `contract by hand Tests` {
            @Test
            func `a Remote that builds a derived contract by closures is flagged on the line that builds it`() {
                let findings = Lint.Rule.`contract by hand`.findings(
                    "extension Census.Directory: HTTP.Interface {}\n"
                        + "let directory = Census.Directory(home: { () async throws(Absence) -> Home in fatalError() })\n",
                    at: "Sources/Census Remote/Census.Directory.swift"
                )
                #expect(findings.map(\.location.line) == [2])
                #expect(findings.first?.message.contains("`Census.Directory(sending:)` is its client") == true)
            }

            @Test
            func `a contract that builds itself by closures is known by its path, nested as it is`() {
                let findings = Lint.Rule.`contract by hand`.findings(
                    "extension Census.Directory: HTTP.Interface {}\n"
                        + "enum Census { struct Directory { static let a = Self(home: { fatalError() }) } }\n"
                        + "enum Other { struct Directory { static let a = Self(home: { fatalError() }) } }\n",
                    at: "Sources/Census Remote/Census.Directory.swift"
                )
                #expect(findings.map(\.location.line) == [2])
            }

            @Test
            func `a contract with no derived form and a target other than Remote may be built by closures`() {
                #expect(
                    Lint.Rule.`contract by hand`.findings(
                        "let directory = Census.Directory(home: { () async throws(Absence) -> Home in fatalError() })",
                        at: "Sources/Census Remote/Census.Directory.swift"
                    ).isEmpty
                )
                #expect(
                    Lint.Rule.`contract by hand`.findings(
                        "extension Census.Directory: HTTP.Interface {}\n"
                            + "let directory = Census.Directory(home: { () async throws(Absence) -> Home in fatalError() })",
                        at: "Sources/Census Store/Census.Directory.swift"
                    ).isEmpty
                )
            }

            @Test
            func `a router by hand is flagged for a contract of the source`() {
                let observation = Lint.Rule.`contract by hand`.observation(
                    """
                    @Interface public struct Directory { public protocol Interface { func home() async } }
                    extension Directory: HTTP.Routable {}
                    extension Other: HTTP.Routable {}
                    struct Inner: Sendable, HTTP.Routable {}
                    """,
                    at: "Sources/Census API/A.swift"
                )
                #expect(observation.applicability == .applicable)
                #expect(
                    observation.findings.differing(from: [
                        (2, "`Directory` is an `@Interface` contract, so declare `extension Directory: HTTP")
                    ]) == []
                )
            }

            @Test
            func `a router by hand is allowed in the routing target`() {
                let observation = Lint.Rule.`contract by hand`.observation(
                    """
                    @Interface public struct Directory { public protocol Interface { func home() async } }
                    extension Directory: HTTP.Routable {}
                    """,
                    at: "Sources/Census Routing/A.swift"
                )
                #expect(observation.applicability == .applicable)
                #expect(observation.findings.map(\.message) == [])
            }

            @Test
            func `a contract by hand in a test is not measured`() {
                let observation = Lint.Rule.`contract by hand`.observation(
                    """
                    extension Directory: HTTP.Routable {}
                    """,
                    at: "Tests/Census Tests/A.swift"
                )
                #expect(observation.applicability == .inapplicable)
            }

            @Test
            func `a contract that is made of closures is flagged under each name it has`() {
                let observation = Lint.Rule.`contract by hand`.observation(
                    """
                    extension Census.Directory: @unchecked HTTP.Interface {}
                    extension Census {
                        struct Clock: HTTP::HTTP.Interface { static let live = Self(now: { x }) }
                    }
                    struct Bell: HTTP.Interface { static let live = self.init { x } }
                    extension Census.Directory {
                        static let a = Directory(home: { x })
                        static let b = Census.Directory.init(home: { x })
                        static let c = Self(home: { x })
                        static let d = Self { x }
                        static let e = Directory(sending: { x })
                        static let f = Directory(home: x, over: { y })
                        static let g = Directory(home: x)
                        static let h = .init { x }
                        static let i = Else { x }
                    }
                    let top = Self { x }
                    """,
                    at: "Sources/Census Remote/A.swift"
                )
                #expect(observation.applicability == .applicable)
                #expect(
                    observation.findings.differing(from: [
                        (3, "`Census Remote` builds it by closures; hand `sending:` the function that sends a"),
                        (5, "`Census Remote` builds it by closures; hand `sending:` the function that sends a"),
                        (7, "`Census Remote` builds it by closures; hand `sending:` the function that sends a"),
                        (8, "`Census Remote` builds it by closures; hand `sending:` the function that sends a"),
                        (9, "`Census Remote` builds it by closures; hand `sending:` the function that sends a"),
                        (10, "`Census Remote` builds it by closures; hand `sending:` the function that sends a"),
                        (14, "`Census Remote` builds it by closures; hand `sending:` the function that sends a"),
                    ]) == []
                )
            }

            @Test
            func `the contracts of the other files count`() throws {
                let observation = try Lint.Rule.`contract by hand`.observation(
                    """
                    let a = Directory(home: { x })
                    let b = Plain(home: { x })
                    """,
                    at: "Sources/Census Remote/A.swift",
                    beside: [
                        "Package.swift": """
                        let package = Package(name: "census", targets: [.target(name: "Census"), .target(name: "Census Remote")])
                        """,
                        "Sources/Census/Census.Directory.swift": """
                        extension Census.Directory: HTTP.Interface {}
                        """,
                        "Sources/Census/Plain.swift": """
                        struct Plain {}
                        """,
                    ]
                )
                #expect(observation.applicability == .applicable)
                #expect(
                    observation.findings.differing(from: [
                        (1, "`Census Remote` builds it by closures; hand `sending:` the function that sends a")
                    ]) == []
                )
            }

            @Test
            func `without a manifest only the contracts of the source count`() throws {
                let observation = try Lint.Rule.`contract by hand`.observation(
                    """
                    let a = Directory(home: { x })
                    let b = Clock(now: { x })
                    extension Clock: HTTP.Interface {}
                    """,
                    at: "Sources/Census Remote/A.swift",
                    beside: [:]
                )
                #expect(
                    observation.findings.differing(from: [
                        (2, "`Clock` is `HTTP.Interface`")
                    ]) == []
                )
            }

            @Test
            func `a remote without closures has none to flag`() {
                let observation = Lint.Rule.`contract by hand`.observation(
                    """
                    let a = Directory(home)
                    """,
                    at: "Sources/Census Remote/A.swift"
                )
                #expect(observation.applicability == .applicable)
                #expect(observation.findings.map(\.message) == [])
            }
        }
    }
#endif
