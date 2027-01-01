#if Command
    public import Lint_Place
    internal import Rule

    extension Lint.Definition {
        public static var `fetch call`: Self {
            Self(
                Rule(
                    "fetch call",
                    statement: "A statement is fetched through its fetch view, not with `fetchAll`, `fetchOne` or `fetchCount`.",
                    reason: "Those are the driver's own plumbing, below the typed statement.",
                    basis: .judgement(nil),
                    fix: "write `statement.fetch.all(connection)`, `.fetch.one(connection)` or `.fetch.count(connection)`; a "
                        + "hand-written `#sql` gets a result type, `#sql(\"…\", as: Row.self)`, and is fetched the same way.",
                    check: .detector(
                        sees: "every call of a member with one of those three names",
                        repair: .cheap
                    )
                ),
                applies: .not(.tests),
                examples: [
                    .breach(
                        "on a connection",
                        at: "Sources/Controls Store/Ids.swift",
                        """
                        func ids(_ connection: borrowing SQLite.Connection) throws -> [SQLite.Row] {
                          try connection.fetchAll(statement.query) { row in SQLite.Row(row) }
                        }
                        """
                    ),
                    .breach(
                        "on a type",
                        at: "Sources/Controls Store/Count.swift",
                        """
                        func count(_ db: borrowing SQLite.Connection) throws -> Int? {
                          try Int.fetchOne(db, Item.count())
                        }
                        """
                    ),
                    .passes(
                        "through the view",
                        at: "Sources/Controls Store/Items.swift",
                        """
                        func items(_ db: borrowing SQLite.Connection) throws -> [Item] {
                          try Item.order(by: \\.id).fetch.all(db)
                        }
                        """
                    ),
                ]
            )
        }
    }
#endif
