#if Command
    import Lint
    import Lint_Engine
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Naming

    extension `Lint.Rule Tests` {
        @Suite
        struct `fleet word Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
        }
    }

    extension `Lint.Rule Tests`.`fleet word Tests` {
        static func findings(_ source: Swift::String, standards: Swift::Bool = false) -> Swift::Int {
            let parsed = Lint.Source.parsed(from: source, file: "Sources/SQL/Insert.swift")
            let rule = standards ? Lint.Rule.`fleet word of a standards package` : Lint.Rule.`fleet word`
            return rule.observe(parsed, .warning).findings.count
        }

        static let insert = "  public static func insert(onConflict target: Target) {}\n"
        static let transform = "  public func transform(uppercase text: Text) {}\n"
    }

    extension `Lint.Rule Tests`.`fleet word Tests`.Unit {
        @Test func `insert(onConflict:) is reported without a source`() {
            #expect(`Lint.Rule Tests`.`fleet word Tests`.findings("extension SQL.Table {\n" + `Lint.Rule Tests`.`fleet word Tests`.insert + "}") == 1)
        }

        @Test func `insert(onConflict:) is clean with a source on the declaration`() {
            let source = "extension SQL.Table {\n  // SOURCE: PostgreSQL 17, INSERT, ON CONFLICT clause\n" + `Lint.Rule Tests`.`fleet word Tests`.insert + "}"
            #expect(`Lint.Rule Tests`.`fleet word Tests`.findings(source) == 0)
        }

        @Test func `insert(onConflict:) is clean with a source on its extension`() {
            let source = "/// SOURCE: SQLite 3.47, UPSERT\nextension SQL.Table {\n" + `Lint.Rule Tests`.`fleet word Tests`.insert + `Lint.Rule Tests`.`fleet word Tests`.insert + "}"
            #expect(`Lint.Rule Tests`.`fleet word Tests`.findings(source) == 0)
        }

        @Test func `a CSS keyword outside an enum case is reported without a source in every package`() {
            let source = "extension W3C.CSS {\n" + `Lint.Rule Tests`.`fleet word Tests`.transform + "}"
            #expect(`Lint.Rule Tests`.`fleet word Tests`.findings(source) == 1)
            #expect(`Lint.Rule Tests`.`fleet word Tests`.findings(source, standards: true) == 1)
        }

        @Test func `a CSS keyword outside an enum case is clean with a source in every package`() {
            let source = "extension W3C.CSS {\n  // SOURCE: CSS Text Module Level 3, 2.1 text-transform\n" + `Lint.Rule Tests`.`fleet word Tests`.transform + "}"
            #expect(`Lint.Rule Tests`.`fleet word Tests`.findings(source) == 0)
            #expect(`Lint.Rule Tests`.`fleet word Tests`.findings(source, standards: true) == 0)
        }

        @Test func `a CSS keyword as an enum case is clean with a source outside standards packages`() {
            let source = "// SOURCE: CSS Text Module Level 3, 2.1 text-transform\npublic enum TextTransform { case uppercase }"
            #expect(`Lint.Rule Tests`.`fleet word Tests`.findings(source) == 0)
            #expect(`Lint.Rule Tests`.`fleet word Tests`.findings("public enum TextTransform { case uppercase }") == 1)
        }

        @Test func `the rule's controls hold`() {
            for rule in [Lint.Rule.`fleet word`, Lint.Rule.`fleet word of a standards package`] {
                for outcome in rule.outcomes() { #expect(outcome.holds, "\(outcome)") }
            }
        }
    }

    extension `Lint.Rule Tests`.`fleet word Tests`.`Edge Case` {
        @Test func `an empty source is reported and admits no word`() {
            let source = "extension SQL.Table {\n  // SOURCE:\n" + `Lint.Rule Tests`.`fleet word Tests`.insert + "}"
            #expect(`Lint.Rule Tests`.`fleet word Tests`.findings(source) == 2)
            #expect(`Lint.Rule Tests`.`fleet word Tests`.findings(source, standards: true) == 2)
        }

        @Test func `an empty source on a declaration without a fleet word is reported`() {
            #expect(`Lint.Rule Tests`.`fleet word Tests`.findings("// SOURCE:   \npublic struct Row {}") == 1)
        }

        @Test func `a source on one declaration admits no word of the next`() {
            let source = "extension SQL.Table {\n  // SOURCE: PostgreSQL 17, INSERT\n" + `Lint.Rule Tests`.`fleet word Tests`.insert + `Lint.Rule Tests`.`fleet word Tests`.insert + "}"
            #expect(`Lint.Rule Tests`.`fleet word Tests`.findings(source) == 1)
        }
    }

    extension `Lint.Rule Tests`.`fleet word Tests`.Unit {
        @Test(arguments: ["public", "open"])
        func `a yes-or-no parameter with a label is reported of a function that users call`(access: Swift::String) {
            typealias Tests = `Lint.Rule Tests`.`fleet word Tests`
            #expect(Tests.findings("extension SQL.Table {\n  \(access) func insert(now: Bool) {}\n}") == 1)
            #expect(Tests.findings("extension SQL.Table {\n  \(access) func insert(_ now: Bool) {}\n}") == 0)
            #expect(Tests.findings("extension SQL.Table {\n  \(access) func insert(now: Text) {}\n}") == 0)
        }

        @Test func `a yes-or-no parameter of a function that users cannot call is clean`() {
            #expect(`Lint.Rule Tests`.`fleet word Tests`.findings("extension SQL.Table {\n  func insert(now: Bool) {}\n}") == 0)
        }

        @Test func `the name of a function and of a property is reported without a source, and clean with one`() {
            typealias Tests = `Lint.Rule Tests`.`fleet word Tests`
            #expect(Tests.findings("func mapError() {}") == 1)
            #expect(Tests.findings("let rim = 1, other = 2") == 1)
            #expect(Tests.findings("let (rim, other) = (1, 2)") == 0)
            #expect(Tests.findings("// SOURCE: CSS Backgrounds 3\nlet rim = 1") == 0)
        }

        @Test func `the methods that a result builder must have keep their names`() {
            typealias Tests = `Lint.Rule Tests`.`fleet word Tests`
            #expect(Tests.findings("func buildBlock(max value: Text) {}") == 0)
            #expect(Tests.findings("func build(max value: Text) {}") == 1)
        }

        @Test func `an enum case of a standards package is clean, and an empty source on it is reported`() {
            typealias Tests = `Lint.Rule Tests`.`fleet word Tests`
            #expect(Tests.findings("enum Case { case uppercase }", standards: true) == 0)
            #expect(Tests.findings("enum Case {\n  // SOURCE:\n  case uppercase\n}", standards: true) == 1)
        }

        @Test func `an empty source on a type is reported, and admits nothing inside it`() {
            #expect(`Lint.Rule Tests`.`fleet word Tests`.findings("// SOURCE:\nstruct Row {\n  let rim = 1\n}") == 2)
        }

        @Test func `an empty source inside a type with a source is all that is reported`() {
            #expect(`Lint.Rule Tests`.`fleet word Tests`.findings("// SOURCE: CSS Backgrounds 3\nstruct Row {\n  // SOURCE:\n  let rim = 1\n}") == 1)
        }

        @Test func `a declaration in a function inside a type with a source is clean`() {
            let source = "// SOURCE: CSS Backgrounds 3\nstruct Row {\n  func other() {\n    let rim = 1\n  }\n}\nlet rim = 2"
            #expect(`Lint.Rule Tests`.`fleet word Tests`.findings(source) == 1)
        }
    }
#endif
