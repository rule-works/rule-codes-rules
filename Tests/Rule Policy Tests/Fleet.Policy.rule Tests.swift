#if Command
    import Byte
    import File_System
    import Fleet
    import Fleet_Command
    import Fleet_Policy
    import Git
    import Git_Client
    import Guidance
    import Lint
    import Lint_Place
    import Rule
    import Rule_Policy
    import Standard_Library_Extensions_Test_Support
    import Testing

    #if canImport(Glibc)
        import Glibc
    #elseif canImport(Darwin)
        import Darwin
    #endif

    @Suite struct `Fleet.Policy.rule Tests` {
        static let policy = Fleet.Policy.rule(identity: .init())

        @Test func `the policy has a bundle for the fleet and one for its products, wherever it runs`() {
            for repository in [nil, "none", "\(Fleet.organization)/json"] {
                let bundles = Self.policy.bundles { $0 == Fleet.Repository.Coordinate.variable ? repository : nil }
                #expect(Swift.Set(bundles.keys) == ["rule", "product"])
                #expect(bundles.values.allSatisfy { !$0.isEmpty })
            }
        }

        @Test func `every rule a subject names is defined`() {
            let defined = Swift.Set(Self.policy.definitions.map(\.rule.id))
            for subject in Fleet.Policy.Subject.allCases {
                let tokens = Self.policy.tokens(on: subject)
                #expect(!tokens.isEmpty, "\(subject)")
                #expect(tokens.isSubset(of: defined), "\(subject)")
            }
            #expect(Self.policy.tokens(on: .sleep) == ["task sleep"])
            #expect(Self.policy.tokens(on: .file) == ["bare file name", "extension file naming", "file name nested path", "test file suffix"])
        }

        @Test func `the policy names its binary and the folders that hold its rules`() {
            #expect(Self.policy.binary.address == "https://github.com/rule-works/rule-codes-rules")
            #expect(Self.policy.rules.allSatisfy { $0.hasPrefix("Sources/") })
            #expect(!Self.policy.asked.isEmpty)
            #expect(!Self.policy.words.isEmpty)
        }

        #if !os(Windows)
            @Test(.hang)
            func `rule codes context states the rules whose check is wanted in its first group`() async throws {
                let anchor = try File.Path.Temporary.deterministic(prefix: "rule-context-tests", key: "", suffix: "")
                let root = File.Directory(try File.Path.Temporary.sibling(of: anchor, prefix: "rule-context-tests-"))
                defer { try? root.delete.recursive() }
                let git = Git.Client()
                try git.initialize(at: root.path, worktree: .created)
                try git.remote("origin", url: "https://github.com/rule-codes/kit.git", at: root.path)
                let manifest = "let package = Package(name: \"kit\", targets: [.target(name: \"Kit\")])\n"
                try File(File.Path("\(root.path)/Package.swift")).write.atomic(
                    contentsOf: Swift.Array(manifest.utf8).map(Byte.init(bitPattern:))
                )
                let ended = await #expect(processExitsWith: .exitCode(1), observing: [\.standardOutputContent]) {
                    [checkout = "\(root.path)" as Swift.String] in
                    precondition(unsafe chdir(checkout) == 0, "cannot enter \(checkout)")
                    unsafe setenv("RULE_GUIDANCE", "http://127.0.0.1:1/guidance.json", 1)
                    await Fleet.Application.run(
                        under: .rule(identity: .init()),
                        arguments: ["rule", "codes", "context", "--kind", "source", "--part", "texts"]
                    )
                }
                let text = Swift.String(decoding: try #require(ended).standardOutputContent, as: Swift.UTF8.self)
                let lines = text.split(separator: "\n").map(Swift.String.init)
                let group = try #require(lines.firstIndex(of: "# Rules no tool checks: hold them in mind"))
                let first = lines[group...]
                #expect(first.contains("## Rules whose check is wanted"))
                #expect(first.contains("- general body: A body in a product, an instance or a host names a type its own repository declares."))
                #expect(first.contains("  Fix: Move the code to the lowest package that owns the concept."))
                #expect(first.contains("  Check wanted: rule-codes/Issues#243"))
                #expect(
                    first.contains(
                        "- fork standard library member: No module reached from a fork's imports declares a public member on a standard "
                            + "library type or protocol whose signature names no type of the fleet, unless the original's imports also bring it in."
                    )
                )
                #expect(first.contains("  Check wanted: rule-codes/Issues#304"))
            }
        #endif
    }
#endif
