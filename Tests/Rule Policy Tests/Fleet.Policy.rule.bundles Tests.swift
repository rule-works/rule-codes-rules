#if Command
    import Fleet
    import Fleet_Policy
    import Lint
    import Lint_Place
    import Rule_Policy
    import Testing

    @Suite struct `Fleet.Policy.rule.bundles Tests` {
        static let policy = Fleet.Policy.rule(identity: .init())

        static func ids(of bundle: Lint.Rule.Bundle.Baked) -> [Swift.String] {
            (policy.bundles { _ in nil }[bundle] ?? []).filter { $0.mode == .enabled }.map(\.rule.id.underlying)
        }

        static func controls(visibility: Swift.String?) -> [Swift.String] {
            let rules = policy.bundles { $0 == "RULE_VISIBILITY" ? visibility : nil }["rule"] ?? []
            return rules.first { $0.rule.id == Lint.Rule.ID("agpl license") }?.rule.controls.map(\.id.underlying) ?? []
        }

        @Test func `the licence rules are those of the repository's visibility`() {
            #expect(Self.controls(visibility: "private").contains("agpl license private repository"))
            #expect(!Self.controls(visibility: "public").contains("agpl license private repository"))
            #expect(!Self.controls(visibility: nil).isEmpty)
            #expect(!Self.controls(visibility: nil).contains("agpl license private repository"))
        }

        @Test(arguments: [("rule", 204), ("product", 287)] as [(Lint.Rule.Bundle.Baked, Swift.Int)])
        func `each bundle keeps its published count of rules, each once`(bundle: Lint.Rule.Bundle.Baked, count: Swift.Int) {
            let ids = Self.ids(of: bundle)
            #expect(ids.count == count, "\(ids.count)")
            #expect(Swift.Set(ids).count == ids.count)
        }

        @Test func `the rules that run only when asked are held by name`() {
            #expect(Self.policy.asked == ["suite per file", "test run trait"])
        }

        @Test func `every subject names rules of the bundles`() {
            let held = Swift.Set(Self.ids(of: "rule") + Self.ids(of: "product"))
            for subject in Fleet.Policy.Subject.allCases {
                #expect(Self.policy.tokens(on: subject).isSubset(of: held), "\(subject)")
            }
        }
    }
#endif
