#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Fleet
    import Testing

    @testable import Rule_Linter_Rule_Architecture

    extension `Lint.Rule Tests` {
        @Suite
        struct `empty target Tests` {
            @Suite struct Unit {}
        }

        @Suite
        struct `duplicate type path Tests` {
            @Suite struct Unit {}
        }

        @Suite
        struct `claimed path owner Tests` {
            @Suite struct Unit {}
        }

        @Suite
        struct `top level type owner Tests` {
            @Suite struct Unit {}
        }
    }

    extension `Lint.Rule Tests`.`empty target Tests`.Unit {
        @Test
        func `a target is empty only when every one of its files declares nothing`() throws {
            let fixture = try Lint.Source.Fixture(files: [
                "Package.swift": """
                let package = Package(
                    name: "swift-owner",
                    targets: [
                        .target(name: "Owner"),
                        .target(name: "Owner Glob", dependencies: ["Owner"]),
                        .target(name: "Owner Test Support", dependencies: ["Owner"], path: "Tests/Support"),
                        .testTarget(name: "Owner Tests", dependencies: ["Owner"]),
                    ]
                )
                """,
                "Sources/Owner/Owner.swift": "public enum Owner {}",
                "Sources/Owner/exports.swift": "@_exported public import Glob",
                "Sources/Owner/Owner.Value.swift": "extension Owner {\n    public struct Value {}\n}",
                "Sources/Owner Glob/exports.swift": "@_exported public import Owner",
                "Sources/Owner Glob/Owner.Glob.swift": "#if Glob\nextension Owner {\n    public enum Glob {}\n}\n#endif",
                "Tests/Support/exports.swift": "@_exported public import Owner",
                "Tests/Owner Tests/exports.swift": "@_exported public import Owner",
            ])
            let rule = Lint.Rule.`empty target`
            #expect(rule.observe(fixture.parsed("Sources/Owner/Owner.Value.swift"), .warning).findings.isEmpty)
            #expect(rule.observe(fixture.parsed("Sources/Owner/exports.swift"), .warning).findings.isEmpty)
            #expect(rule.observe(fixture.parsed("Sources/Owner Glob/Owner.Glob.swift"), .warning).findings.count == 1)
            #expect(rule.observe(fixture.parsed("Sources/Owner Glob/exports.swift"), .warning).findings.isEmpty)
            let support = rule.observe(fixture.parsed("Tests/Support/exports.swift"), .warning)
            #expect(support.findings.first?.message.contains("`Owner Test Support` declares nothing") == true)
            #expect(rule.observe(fixture.parsed("Tests/Owner Tests/exports.swift"), .warning).applicability == .inapplicable)
        }

        @Test
        func `a target named for its package that declares only the package's namespace is no finding`() throws {
            let fixture = try Lint.Source.Fixture(files: [
                "Package.swift": """
                let package = Package(
                    name: "swift-ietf",
                    targets: [
                        .target(name: "IETF"),
                        .target(name: "IETF Glob", dependencies: ["IETF"]),
                        .target(name: "IETF Other", dependencies: ["IETF"]),
                        .target(name: "IETF Primitive"),
                    ]
                )
                """,
                "Sources/IETF/IETF.swift": "public enum IETF {}",
                "Sources/IETF/exports.swift": "@_exported public import Glob",
                "Sources/IETF Glob/IETF.Glob.swift": "extension IETF {\n    public enum Glob {}\n}",
                "Sources/IETF Other/IETF.swift": "public enum IETF {}\npublic enum Other {}",
                "Sources/IETF Primitive/IETF.swift": "public enum IETF {}",
            ])
            let rule = Lint.Rule.`empty target`
            #expect(rule.observe(fixture.parsed("Sources/IETF/IETF.swift"), .warning).findings.isEmpty)
            #expect(rule.observe(fixture.parsed("Sources/IETF Glob/IETF.Glob.swift"), .warning).findings.count == 1)
            #expect(rule.observe(fixture.parsed("Sources/IETF Other/IETF.swift"), .warning).findings.count == 1)
            #expect(rule.observe(fixture.parsed("Sources/IETF Primitive/IETF.swift"), .warning).findings.count == 1)
        }

        @Test(arguments: [("apple-publications", "Apple", 0), ("swift-owner", "Apple", 1), ("apple-publications", "Zebra", 1)])
        func `a publisher's namespace package declares only the publisher's namespace, and any other target that does is empty`(
            name: Swift::String,
            target: Swift::String,
            count: Swift::Int
        ) throws {
            let fixture = try Lint.Source.Fixture(files: [
                "Package.swift": "let package = Package(name: \"\(name)\", targets: [.target(name: \"\(target)\")])",
                "Sources/\(target)/\(target).swift": "public enum \(target) {}",
            ])
            let observation = Lint.Rule.`empty target`.observe(fixture.parsed("Sources/\(target)/\(target).swift"), .warning)
            #expect(observation.findings.count == count)
        }

        @Test
        func `a type, a typealias, a function or a conformance is a declaration`() {
            for source in [
                "public typealias Glob = Int",
                "public func glob() {}",
                "extension Owner: Sendable {}",
                "public enum Glob { case star }",
                "public enum Glob: Error {}",
            ] {
                let observation = Lint.Rule.`empty target`.observe(
                    Lint.Source.parsed(from: source, file: "Sources/Owner Glob/Glob.swift"),
                    .warning
                )
                #expect(observation.findings.isEmpty, "\(source)")
            }
        }
    }

    extension `Lint.Rule Tests`.`duplicate type path Tests`.Unit {
        @Test
        func `a path declared in two targets is found once, on the later file`() throws {
            let fixture = try Lint.Source.Fixture(files: [
                "Package.swift": """
                let package = Package(
                    name: "swift-owner",
                    targets: [.target(name: "Owner"), .target(name: "Owner Glob", dependencies: ["Owner"])]
                )
                """,
                "Sources/Owner/Owner.swift": "public enum Owner {}\nextension Owner {\n    public struct Error: Swift.Error {}\n}",
                "Sources/Owner Glob/Owner.Error.swift": "extension Owner {\n    public struct Error: Swift.Error {}\n}",
            ])
            let rule = Lint.Rule.`duplicate type path`
            #expect(rule.observe(fixture.parsed("Sources/Owner Glob/Owner.Error.swift"), .warning).findings.isEmpty)
            let later = rule.observe(fixture.parsed("Sources/Owner/Owner.swift"), .warning).findings
            #expect(later.count == 1)
            #expect(later.first?.message.contains("`Owner.Error` is declared again here") == true)
        }

        @Test
        func `a public extension makes its members public, and generic arguments and backticks are not part of the path`() {
            let observation = Lint.Rule.`duplicate type path`.observe(
                Lint.Source.parsed(
                    from: "public extension Box<Int> {\n    struct Error {}\n}\nextension `Box` {\n    public struct Error {}\n}",
                    file: "Sources/Owner/Box.swift"
                ),
                .warning
            )
            #expect(observation.findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`claimed path owner Tests`.Unit {
        static let atoms = Fleet.Repository.Coordinate(name: "owner", kind: .atom)

        @Test
        func `controls hold in each layer`() {
            let repositories: [Fleet.Repository.Coordinate] = [
                Self.atoms,
                .init(name: "buffer-ring", kind: .atom),
                .init(name: "ietf-rfc-3986", kind: .standard),
                .init(name: "iso-9945", kind: .standard),
                .init(name: "github-standard", kind: .standard),
                .init(name: "yaml-org-yaml", kind: .standard),
                .init(name: "ogp-me-open-graph", kind: .standard),
                .init(name: "zebra", kind: .composition),
                .init(name: "rule", kind: .control),
            ]
            for repository in repositories {
                for outcome in Lint.Rule.`claimed path owner`(in: repository).outcomes() {
                    #expect(outcome.holds, "\(repository.name): \(outcome)")
                }
            }
        }

        @Test
        func `a package is found once when no file declares the path its name claims`() throws {
            let fixture = try Lint.Source.Fixture(files: [
                "Package.swift": "let package = Package(name: \"owners\", targets: [.target(name: \"Owners\")])",
                "Sources/Owners/A.swift": "public enum Owner {}",
                "Sources/Owners/B.swift": "extension Owner {\n    public struct Value {}\n}",
            ])
            let rule = Lint.Rule.`claimed path owner`(
                in: .init(name: "owners", kind: .atom)
            )
            let first = rule.observe(fixture.parsed("Sources/Owners/A.swift"), .warning).findings
            #expect(first.count == 1)
            #expect(
                first.first?.message.hasPrefix(
                    "[claimed path owner] [ARCH-ONE-TYPE]: a package owns at least one declaration, a type, a typealias or "
                        + "a macro, at the path its name claims, read whole from the first component."
                ) == true
            )
            #expect(rule.observe(fixture.parsed("Sources/Owners/B.swift"), .warning).findings.isEmpty)
        }

    }

    extension `Lint.Rule Tests`.`top level type owner Tests`.Unit {
        @Test
        func `an authority's namespace is owned only by the package named for it, and compositions are judged`() {
            let authority = Fleet.Repository.Coordinate(name: "ietf", kind: .standard)
            let standard = Fleet.Repository.Coordinate(name: "github-standard", kind: .standard)
            let composition = Fleet.Repository.Coordinate(name: "json", kind: .composition)
            let file = "/workspace/repo/Sources/Owner/Owner.swift"
            #expect(
                Lint.Rule.`top level type owner`(in: authority)
                    .observe(Lint.Source.parsed(from: "public enum IETF {}", file: Lint.Source.Name(file)), .warning).findings.isEmpty
            )
            #expect(
                Lint.Rule.`top level type owner`(in: standard)
                    .observe(Lint.Source.parsed(from: "public enum GitHub {}", file: Lint.Source.Name(file)), .warning).findings.count == 1
            )
            #expect(
                Lint.Rule.`top level type owner`(in: composition)
                    .observe(Lint.Source.parsed(from: "public enum Zebra {}", file: Lint.Source.Name(file)), .warning).findings.count == 1
            )
            for repository in [authority, standard] {
                for outcome in Lint.Rule.`top level type owner`(in: repository).outcomes() {
                    #expect(outcome.holds, "\(repository.name): \(outcome)")
                }
            }
        }

        @Test(arguments: [
            ("apple", "Apple", 0), ("apple-publications", "Apple", 0), ("apple-publications", "ApplePublications", 1),
            ("stripe", "Stripe", 0), ("stripe-api", "Stripe", 0), ("stripe-api", "Zebra", 1),
        ])
        func `a publisher's type is owned by the package named for it, for its publications or for its API`(
            name: Swift::String,
            type: Swift::String,
            count: Swift::Int
        ) {
            let rule = Lint.Rule.`top level type owner`(in: .init(name: name, kind: .composition))
            let source = Lint.Source.parsed(from: "public enum \(type) {}", file: Lint.Source.Name("/workspace/\(name)/Sources/\(type)/\(type).swift"))
            #expect(rule.observe(source, .warning).findings.count == count)
            for outcome in rule.outcomes() { #expect(outcome.holds, "\(name): \(outcome)") }
        }

        @Test
        func `a two-letter owner's own able protocol is owned, and a two-letter prefix is not`() {
            let eu = Fleet.Repository.Coordinate(name: "eu", kind: .composition)
            let file = "/workspace/eu/Sources/EU/EU.swift"
            let rule = Lint.Rule.`top level type owner`(in: eu)
            let source = "public enum EU { public protocol `Protocol` {} }\npublic typealias EUable = EU.`Protocol`"
            #expect(rule.observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(file)), .warning).findings.isEmpty)
            for outcome in rule.outcomes() {
                #expect(outcome.holds, "\(eu.name): \(outcome)")
            }
            let europe = Lint.Rule.`top level type owner`(in: .init(name: "europe", kind: .composition))
            let prefix = Lint.Source.parsed(from: "public protocol Euable {}", file: "/workspace/europe/Sources/Europe/Euable.swift")
            #expect(europe.observe(prefix, .warning).findings.count == 1)
        }

        @Test
        func `a top-level typealias at another package's path is found, and one of the package's own type is not`() {
            let space = Fleet.Repository.Coordinate(name: "space", kind: .composition)
            let file = "/workspace/space/Sources/Space/Space.swift"
            let rule = Lint.Rule.`top level type owner`(in: space)
            let found = rule.observe(
                Lint.Source.parsed(from: "public typealias Magnitude = Magnitude_Primitives.Magnitude", file: Lint.Source.Name(file)),
                .warning
            ).findings
            #expect(found.count == 1)
            #expect(found.first?.message.contains("`Magnitude`") == true)
            #expect(rule.observe(Lint.Source.parsed(from: "public typealias Space = Space_Core.Space", file: Lint.Source.Name(file)), .warning).findings.isEmpty)
            #expect(rule.observe(Lint.Source.parsed(from: "public typealias S = Space", file: Lint.Source.Name(file)), .warning).findings.isEmpty)
            #expect(rule.observe(Lint.Source.parsed(from: "typealias Magnitude = Int", file: Lint.Source.Name(file)), .warning).findings.isEmpty)
            for outcome in rule.outcomes() {
                #expect(outcome.holds, "\(space.name): \(outcome)")
            }
        }

        @Test
        func `a top-level typealias of the package's nested protocol is allowed under its -able name`() {
            let initialization = Fleet.Repository.Coordinate(name: "initialization", kind: .atom)
            let file = "/workspace/initialization/Sources/Initialization/Initiable.swift"
            let rule = Lint.Rule.`top level type owner`(in: initialization)
            let allowed = "public typealias Initiable = Initialization.`Protocol`"
            #expect(rule.observe(Lint.Source.parsed(from: allowed, file: Lint.Source.Name(file)), .warning).findings.isEmpty)
            let elsewhere = "public typealias Zebraable = Initialization.`Protocol`"
            #expect(rule.observe(Lint.Source.parsed(from: elsewhere, file: Lint.Source.Name(file)), .warning).findings.count == 1)
            let foreign = "public typealias Initiable = Zebra.`Protocol`"
            #expect(rule.observe(Lint.Source.parsed(from: foreign, file: Lint.Source.Name(file)), .warning).findings.count == 1)
            for outcome in rule.outcomes() {
                #expect(outcome.holds, "\(initialization.name): \(outcome)")
            }
        }

        @Test
        func `a package named for a publisher's domain declares the publisher's namespace`() {
            let vendor = Fleet.Repository.Coordinate(name: "openai-com-chat-completions", kind: .standard)
            let file = "/workspace/openai-com-chat-completions/Sources/OpenAI Chat Completions/OpenAI.swift"
            let rule = Lint.Rule.`top level type owner`(in: vendor)
            #expect(rule.observe(Lint.Source.parsed(from: "public enum OpenAI {}", file: Lint.Source.Name(file)), .warning).findings.isEmpty)
            #expect(rule.observe(Lint.Source.parsed(from: "public enum Com {}", file: Lint.Source.Name(file)), .warning).findings.count == 1)
            for outcome in rule.outcomes() {
                #expect(outcome.holds, "\(vendor.name): \(outcome)")
            }
        }

        @Test
        func `a package named for a publisher's domain alone declares the publisher's namespace`() {
            let publisher = Fleet.Repository.Coordinate(name: "schema-org", kind: .standard)
            let file = "/workspace/schema-org/Sources/Schema Org/Schema.swift"
            let rule = Lint.Rule.`top level type owner`(in: publisher)
            #expect(rule.observe(Lint.Source.parsed(from: "public enum Schema {}", file: Lint.Source.Name(file)), .warning).findings.isEmpty)
            #expect(rule.observe(Lint.Source.parsed(from: "public enum Org {}", file: Lint.Source.Name(file)), .warning).findings.count == 1)
            for outcome in rule.outcomes() {
                #expect(outcome.holds, "\(publisher.name): \(outcome)")
            }
        }
    }

    extension `Lint.Rule Tests`.`claimed path owner Tests`.Unit {
        @Test
        func `a name claims its path at the layer the repository states`() {
            let cases: [(Fleet.Repository.Coordinate, Swift::String, Swift::Bool)] = [
                (.init(name: "buffer-ring", kind: .atom), "extension Buffer {\n    public struct Ring {}\n}", true),
                (.init(name: "ietf-rfc-3986", kind: .standard), "extension IETF.RFC {\n    public enum `3986` {}\n}", true),
                (.init(name: "iso-9945", kind: .standard), "extension ISO {\n    public enum `9945` {}\n}", true),
                (.init(name: "iso-publications", kind: .standard), "public enum ISO {}", true),
                (.init(name: "stripe-api", kind: .composition), "public enum Stripe {}", true),
                (.init(name: "github-api", kind: .composition), "extension GitHub {\n    public enum API {}\n}", true),
                (.init(name: "rfc-3986", kind: .standard), "extension IETF.RFC {\n    public enum `3986` {}\n}", false),
                (.init(name: "github-standard", kind: .standard), "public enum GitHub {}", false),
                (
                    .init(name: "openai-com-chat-completions", kind: .standard),
                    "extension OpenAI.Chat {\n    public enum Completions {}\n}", true
                ),
                (.init(name: "lettermint-co-api", kind: .standard), "extension Lettermint {\n    public enum API {}\n}", true),
                (.init(name: "openai-com-chat-completions", kind: .standard), "public enum Zebra {}", false),
                (.init(name: "schema-org", kind: .standard), "extension Schema {\n    public enum Org {}\n}", true),
                (.init(name: "schema-org", kind: .standard), "public enum Schema {}", false),
                (.init(name: "yaml-org-yaml", kind: .standard), "public enum YAML {}", true),
                (.init(name: "jsonfeed-org-json-feed", kind: .standard), "public enum JSONFeed {}", true),
                (.init(name: "jsonfeed-org-json-feed", kind: .standard), "extension Jsonfeed {\n    public enum JSONFeed {}\n}", false),
                (.init(name: "msgpack-org-messagepack", kind: .standard), "public enum Msgpack {}", false),
                (.init(name: "msgpack-org-messagepack", kind: .standard), "extension Msgpack {\n    public enum MessagePack {}\n}", true),
                (.init(name: "ogp-me-open-graph", kind: .standard), "extension Ogp {\n    public enum OpenGraph {}\n}", true),
                (.init(name: "ogp-me-open-graph", kind: .standard), "public enum Ogp {}", false),
                (.init(name: "fips-180-4", kind: .standard), "extension NIST.FIPS.`180` {\n    public enum `4` {}\n}", false),
                (.init(name: "nist-fips-180-4", kind: .standard), "extension NIST.FIPS.`180` {\n    public enum `4` {}\n}", true),
                (.init(name: "intel-sdm", kind: .standard), "extension CPU {\n    public enum X86 {}\n}", false),
                (.init(name: "lettermint-co-api", kind: .standard), "public enum Lettermint {}", false),
                (.init(name: "uri", kind: .composition), "extension URI {\n    public struct Parser {}\n}", false),
                (.init(name: "processes", kind: .atom), "public enum Process {}", false),
            ]
            for (repository, source, claims) in cases {
                let observation = Lint.Rule.`claimed path owner`(in: repository).observe(
                    Lint.Source.parsed(from: source, file: Lint.Source.Name("/workspace/\(repository.name)/Sources/Owner/Owner.swift")),
                    .warning
                )
                #expect(observation.findings.isEmpty == claims, "\(repository.name): \(source)")
                for outcome in Lint.Rule.`claimed path owner`(in: repository).outcomes() {
                    #expect(outcome.holds, "\(repository.name): \(outcome)")
                }
            }
        }

        @Test
        func `a repository in rule-codes that states no layer is not judged`() {
            let repository = Fleet.Repository.Coordinate(name: "uri")
            let observation = Lint.Rule.`claimed path owner`(in: repository).observe(
                Lint.Source.parsed(from: "public enum Zebra {}", file: "/workspace/uri/Sources/URI/Zebra.swift"),
                .warning
            )
            #expect(observation.applicability == .inapplicable)
        }
    }

    extension `Lint.Rule Tests`.`claimed path owner Tests`.Unit {
        @Test
        func `a package named for a root's agent noun owns that root and claims the rest of its name under it`() {
            let linterRule = Fleet.Repository.Coordinate(name: "linter-rule", kind: .composition)
            let file = "/workspace/linter-rule/Sources/Linter Rule/Lint.Scope.swift"
            let nested = Lint.Source.parsed(from: "extension Lint.Rule {\n    public enum Package {}\n}", file: Lint.Source.Name(file))
            let beside = Lint.Source.parsed(from: "extension Lint {\n    public enum Scope {}\n}", file: Lint.Source.Name(file))

            let claimed = Lint.Rule.`claimed path owner`(in: linterRule)
            #expect(claimed.observe(nested, .warning).findings.isEmpty)
            #expect(claimed.observe(beside, .warning).findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`claimed path owner Tests`.Unit {
        @Test
        func `a composition named for a publisher or document extends that namespace and claims what it declares there`() {
            let html = Fleet.Repository.Coordinate(name: "html", kind: .composition)
            let lettermint = Fleet.Repository.Coordinate(name: "lettermint", kind: .composition)
            let file = "/workspace/html/Sources/HTML/WHATWG.HTML.Anchor.swift"
            let layer = Lint.Source.parsed(from: "extension WHATWG.HTML {\n    public struct Anchor {}\n}", file: Lint.Source.Name(file))
            let sender = Lint.Source.parsed(
                from: "public import Lettermint_Co_API\n\nextension Lettermint {\n    public struct Sender {}\n}",
                file: "/workspace/lettermint/Sources/Lettermint/Lettermint.Sender.swift"
            )

            #expect(Lint.Rule.`claimed path owner`(in: html).observe(layer, .warning).findings.isEmpty)
            #expect(Lint.Rule.`claimed path owner`(in: lettermint).observe(sender, .warning).findings.isEmpty)
            let concept = Lint.Source.parsed(
                from: "extension URI {\n    public struct Parser {}\n}",
                file: "/workspace/uri/Sources/URI/URI.Parser.swift"
            )
            let uri = Fleet.Repository.Coordinate(name: "uri", kind: .composition)
            #expect(Lint.Rule.`claimed path owner`(in: uri).observe(concept, .warning).findings.count == 1)
        }

        @Test
        func `controls hold without a repository, and nothing is judged there`() {
            for rule in [Lint.Rule.`claimed path owner`, Lint.Rule.`claimed path owner`(in: .init(name: "owner"))] {
                for outcome in rule.outcomes() { #expect(outcome.holds, "\(outcome)") }
                let parsed = Lint.Source.parsed(from: "public enum Zebra {}", file: "Sources/Owner/A.swift")
                #expect(rule.observe(parsed, .warning).applicability == .inapplicable)
            }
        }

        @Test(arguments: [("Owner.swift", false), ("Sources/Owner Test Support/A.swift", false), ("Sources/Owner/A.swift", true)])
        func `only a file of a target that is no test support is judged`(file: Swift::String, isJudged: Swift::Bool) {
            let parsed = Lint.Source.parsed(from: "public enum Zebra {}", file: Lint.Source.Name(file))
            let observation = Lint.Rule.`claimed path owner`(in: Self.atoms).observe(parsed, .warning)
            #expect((observation.applicability == .applicable) == isJudged)
            #expect(observation.findings.count == (isJudged ? 1 : 0))
        }

        @Test
        func `the claimed path in any file that is no test support's settles it, and the first public file bears the finding`() throws {
            func counts(_ claimed: Swift::String, at file: Swift::String) throws -> [Swift::Int] {
                let fixture = try Lint.Source.Fixture(files: [
                    "Package.swift": "let package = Package(name: \"owner\", targets: [.target(name: \"Owner\"), .target(name: \"Owner Test Support\", path: \"Support\")])",
                    "Sources/Owner/A.swift": "enum Hidden {}", "Sources/Owner/B.swift": "public enum Zebra {}", "Sources/Owner/C.swift": "public enum Lion {}", file: claimed,
                ])
                return ["A", "B", "C"].map { name in
                    Lint.Rule.`claimed path owner`(in: Self.atoms).observe(fixture.parsed("Sources/Owner/\(name).swift"), .warning).findings.count
                }
            }
            #expect(try counts("public enum Owner {}", at: "Sources/Owner/D.swift") == [0, 0, 0])
            #expect(try counts("enum Owner {}", at: "Sources/Owner/D.swift") == [0, 1, 0])
            #expect(try counts("public enum Owner {}", at: "Support/D.swift") == [0, 1, 0])
        }

        @Test
        func `a composition may stand under its standard where the package imports it`() throws {
            let composition = Fleet.Repository.Coordinate(name: "json", kind: .composition)
            func count(_ source: Swift::String) -> Swift::Int {
                Lint.Rule.`claimed path owner`(in: composition).observe(Lint.Source.parsed(from: source, file: "Sources/JSON Coder/A.swift"), .warning).findings.count
            }
            let declared = "extension JSON { public struct Coder {} }"
            #expect(count("import JSON_Standard\n\(declared)") == 0)
            #expect(count("import JSON\n\(declared)") == 1)
            var index = Lint.Source.Index()
            index.imports = ["Sources/JSON Coder/B.swift": [.init(module: "JSON_Standard", clauses: [], line: 1)]]
            let beside = Lint.Source.parsed(from: declared, file: "Sources/JSON Coder/A.swift", index: index)
            #expect(Lint.Rule.`claimed path owner`(in: composition).observe(beside, .warning).findings.isEmpty)
            #expect(count("import Other\n\(declared)") == 1)
            #expect(architecturePrefixes(of: ["A", "B", "C"]) == [["A", "B", "C"], ["A", "B"], ["A"]])
            #expect(architecturePrefixes(of: []).isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`empty target Tests`.Unit {
        @Test(arguments: [("A.swift", false), ("Tests/Sources/Owner/A.swift", false), ("Sources/Owner/A.swift", true)])
        func `without a manifest a file is judged where it lies in a target and in no test`(file: Swift::String, isJudged: Swift::Bool) {
            let twice = Lint.Source.parsed(from: "public enum A {}\npublic enum A {}", file: Lint.Source.Name(file))
            #expect(Lint.Rule.`duplicate type path`.observe(twice, .warning).findings.count == (isJudged ? 1 : 0))
            let empty = Lint.Source.parsed(from: "import B", file: Lint.Source.Name(file))
            #expect(Lint.Rule.`empty target`.observe(empty, .warning).findings.count == (isJudged ? 1 : 0))
        }

        @Test
        func `a file of a test target or of no target is not judged, and a macro shares its type's name`() throws {
            let source = "public enum Owner {}"
            let fixture = try Lint.Source.Fixture(files: [
                "Package.swift": "let package = Package(name: \"owner\", targets: [.target(name: \"Owner\"), .testTarget(name: \"Owner Tests\"), .executableTarget(name: \"A Tool\")])",
                "Sources/Owner/A.swift": source, "Sources/Owner/B.swift": "@attached(member) public macro Owner() = #externalMacro(module: \"M\", type: \"T\")\nenum Owner {}",
                "Sources/Owner/C.swift": source, "Sources/A Tool/A.swift": source, "Tests/Owner Tests/A.swift": source, "Other/A.swift": source,
            ])
            for file in ["Tests/Owner Tests/A.swift", "Other/A.swift", "Sources/A Tool/A.swift"] {
                #expect(Lint.Rule.`duplicate type path`.observe(fixture.parsed(file), .warning).applicability == .inapplicable, "\(file)")
                #expect(Lint.Rule.`empty target`.observe(fixture.parsed(file), .warning).applicability == .inapplicable, "\(file)")
            }
            for (file, count) in [("A", 0), ("B", 0), ("C", 1)] {
                #expect(Lint.Rule.`duplicate type path`.observe(fixture.parsed("Sources/Owner/\(file).swift"), .warning).findings.count == count, "\(file)")
            }
        }
    }

    extension `Lint.Rule Tests`.`top level type owner Tests`.Unit {
        @Test(arguments: [
            ("open class Zebra {}", 1), ("public actor Zebra {}", 1), ("class Zebra {}", 0), ("package enum Zebra {}", 0), ("public enum _Zebra {}", 0), ("print(1)", 0),
            ("public func zebra() {}", 0), ("#if A\npublic enum Zebra {}\n#endif", 1), ("public typealias Zebra = (Int, Int)", 1), ("public typealias Zebra = [Owner]", 1),
            ("public typealias Ownering = [Owner]", 1),
            ("public protocol Ownering {}", 0), ("public protocol Ownable {}", 0), ("public protocol Owning {}", 0), ("public enum Owning {}", 1), ("public protocol Zebraing {}", 1),
            ("public typealias Zebraing = Protocol", 1),
        ])
        func `an open or public name that is not the package's is found`(source: Swift::String, count: Swift::Int) {
            let rule = Lint.Rule.`top level type owner`(in: .init(name: "owner", kind: .atom))
            #expect(rule.observe(Lint.Source.parsed(from: source, file: "Sources/Owner/A.swift"), .warning).findings.count == count)
        }

        @Test
        func `a repository without a kind, a macro target and a test support are not judged`() {
            func isJudged(_ repository: Fleet.Repository.Coordinate?, _ file: Swift::String) -> Swift::Bool {
                let rule = Lint.Rule.`top level type owner`(in: repository)
                for outcome in rule.outcomes() { #expect(outcome.holds, "\(outcome)") }
                return rule.observe(Lint.Source.parsed(from: "public enum Zebra {}", file: Lint.Source.Name(file)), .warning).applicability == .applicable
            }
            let owner = Fleet.Repository.Coordinate(name: "owner", kind: .atom)
            #expect(isJudged(owner, "Sources/Owner/A.swift"))
            #expect(!isJudged(nil, "Sources/Owner/A.swift"))
            #expect(!isJudged(.init(name: "owner"), "Sources/Owner/A.swift"))
            #expect(!isJudged(.init(name: "owner", kind: .control), "Sources/Owner/A.swift"))
            for file in ["A.swift", "Sources/Owner Macro/A.swift", "Sources/Owner Macros/A.swift", "Sources/Owner Test Support/A.swift"] { #expect(!isJudged(owner, file)) }
        }
    }
#endif
