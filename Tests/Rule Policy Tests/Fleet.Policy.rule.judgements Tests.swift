#if Command
    import Fleet
    import Fleet_Policy
    import Guidance
    import Lint_Place
    import Rule_Policy
    import Testing

    @Suite struct `Fleet.Policy.rule.judgements Tests` {
        static let costly = Fleet.Policy.rule(identity: .init()).definitions.filter(\.rule.isShownBefore)

        static func citation(of rule: Lint.Definition) -> Swift.String? {
            guard case .judgement(let citation?) = rule.rule.basis else { return nil }
            return citation
        }

        @Test func `a rule of lint that is costly to repair afterwards cites a judgement`() {
            #expect(!Self.costly.isEmpty)
            for rule in Self.costly {
                #expect(Self.citation(of: rule) != nil, "\(rule.rule.id) cites no judgement")
            }
        }

        static let served: Swift.Set<Swift.String> = []

        @Test(
            .disabled("rule.codes does not serve the list of its judgements"),
            .bug("https://github.com/rule-codes/Issues/issues/405")
        )
        func `a rule of lint that is costly to repair afterwards has a judgement that is sent before`() {
            for rule in Self.costly {
                #expect(Self.citation(of: rule).map(Self.served.contains) == true, "\(rule.rule.id)")
            }
        }
    }
#endif
