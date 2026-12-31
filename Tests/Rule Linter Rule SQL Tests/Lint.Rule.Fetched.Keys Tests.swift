#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_SQL

    @Suite
    struct `Lint.Rule.Fetched.Keys Tests` {
        @Suite struct Unit {}
    }

    extension `Lint.Rule.Fetched.Keys Tests` {
        static func findings(_ source: Swift::String, file: Swift::String = "Sources/Controls Store/Store.swift") -> [Diagnostic.Record] {
            Lint.Rule.`fetched keys`.observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(file)), .warning).findings
        }
    }

    extension `Lint.Rule.Fetched.Keys Tests`.Unit {
        @Test(arguments: [
            "func f() throws { let ids = try Item.ids.fetch.all(db); _ = try Page.where { $0.item.in(ids) }.fetch.all(db) }",
            "func f() throws { let ids = try Item.ids.fetch.all(db); _ = try Page.where { $0.item.notIn(ids) }.fetch.count(db) }",
            "func f() throws { let rows = try Item.fetch.all(db); _ = try Page.among(rows.map(\\.id)).fetch.all(db) }",
            "func f() throws { let rows = try Item.fetch.all(db); let ids = rows.map(\\.id); try Page.removal(of: ids).execute(db) }",
            "func f() throws { let ids = Set(try Item.ids.fetch.all(db)); let pages = Page.where { $0.item.in(ids) }; _ = pages }",
            "func f() throws { try Page.removal(of: Item.ids.fetch.all(db)).execute(db) }",
            "func f() async throws { let ids = try await database.read { db in try Item.ids.fetch.all(db) }; _ = try Page.where { $0.item.in(ids) }.fetch.all(db) }",
            "func f() throws { let ids = Set(try Item.ids.fetch.all(db)); _ = try Page.among(ids.sorted()).fetch.all(db) }",
            "func f() throws { var ids = excluded; ids.formUnion(try Item.ids.fetch.all(db)); _ = try Page.barred(ids).fetch.all(db) }",
            "func f() throws { var ids: Set<Int> = []; ids = Set(try Item.ids.fetch.all(db)); _ = try Page.among(ids).fetch.all(db) }",
            "func f() throws { var ids: [Int] = []; ids += try Item.ids.fetch.all(db); _ = try Page.among(ids).fetch.all(db) }",
            "func f() async throws { let ids = try await database.read { db in return try Item.ids.fetch.all(db) }; _ = try Page.where { $0.item.in(ids) }.fetch.all(db) }",
            "func f() async throws { let ids = try await database.read { db in log(); return try Item.ids.fetch.all(db) }; _ = try Page.where { $0.item.in(ids) }.fetch.all(db) }",
            "func f() async throws { let ids = try await database.read(body: { db in try Item.ids.fetch.all(db) }); _ = try Page.where { $0.item.in(ids) }.fetch.all(db) }",
            "func f() throws { let ids = try Item.ids.fetch.all(db); _ = try Page.where { $0.item.not(in: ids) }.fetch.all(db) }",
            "func f() throws { let ids = try Item.ids.fetch.all(db); let same = ids; _ = try Page.among(same).fetch.all(db) }",
        ])
        func `read rows that a later statement binds are found`(source: Swift::String) {
            #expect(`Lint.Rule.Fetched.Keys Tests`.findings(source).count == 1)
        }

        @Test(arguments: [
            "func f() throws { let rows = try Item.fetch.all(db); return rows.map(Row.init) }",
            "func f() throws { let rows = try Item.fetch.all(db); let pages = try Page.fetch.all(db); return Answer(rows, pages) }",
            "func f(_ ids: [Int]) throws { _ = try Page.where { $0.item.in(ids) }.fetch.all(db) }",
            "func f() throws { let one = try Item.fetch.one(db); _ = try Page.of(one).fetch.all(db) }",
            "func f() throws { let ids = try Item.delete().returning(\\.id).fetch.all(db); try Page.removal(of: ids).execute(db) }",
            "func f() throws { let rows = try Item.fetch.all(db); print(rows); _ = try Page.of(item).fetch.all(db) }",
            "func f() async throws { let n = try await database.read { db in let rows = try Item.fetch.all(db); return rows.count }; _ = try Page.limit(n).fetch.all(db) }",
            "func f() throws { total = base - (try Item.ids.fetch.all(db)); _ = try Page.among(total).fetch.all(db) }",
            "func f() throws { let read = { db in try Item.ids.fetch.all(db) }; _ = try Page.where { $0.item.in(read) }.fetch.all(db) }",
            "func f() throws { let ids = try Item.ids.fetch.all(db); _ = Page.not(at: ids) }",
            "func f() async throws { let ids = try await database.read { db in try Item.ids.fetch.all(db); return 1 }; _ = try Page.where { $0.item.in(ids) }.fetch.all(db) }",
            "func f() throws { let ids = Dictionary(try Item.ids.fetch.all(db)); _ = try Page.where { $0.item.in(ids) }.fetch.all(db) }",
            "func f() throws { ids != (try Item.ids.fetch.all(db)); _ = try Page.among(ids).fetch.all(db) }",
        ])
        func `rows that stay in Swift, and rows of a write, are not found`(source: Swift::String) {
            #expect(`Lint.Rule.Fetched.Keys Tests`.findings(source).isEmpty)
        }

        @Test
        func `rows that two statements bind are found at each, and rows bound twice in one are found once`() {
            let twice = "func f() throws { let ids = try Item.ids.fetch.all(db); try A.removal(of: ids).execute(db); try B.removal(of: ids).execute(db) }"
            #expect(`Lint.Rule.Fetched.Keys Tests`.findings(twice).count == 2)
            let renamed = "func f() throws { let ids = try Item.ids.fetch.all(db); let a = ids; let b = a; let c = a; try A.removal(of: ids).execute(db); a; b; c }"
            #expect(`Lint.Rule.Fetched.Keys Tests`.findings(renamed).count == 1)
            let both = "func f() throws { var a = try Item.fetch.all(db); a = try Page.fetch.all(db); try A.removal(of: a).execute(db) }"
            #expect(`Lint.Rule.Fetched.Keys Tests`.findings(both).count == 1)
        }
    }
#endif
