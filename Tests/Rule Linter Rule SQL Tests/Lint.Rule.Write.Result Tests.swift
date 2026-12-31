#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_SQL

    @Suite
    struct `Lint.Rule.Write.Result Tests` {
        static func count(_ source: Swift::String) -> Swift::Int {
            Lint.Rule.`write result`.observe(Lint.Source.parsed(from: source, file: "Sources/Controls Store/Store.swift"), .warning).findings.count
        }

        @Test(arguments: [
            "database.write { db in do { try a(db) } catch { b() } }", "database.write(body: { db in return .success(1) })", "database.write { db in return .failure(E()) }",
            "database.write { db in return Result { 1 } }", "database.write { db in return Swift.Result<Int, E>.success(1) }",
        ])
        func `a write that catches or returns a result is found`(source: Swift::String) {
            #expect(Self.count(source) == 1)
        }

        @Test(arguments: [
            "database.write { db in return }", "database.write { db in return 1 }", "database.write { db in do { a() } }", "database.write(statement)", "database.write()",
            "database.write { db in rows.map { row in return .success(row) } }", "database.read { db in return .success(1) }", "write { db in return .success(1) }",
        ])
        func `a write that throws, and what is no write, is clean`(source: Swift::String) {
            #expect(Self.count(source) == 0)
        }
    }
#endif
