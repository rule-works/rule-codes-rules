#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Naming

    extension `Lint.Rule Tests` {
        @Suite
        struct `Naming.Witness Tests` {
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`Naming.Witness Tests` {
        static let manifest = """
            // swift-tools-version: 6.4
            import PackageDescription
            let package = Package(
                name: "sql",
                dependencies: [.package(url: "https://github.com/rule-codes/iso-9075", branch: "main")],
                targets: [.target(name: "SQL", dependencies: [.product(name: "ISO 9075", package: "iso-9075")])]
            )
            """

        static let upstream = """
            public protocol Statement {
                func execute(_ count: Int) -> Int
                init(queryOutput: Int)
            }
            """

        static func source(conforming: Bool) -> String {
            """
            public struct Runner\(conforming ? ": Statement" : "") {
                public func execute(_ count: Int) -> Int { count }
                public init(queryOutput: Int) {}
            }
            """
        }

        static func findings(conforming: Bool, checkout: Bool) throws(Lint.Source.Fixture.Failure) -> [Diagnostic.Record] {
            var files = [
                "Package.swift": manifest,
                "Sources/SQL/Runner.swift": source(conforming: conforming),
            ]
            if checkout {
                files[".build/checkouts/iso-9075/Package.swift"] = "let package = Package(name: \"iso-9075\")"
                files[".build/checkouts/iso-9075/Sources/ISO 9075/Statement.swift"] = upstream
            }
            let fixture = try Lint.Source.Fixture(files: files)
            let parsed = fixture.parsed("Sources/SQL/Runner.swift")
            return [Lint.Rule.`int public parameter`, Lint.Rule.`compound identifier`].flatMap { rule in
                rule.`sparing witnesses`.observe(parsed, .warning).findings
            }
        }
    }

    extension `Lint.Rule Tests`.`Naming.Witness Tests`.Integration {
        @Test
        func `a witness of a protocol under build checkouts is spared`() throws {
            let findings = try `Lint.Rule Tests`.`Naming.Witness Tests`.findings(conforming: true, checkout: true)
            #expect(findings.isEmpty)
        }

        @Test
        func `the same declarations without the conformance are still reported`() throws {
            let findings = try `Lint.Rule Tests`.`Naming.Witness Tests`.findings(conforming: false, checkout: true)
            #expect(findings.contains { $0.location.line == 2 })
            #expect(findings.contains { $0.location.line == 3 })
        }

        @Test
        func `without the checkout the protocol is unknown and the declarations are reported`() throws {
            let findings = try `Lint.Rule Tests`.`Naming.Witness Tests`.findings(conforming: true, checkout: false)
            #expect(findings.contains { $0.location.line == 2 })
            #expect(findings.contains { $0.location.line == 3 })
        }
    }

    extension `Lint.Rule Tests`.`Naming.Witness Tests` {
        static func key(_ member: Swift::String) -> Swift::String? {
            Parser.parse(source: "struct S { \(member) }").statements.first
                .flatMap { $0.item.as(StructDeclSyntax.self) }.flatMap { Naming.Witness.members($0.memberBlock).first }.flatMap(Naming.Witness.key)
        }

        @Test(arguments: [
            ("func `run`(a b: Int, _ c: Int) {}", "run(a:_:)"), ("func run() {}", "run()"), ("static func + (lhs: S, rhs: S) -> S { lhs }", "+(_:_:)"),
            ("static prefix func - (a: S) -> S { a }", "-(_:)"), ("init(a: Int, _ b: Int) {}", "init(a:_:)"), ("subscript(a: Int, b c: Int) -> Int { 0 }", "subscript(_:b:)"),
            ("var `default`: Int { 0 }", "default"), ("associatedtype Element", "Element"), ("typealias Element = Int", "Element"), ("struct Element {}", "Element"),
            ("enum `Type` {}", "Type"),
        ])
        func `a member is known by its name and labels, as a requirement is`(member: Swift::String, key: Swift::String) {
            #expect(Self.key(member) == key, "\(member)")
        }

        @Test(arguments: ["var a = 1, b = 2", "var (a, b) = c", "deinit {}", "case a"])
        func `what meets no requirement has no key`(member: Swift::String) {
            #expect(Self.key(member) == nil, "\(member)")
        }

        @Test
        func `a member under a condition is a member, in each branch`() {
            #expect(Self.key("#if DEBUG\nfunc run() {}\n#endif") == "run()")
            let tree = Parser.parse(source: "struct S {\n#if A\n#if B\nvar a = 1\n#endif\n#else\nvar b = 1\n#endif\n}")
            let block = tree.statements.first?.item.as(StructDeclSyntax.self)?.memberBlock
            #expect(block.map { Naming.Witness.members($0).compactMap(Naming.Witness.key) } == ["a", "b"])
        }

        @Test(arguments: [
            ("A.B", "A.B"), ("A<Int, B<C>>.D", "A.D"), ("`A` . B", "A.B"), ("Mod::A.B", "A.B"), ("A<B>.C<D>", "A.C"), ("", ""), ("A>.B", "A.B"),
        ])
        func `a path is written without arguments, module and quotes`(text: Swift::String, path: Swift::String) {
            #expect(Naming.Witness.path(text) == path, "\(text)")
        }

        @Test
        func `the paths of a clause leave out what it suppresses`() {
            func paths(_ clause: Swift::String) -> [Swift::String] {
                Naming.Witness.paths(Parser.parse(source: "struct S\(clause) {}").statements.first?.item.as(StructDeclSyntax.self)?.inheritanceClause)
            }
            #expect(paths(": A & B, ~Copyable, C.D & ~Escapable") == ["A", "B", "C.D"])
            #expect(paths("") == [])
        }

        @Test
        func `a protocol is known by its whole path`() {
            let source = """
                extension Outer.Inner { public enum Name { public protocol Walk: Base { func walk() } } }
                protocol Base { var a: Int { get }; struct Ignored {} }
                struct Holder { func f() {} }
                """
            let found = Naming.Witness.protocols(in: Parser.parse(source: source))
            #expect(Swift::Set(found.keys) == ["Outer.Inner.Name.Walk", "Base"])
            #expect(found["Outer.Inner.Name.Walk"]?.refines == ["Base"])
            #expect(found["Outer.Inner.Name.Walk"]?.requirements == ["walk()"])
        }

        @Test
        func `a contract is found by its whole path, else by the end of either`() {
            func contract(_ name: Swift::String, refines: [Swift::String] = []) -> Naming.Witness.Contract { .init(refines: refines, requirements: [name]) }
            let known = ["Outer.Walk": contract("a", refines: ["Base"]), "Base": contract("b", refines: ["Outer.Walk"]), "Sequence": contract("own")]
            #expect(Naming.Witness.requirements(of: ["Outer.Walk"], in: known) == ["a", "b"])
            #expect(Naming.Witness.requirements(of: ["Walk"], in: known) == ["a", "b"])
            #expect(Naming.Witness.requirements(of: ["Module.Outer.Walk"], in: known) == ["a", "b"])
            #expect(Naming.Witness.requirements(of: ["alk"], in: known) == [])
            #expect(Naming.Witness.requirements(of: ["Unknown", "Unknown"], in: known) == [])
            #expect(Naming.Witness.requirements(of: ["Swift.Sequence"], in: known) == ["own"])
            #expect(Naming.Witness.requirements(of: ["Sequence"], in: [:]).contains("makeIterator()"))
        }

        static func lines(_ source: Swift::String) -> [Swift::String] {
            Lint.Rule.`int public parameter`.`sparing witnesses`.observe(Lint.Source.parsed(from: source, file: "Sources/X/File.swift"), .warning)
                .findings.map { "\($0.location.line)" }
        }

        @Test
        func `each member that a protocol of the file asks for is spared, its body and the rest are not`() {
            let contract = "protocol Walk { func walk(a: Int); init(b: Int); subscript(c: Int) -> Int { get }; associatedtype Nested }\n"
            #expect(Self.lines(contract + "public struct S: Walk {\npublic func walk(a: Int) {}\npublic func run(a: Int) {}\n}") == ["4"])
            #expect(Self.lines(contract + "public struct S: Walk {\npublic init(b: Int) {}\npublic subscript(c: Int) -> Int { 0 }\n}").isEmpty)
            #expect(Self.lines(contract + "public struct S {}\nextension S: Walk {}\nextension S {\npublic func walk(a: Int) {}\n}").isEmpty)
            #expect(Self.lines(contract + "public struct S: Walk {\npublic struct Nested {\npublic func run(a: Int) {}\n}\n}") == ["4"])
            #expect(Self.lines(contract + "public struct S {\npublic func walk(a: Int) {}\n}") == ["3"])
            #expect(Self.lines("public protocol Walk: Base {\npublic func walk(a: Int)\n}\nprotocol Base { func walk(a: Int) }") == ["2"])
            #expect(Self.lines("public struct S: Unknown {\npublic func walk(a: Int) {}\n}\npublic struct T {}") == ["2"])
            #expect(Self.lines(contract + "extension Outer.S: Walk {}\npublic struct S {\npublic func walk(a: Int) {}\n}").isEmpty)
        }

        @Test
        func `a member is spared up to its body, and one without a body to its end`() {
            func head(_ member: Swift::String) -> Swift::String? {
                let source = "struct S { \(member) }"
                let block = Parser.parse(source: source).statements.first?.item.as(StructDeclSyntax.self)?.memberBlock
                return block.flatMap { Naming.Witness.members($0).first }.map { decl in
                    Swift::String(decoding: source.utf8.prefix(Naming.Witness.Finder.head(decl).utf8Offset).dropFirst("struct S { ".utf8.count), as: Swift::UTF8.self)
                }
            }
            #expect(head("func f(a: Int) { 1 }") == "func f(a: Int) ")
            #expect(head("func f(a: Int)") == "func f(a: Int)")
            #expect(head("init(a: Int) { 1 }") == "init(a: Int) ")
            #expect(head("subscript(a: Int) -> Int { 1 }") == "subscript(a: Int) -> Int ")
            #expect(head("var a: Int { 1 }") == "var a: Int ")
            #expect(head("var a: Int = 1") == "var a: Int = 1")
            #expect(head("struct T { var a = 1 }") == "struct T ")
            #expect(head("typealias T = Int") == "typealias T = Int")
        }

        @Test
        func `the protocols of a package and its checkouts are read, the package's own first`() throws {
            let contract = { (name: Swift::String) in "public protocol Walk { func \(name)() }\n" }
            let fixture = try Lint.Source.Fixture(files: [
                "Package.swift": """
                let package = Package(name: "own", dependencies: [
                    .package(url: "https://github.com/acme/first.git", branch: "main"), .package(url: "https://github.com/acme/Second/", branch: "main"),
                    .package(url: "third", branch: "main"), .package(url: "https://github.com/acme/absent", branch: "main"), .package(path: "Local"),
                    .package(path: "Missing"), .package(name: name), .product(name: "x", package: "y"),
                ])
                """,
                "Sources/Own/Walk.swift": contract("own"), "Sources/Own/Other.swift": "struct Other {}\n",
                "Sources/Own/Ahead.swift": contract("ahead"),
                ".build/checkouts/first/Package.swift": "", ".build/checkouts/first/Sources/First/Walk.swift": contract("first") + "public protocol First {}\n",
                ".build/checkouts/second/Package.swift": "", ".build/checkouts/second/Sources/Second/A.swift": "public protocol Second {}\n",
                "Local/Package.swift": "", "Local/Sources/Local/A.swift": "public protocol Local {}\n",
            ])
            #expect(
                Naming.Witness.checkouts(root: fixture.root)
                    == ["/Local", "/.build/checkouts/first", "/.build/checkouts/second"].map { fixture.root + $0 }
            )
            let found = Naming.Witness.package(root: fixture.root)
            #expect(Swift::Set(found.keys) == ["Walk", "First", "Second", "Local"])
            #expect(found["Walk"]?.requirements == ["own()"])
            Lint.Source.Fixture.remove(fixture.root + "/Sources")
            #expect(Naming.Witness.package(root: fixture.root)["Walk"]?.requirements == ["own()"])
            #expect(Naming.Witness.package(root: "").isEmpty)
            #expect(Naming.Witness.package(root: "a\0b").isEmpty)
            #expect(Naming.Witness.checkouts(root: fixture.root + "/Local/Sources").isEmpty)
        }
    }
#endif
