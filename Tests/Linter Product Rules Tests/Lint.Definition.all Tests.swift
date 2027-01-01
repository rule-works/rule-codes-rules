#if Command
    import Lint
    import Lint_Place
    import Lint_Rule
    import Lint_Rule_Closure
    import Lint_Rule_Structure
    import Lint_Rule_Test_Support
    import Lint_Rule_Throws
    import Linter_Product_Rules
    import Linter_Rule_Rules
    import Rule_Definitions
    import Rule_Linter_Rule_Framework
    import Rule_Linter_Rule_Structure
    import Rule_Linter_Rule_Testing
    import Rule_Linter_Rule_Throws
    import Testing

    @Suite
    struct `Lint.Definition.all Tests` {
        static let unbundled: [Lint.Rule] = [
            .`parameter position`,
            .`forbidden license header`,
            .`phantom generic error in typed throws`,
            .`suite categories`,
            .`benchmark timed required`,
            .comment,
        ]

        static let detectors: [Lint.Rule] = {
            var seen: Swift::Set<Lint.Rule.ID> = []
            return (Lint.Rule.Bundle.product.map(\.rule) + Lint.Rule.Bundle.rule.map(\.rule) + unbundled).filter { $0.definition != nil && seen.insert($0.id).inserted }
        }()

        @Test
        func `every rule that says it has a detector has one, and no other rule has`() {
            let stated = Lint.Definition.all.filter { $0.rule.check.sees != nil }.map(\.rule.id)
            #expect(stated.sorted() == Self.detectors.map(\.id.underlying).sorted())
            #expect(Swift::Set(stated).count == stated.count)
        }

        @Test(arguments: Lint.Definition.all)
        func `a rule states one sentence, and shows a breach and code that is none`(rule: Lint.Definition) {
            let prose = rule.rule.statement.split(separator: "`", omittingEmptySubsequences: false).enumerated().filter { $0.offset.isMultiple(of: 2) }
            #expect(rule.rule.statement.hasSuffix(".") && !prose.map(\.element).joined().dropLast().contains(". "), "\(rule.rule.id)")
            #expect(rule.examples.contains { if case .breach = $0.outcome { true } else { false } }, "\(rule.rule.id)")
            #expect(rule.examples.contains { $0.outcome == .passes || $0.outcome == .outside }, "\(rule.rule.id)")
            #expect(rule.examples.allSatisfy { !$0.name.isEmpty } && Swift::Set(rule.examples.map(\.name)).count == rule.examples.count, "\(rule.rule.id)")
        }

        @Test(arguments: detectors)
        func `the detector finds each breach, passes the rest and still misses what the rule says it misses`(rule: Lint.Rule) {
            for outcome in rule.outcomes() { #expect(outcome.holds, "\(outcome)") }
        }

        @Test
        func `an example whose detector reads files from disk holds beside those files`() throws {
            let outcomes = try Self.detectors.flatMap { rule in try rule.outcomes(in: Lint.Source.Fixture.self) }
            #expect(!outcomes.isEmpty)
            for outcome in outcomes { #expect(outcome.holds, "\(outcome)") }
        }
    }
#endif
