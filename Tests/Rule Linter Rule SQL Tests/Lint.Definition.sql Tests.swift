#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Rule_Definitions
    import Rule_Linter_Rule_SQL
    import Testing

    @Suite
    struct `Lint.Definition.sql Tests` {
        static let detectors: [Lint.Rule] = [
            .`sql label`, .`sql string`, .`sql registry`(exceptions: .none), .`sql fragment`, .`sql edge`, .`store by hand`,
            .`grdb import`,
            .`fetch call`, .`unbounded fetch`, .`reduced fetch`, .`shaped returning`, .`query in loop`, .`fetched keys`,
            .`static condition`, .`offset page`, .`database closure type`, .`schema migration`, .`statement import`,
            .`test support sql`, .`write result`,
        ]

        @Test
        func `every rule that says it has a detector has one, and no other rule has`() {
            #expect(Lint.Definition.sql.filter { $0.rule.check.sees != nil }.map(\.rule.id) == Self.detectors.map(\.id.underlying))
        }

        @Test(arguments: Lint.Definition.sql)
        func `a rule states one sentence, and shows a breach and code that is none`(rule: Lint.Definition) {
            #expect(rule.rule.statement.hasSuffix(".") && !rule.rule.statement.dropLast().contains(". "), "\(rule.rule.id)")
            #expect(rule.examples.contains { if case .breach = $0.outcome { true } else { false } }, "\(rule.rule.id)")
            #expect(rule.examples.contains { $0.outcome == .passes || $0.outcome == .outside }, "\(rule.rule.id)")
        }

        @Test(arguments: detectors)
        func `the detector finds each breach, passes the rest and still misses what the rule says it misses`(rule: Lint.Rule) {
            for outcome in rule.outcomes() { #expect(outcome.holds, "\(outcome)") }
        }
    }
#endif
