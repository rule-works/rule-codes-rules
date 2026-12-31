#if Command
    import Fleet
    import Fleet_Policy
    import Guidance
    import Lint
    import Rule_Policy
    import Testing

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
            let defined = Swift.Set(Self.policy.definitions.map(\.id))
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
    }
#endif
