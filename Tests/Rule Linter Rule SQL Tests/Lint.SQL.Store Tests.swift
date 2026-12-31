#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_SQL

    @Suite
    struct `Lint.SQL.Store Tests` {
        static func count(_ source: Swift::String) -> Swift::Int {
            Lint.SQL.Store.sites(in: Lint.Source.parsed(from: source, file: "Sources/Controls Store/Store.swift")).count
        }

        static func store(_ body: Swift::String) -> Swift::String { "extension Store { init(database: SQL.Database) { \(body) } }" }

        @Test(arguments: [
            "self.init(list: { try await database.read { db in all(db) } })",
            "Self(list: { try database.write { db in all(db) } })",
            "Self.init { try await database.writeWithoutTransaction { db in all(db) } }",
            "self.init { try await database.read { all($0) } } save: { try await database.write { keep($0) } }",
            "self.init(list: { guard let opened = try await database() else { return [] }; return try await opened.read { all($0) } })",
            "self.init(list: { try await database.read { all($0) }.sorted })",
            "self.init(list: { await try database.read { all($0) } })",
        ])
        func `an initializer whose every closure is one transaction is a store by hand`(body: Swift::String) {
            #expect(Self.count(Self.store(body)) == 1)
        }

        @Test(arguments: [
            "self.init()", "self.init(list: all)", "make(list: { try await database.read { all($0) } })", "self.init(list: { all })",
            "self.init(list: { try await database.read { a($0) }; try await database.read { b($0) } })",
            "self.init(list: { try await other.read { all($0) } })",
            "self.init(list: { try await database.observe { all($0) } })",
            "self.init(list: { for await row in rows { keep(row) }; return try await database.read { all($0) } })",
            "self.init(list: { await clock.sleep(); return try await database.read { all($0) } })",
            "self.init(list: { await ready; return try await database.read { all($0) } })",
            "self.init { try await database.read { all($0) } } save: { keep() }",
            "self.init(list: { let opened = 1; if let more { print(more) }; if let found = other() { print(found) }; return try await found.read { all($0) } })",
        ])
        func `an initializer that does more or other than that is none`(body: Swift::String) {
            #expect(Self.count(Self.store(body)) == 0)
        }

        @Test
        func `an initializer without a body or without a database is none`() {
            let body = "{ self.init(list: { try await database.read { all($0) } }) }"
            #expect(Self.count("protocol P { init(database: SQL.Database) }") == 0)
            #expect(Self.count("extension Store { init(database: Reader) \(body) }") == 0)
            #expect(Self.count("extension Store { init(_ database: SQL.Database) \(body) }") == 1)
            #expect(Self.count("extension Store { init(database other: SQL.Database) \(body) }") == 0)
        }
    }
#endif
