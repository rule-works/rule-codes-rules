#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import Testing

    @testable import Rule_Linter_Rule_Feature

    @Suite
    struct `Lint.Rule.Method.Sugar Tests` {
        @Test
        func `controls hold`() {
            for outcome in Lint.Rule.`method sugar`.outcomes() {
                #expect(outcome.holds, "\(outcome)")
            }
        }

        @Test
        func `in a core target logic is static and a method only forwards, while a feature writes methods freely`() {
            let source = """
                extension Snapshot {
                  static func health(of entry: Entry, in snapshot: Self) -> Health { snapshot.healths[entry.pid] ?? .idle }
                  func health(_ entry: Entry) -> Health { Self.health(of: entry, in: self) }
                  func origin(_ entry: Entry) -> Origin { origins[entry.pid] ?? Origin(entry) }
                }
                """
            let core = Lint.Rule.`method sugar`.observe(
                Lint.Source.parsed(from: source, file: "Sources/Spindles/Snapshot.swift", path: Path::Path(stringLiteral: "Sources/Spindles/Snapshot.swift")),
                .warning
            )
            .findings
            let feature = Lint.Rule.`method sugar`.observe(
                Lint.Source.parsed(from: source, file: "Sources/App Feature/Snapshot.swift", path: Path::Path(stringLiteral: "Sources/App Feature/Snapshot.swift")),
                .warning
            ).findings
            #expect(core.map { "\($0.location.line)" } == ["4"])
            #expect(feature.isEmpty)
        }

        @Test
        func `a composition in an app or server leaf writes methods freely, as a feature does`() {
            let source = """
                extension Dependency.Values {
                  mutating func bootstrap() { stats = .live }
                }
                """
            for path in ["orchard-app/Sources/Orchard App/Bootstrap.swift", "acme-books-server/Sources/Acme Books Server/Bootstrap.swift"] {
                let findings = Lint.Rule.`method sugar`.observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(path), path: Path::Path(stringLiteral: path)), .warning).findings
                #expect(findings.isEmpty, "\(path)")
            }
            let core = Lint.Rule.`method sugar`.observe(
                Lint.Source.parsed(from: source, file: "Sources/Orchard/Bootstrap.swift", path: Path::Path(stringLiteral: "Sources/Orchard/Bootstrap.swift")),
                .warning
            )
            .findings
            #expect(core.count == 1)
        }
    }

    extension `Lint.Rule.Method.Sugar Tests` {
        static func count(_ member: Swift::String, in owner: Swift::String = "extension Snapshot", with rest: Swift::String = "") -> Swift::Int {
            let source = "\(owner) {\n\(member)\n}\n\(rest)"
            return Lint.Rule.`method sugar`.observe(
                Lint.Source.parsed(from: source, file: "Sources/Spindles/Snapshot.swift", path: Path::Path(stringLiteral: "Sources/Spindles/Snapshot.swift")),
                .warning
            ).findings.count
        }

        @Test(arguments: [
            "func a() -> Int { return Self.a(of: self) }", "func a() async throws -> Int { try await Self.a(of: self) }", "func a() -> Int { .init(self) }",
            "func a() -> Total { Total(self) }", "func a() -> Total { Total<Int>(self) }", "func a() -> Total { Total.sum(self) }",
            "mutating func a() { Self.a(of: &self) }", "func a() -> Int { self[0] }", "var a: Total { Total(self) }", "var a: Total { Total<Int>(self) }",
            "var a: Total { Total.init(self) }", "var a: Total { Outer.Total(self) }",
        ])
        func `a member that only passes self on is sugar`(member: Swift::String) {
            #expect(Self.count(member) == 0, "\(member)")
        }

        @Test(arguments: [
            "func a() -> Int { let b = 1; return b }", "func a() { let b = 1 }", "func a() { return }", "func a() -> Int { make()(self) }",
            "func a() -> Int { total(self) }", "func a() -> Int { .sum(self) }", "func a() -> Int { rows.sum(self) }", "func a() -> Int { rows[0] }",
            "func a() -> Total { Total(rows) }", "var a: Int { Self.a(of: self) }", "var a: Int { make()(self) }", "var a: Int { total(self) }",
            "var a: Int { get { let b = 1; return b } }", "func a() -> Int { make<Int>(self) }", "var a: Int { make<Int>(self) }",
        ])
        func `a member that does more holds logic`(member: Swift::String) {
            #expect(Self.count(member) == 1, "\(member)")
        }

        @Test(arguments: ["@objc", "@IBAction", "@Test", "@Testing.Test", "static", "override"])
        func `what a framework calls, and what is static, is exempt`(attribute: Swift::String) {
            #expect(Self.count("\(attribute) func a() -> Int { rows.count }") == 0, "\(attribute)")
            #expect(Self.count("@inlinable public func a() -> Int { rows.count }") == 1)
            #expect(Self.count("#if DEBUG\n@inlinable\n#endif\nfunc a() -> Int { rows.count }") == 1)
        }

        @Test
        func `a statement of SQL reads as one, a member of a protocol is not judged`() {
            #expect(Self.count("var rows: SQL.Select { all.where(b) }") == 0)
            #expect(Self.count("func rows() -> SQL.Select { all.where(b) }") == 0)
            #expect(Self.count("func rows() -> SQL.Select { let a = 1; return a }") == 1)
            #expect(Self.count("func rows() -> Self { all.where(b) }", in: "extension SQL.Select") == 0)
            #expect(Self.count("func rows() -> Self { all.where(b) }", in: "extension Select") == 1)
            #expect(Self.count("func rows() -> Int { all.count }", in: "extension Listed", with: "enum Outer { protocol Listed {} }") == 0)
            #expect(Self.count("func rows() -> Int { all.count }", in: "extension Outer.Listed", with: "protocol Listed { func other() }") == 0)
            #expect(Self.count("func rows() -> Int { all.count }", in: "protocol Listed") == 0)
            #expect(Self.count("func rows() -> Int { all.count }", in: "actor Listed") == 0)
        }

        @Test
        func `what a protocol asks for is the protocol's, also through a name that several protocols share`() {
            let rows = "func rows() -> Int { all.count }"
            #expect(Self.count(rows, in: "extension Box<Int>: Listed", with: "protocol Listed { func rows() }") == 0)
            #expect(Self.count(rows, in: "extension Box<Int>: Listed", with: "protocol Listed { func other() }") == 1)
            let shared = "enum A { protocol Interface { func a() } }\nenum C { protocol Interface { func rows() } }\nprotocol Desk: A.Interface {}"
            #expect(Self.count(rows, in: "struct Table: Desk", with: shared) == 0)
        }

        @Test
        func `a marker asks for nothing, and an unknown protocol further up may ask for anything`() {
            let rows = "func rows() -> Int { all.count }"
            #expect(Self.count(rows, in: "struct Table: Sendable, Equatable") == 1)
            #expect(Self.count(rows, in: "struct Table: Vendor.Root") == 0)
            func table(_ root: Swift::String) -> Swift::Int {
                let protocols = """
                    enum A { protocol Interface: B.Interface, Base.Desk {} }
                    enum B { protocol Interface { func b() } }
                    enum Base { protocol Desk: \(root) { func d() } }
                    enum Own { protocol Root { func o() } }
                    """
                return Self.count(rows, in: "struct Table: A.Interface", with: protocols)
            }
            #expect(table("Own.Root") == 1)
            #expect(table("Vendor.Root") == 0)
        }

        @Test
        func `a subscript, a closure and a function inside a function are not members`() {
            #expect(Self.count("subscript(a: Int) -> Int { func b() -> Int { rows.count }; return b() }") == 0)
            #expect(Self.count("static func a() -> Int { func b() -> Int { rows.count }; return b() }") == 0)
            #expect(Lint.Rule.Sugar.collect(in: Parser.parse(source: "subscript(a: Int) -> Int { var b: Int { 1 }; return b }\nrun { func d() {} }")).isEmpty)
        }

        @Test
        func `a member under a condition is left to the build that has it`() {
            #expect(Self.count("#if DEBUG\nfunc a() -> Int { rows.count }\n#endif") == 0)
        }
    }
#endif
