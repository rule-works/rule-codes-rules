#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_SQL

    @Suite
    struct `Lint.SQL.Migration Tests` {
        @Suite struct Unit {}
    }

    extension `Lint.SQL.Migration Tests`.Unit {
        static let lock = """
            Census 6 3504c0dff5b86be3a94a0bfa2d0d692c6740dd94a9ff4208f85290e537359362
            Census 16 8872c23b59e8258fd01f460548dba12225de213d72889b0b54f22137df0f4bdc
            """

        @Test
        func `a migration the lock names is locked`() {
            #expect(Lint.SQL.Migration.isLocked("Sources/Census Schema/Census_Schema.Version6.swift", by: Self.lock))
            #expect(Lint.SQL.Migration.isLocked("Sources/Census Schema/Census_Schema.Version16.swift", by: Self.lock))
        }

        @Test
        func `a migration the lock does not name, and a file without a version, are not locked`() {
            #expect(!Lint.SQL.Migration.isLocked("Sources/Census Schema/Census_Schema.Version1.swift", by: Self.lock))
            #expect(!Lint.SQL.Migration.isLocked("Sources/Census Schema/Census_Schema.Version26.swift", by: Self.lock))
            #expect(!Lint.SQL.Migration.isLocked("Sources/Census Schema/Census_Schema.swift", by: Self.lock))
        }

        @Test
        func `a source that is not read from a package has no lock`() {
            let source = Lint.Source.parsed(from: "enum Version6 {}", file: "Sources/Census Schema/Census_Schema.Version6.swift")
            #expect(Lint.SQL.Migration.lock(beside: source) == nil)
        }

        @Test(arguments: [
            ("ALTER TABLE a ADD COLUMN b TEXT NOT NULL", true, true),
            ("ALTER TABLE a ADD COLUMN b TEXT NOT NULL ON CONFLICT REPLACE DEFAULT ''", false, true),
            ("ALTER TABLE a ADD COLUMN b TEXT NOT NULL DEFAULT ''", true, false),
            ("ALTER TABLE a ADD COLUMN b TEXT", false, false),
        ])
        func `a required column carries the clause that every engine of its schema can read`(
            statement: Swift::String,
            alone: Swift::Bool,
            both: Swift::Bool
        ) throws {
            let file = "Sources/Census Schema/V2.swift"
            let source = "let v2 = Version { db in try #sql(\"\(statement)\").execute(db) }"
            let server = "let package = Package(dependencies: [.package(url: \"https://github.com/rule-codes/postgresql\", branch: \"main\")])"
            for (manifest, isFound) in [("let package = Package(name: \"census-server\")", alone), (server, both)] {
                let fixture = try Lint.Source.Fixture(files: [
                    "Package.swift": "let package = Package(name: \"census\")", "census-server/Package.swift": manifest, file: source,
                ])
                let findings = Lint.Rule.`schema migration`.observe(fixture.parsed(file), .warning).findings
                #expect(findings.count == (isFound ? 1 : 0), "\(manifest)")
                #expect(findings.allSatisfy { $0.message.contains("also runs on PostgreSQL") == (manifest == server) })
            }
        }

        @Test(arguments: [("", false), ("Version6", true), ("a/Version6.swift", true), ("a/Version.swift", false), ("Version٦.swift", false), ("Version60.swift", false)])
        func `a version is the number at the end of a file's name`(file: Swift::String, isLocked: Swift::Bool) {
            #expect(Lint.SQL.Migration.isLocked(file, by: "census 6 abc\nx y\n") == isLocked)
        }

        @Test
        func `a version the lock beside it names is not judged, and one it does not name is`() throws {
            let source = "let v = Version { db in try db.execute(\"DELETE\") }"
            let fixture = try Lint.Source.Fixture(files: [
                "Sources/Census Schema/V1.swift": source, "Sources/Census Schema/V2.swift": source, "Sources/Census Schema/Migrations.lock": "census 1 abc\n", "V1.swift": source,
            ])
            let rule = Lint.Rule.`schema migration`
            #expect(rule.observe(fixture.parsed("Sources/Census Schema/V1.swift"), .warning).applicability == .inapplicable)
            #expect(rule.observe(fixture.parsed("Sources/Census Schema/V2.swift"), .warning).findings.count == 1)
            #expect(Lint.SQL.Migration.lock(beside: fixture.parsed("V1.swift")) == nil)
        }

        @Test(arguments: [
            "let v = Version { db in try execute(\"DELETE\") }", "let v = Version { db in try db.execute(statement) }", "let v = Version { db in try db.execute() }",
            "let v = Version { db in try db.run(\"DELETE\") }", "let v = Version { db in try #query(\"ADD COLUMN b NOT NULL\") }",
        ])
        func `only a string given to execute is a finding`(source: Swift::String) {
            let parsed = Lint.Source.parsed(from: source, file: "Sources/Census Schema/V3.swift")
            #expect(Lint.Rule.`schema migration`.observe(parsed, .warning).findings.count == (source.contains("try execute") ? 1 : 0))
        }

        @Test
        func `a schema is shared where its own manifest or one a folder below names postgresql`() throws {
            let source = "let v2 = Version { db in try #sql(\"ALTER TABLE a ADD COLUMN b TEXT NOT NULL DEFAULT ''\").execute(db) }"
            let file = "Sources/Census Schema/V2.swift"
            for (manifest, isShared) in [
                ("url: \"https://github.com/rule-codes/postgresql\"", true), ("url: \"https://github.com/rule-codes/postgresql.git\"", true),
                (".product(name: \"PostgreSQL\", package: \"postgresql\")", true), ("url: \"https://github.com/rule-codes/postgresql-client\"", false),
            ] {
                let fixture = try Lint.Source.Fixture(files: ["Package.swift": manifest, file: source])
                #expect(Lint.SQL.Migration.isShared(fixture.parsed(file)) == isShared, "\(manifest)")
                let skipped = try Lint.Source.Fixture(files: [".build/Package.swift": manifest, file: source])
                #expect(Lint.SQL.Migration.isShared(skipped.parsed(file)) == false)
            }
            #expect(Lint.SQL.Migration.isShared(Lint.Source.parsed(from: source, file: Lint.Source.Name(file))) == false)
        }
    }
#endif
