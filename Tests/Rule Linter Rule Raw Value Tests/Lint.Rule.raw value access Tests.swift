#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Raw_Value

    extension `Lint.Rule Tests` {
        @Suite
        struct `raw value access Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`raw value access Tests` {
        static func findings(in source: String, file: String = "test.swift") -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`raw value access`.observe(parsed, .warning).findings
        }

        static func findings(
            in source: String,
            types: Set<String>
        ) -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, types: types)
            return Lint.Rule.`raw value access`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`raw value access Tests`.`Edge Case` {
        @Test
        func `brand-owner run self-suppresses raw value access (§A)`() {
            let findings = `Lint.Rule Tests`.`raw value access Tests`.findings(
                in: "func op(tag: MyTag) { let raw = tag.rawValue; use(raw) }",
                types: ["Cardinal"]
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `consumer run still fires raw value access (§A)`() {
            let findings = `Lint.Rule Tests`.`raw value access Tests`.findings(
                in: "func op(tag: MyTag) { let raw = tag.rawValue; use(raw) }",
                types: ["SomeConsumerType"]
            )
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`raw value access Tests`.Unit {
        @Test
        func `rawValue access inside function body is flagged`() {
            let source = """
                func op(tag: MyTag) {
                    let raw = tag.rawValue
                    use(raw)
                }
                """
            let findings = `Lint.Rule Tests`.`raw value access Tests`.findings(in: source)
            #expect(findings.count == 1)
            if findings.count == 1 {
                #expect(findings[0].identifier == "raw value access")
            }
        }

        @Test
        func `ordinary position vocabulary is not treated as raw value access`() {
            let source = """
                func op(index: MyIndex) {
                    let p = index.position
                    use(p)
                }
                """
            let findings = `Lint.Rule Tests`.`raw value access Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`raw value access Tests`.`Edge Case` {
        @Test
        func `rawValue at top-level type scope is NOT flagged`() {
            let source = """
                struct Foo {
                    static let max = MyTag.rawValue
                }
                """
            let findings = `Lint.Rule Tests`.`raw value access Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `rawValue access inside a shorthand computed getter is flagged`() {
            let source = """
                struct Wrapper {
                    var stripped: Int32 { tag.rawValue }
                }
                """
            let findings = `Lint.Rule Tests`.`raw value access Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `rawValue access inside a shorthand subscript getter is flagged`() {
            let source = """
                struct Wrapper {
                    subscript(index: Int) -> Int32 { tags[index].rawValue }
                }
                """
            let findings = `Lint.Rule Tests`.`raw value access Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `unrelated member access is NOT flagged`() {
            let source = """
                func op(tag: MyTag) {
                    let n = tag.name
                    use(n)
                }
                """
            let findings = `Lint.Rule Tests`.`raw value access Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `Type case rawValue is NOT flagged - enum case access disambiguation`() {
            let source = """
                func op() {
                    let s = Visibility.public.rawValue
                    use(s)
                }
                """
            let findings = `Lint.Rule Tests`.`raw value access Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `qualified Type case rawValue is NOT flagged`() {
            let source = """
                func op() {
                    let s = Lint.Visibility.public.rawValue
                    use(s)
                }
                """
            let findings = `Lint.Rule Tests`.`raw value access Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `instance rawValue is still flagged - Tagged consumer access`() {
            let source = """
                func op(tag: MyTag) {
                    let r = tag.rawValue
                    use(r)
                }
                """
            let findings = `Lint.Rule Tests`.`raw value access Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `self tag rawValue is still flagged`() {
            let source = """
                struct Holder {
                    var tag: MyTag
                    func op() {
                        let r = self.tag.rawValue
                        use(r)
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`raw value access Tests`.findings(in: source)
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`raw value access Tests`.`Edge Case` {
        @Test
        func `self rawValue assignment inside declaring init is NOT flagged`() {
            let source = """
                public struct ID: RawRepresentable {
                    public let rawValue: Int32
                    public init(rawValue: Int32) {
                        self.rawValue = rawValue
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`raw value access Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `brand rawValue consumption inside adapter extension init is NOT flagged`() {
            let source = """
                extension Kernel.Socket.Address.IPv4 {
                    public init(ip: IPv4.Address, port: UInt16 = 0) {
                        let address: UInt32 = ip.rawValue
                        self.init(address: address.bigEndian, port: port)
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`raw value access Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `rawValue inside a closure nested in an init is still flagged`() {
            let source = """
                struct Holder {
                    init(tags: [MyTag]) {
                        self.values = tags.map { tag in tag.rawValue }
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`raw value access Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `rawValue in ordinary function body is still flagged after II-1`() {
            let source = """
                func send(tag: MyTag) {
                    transmit(tag.rawValue)
                }
                """
            let findings = `Lint.Rule Tests`.`raw value access Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `rawValue access inside a deinit body is flagged`() {
            let source = """
                final class Owner {
                    let x: MyTag
                    deinit {
                        log(x.rawValue)
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`raw value access Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `rawValue access inside an explicit subscript body is flagged`() {
            let source = """
                struct Table {
                    subscript(i: Int) -> Int {
                        get { tags[i].rawValue }
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`raw value access Tests`.findings(in: source)
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`raw value access Tests`.`Edge Case` {
        @Test
        func `Self-typed operator parameters are NOT flagged`() {
            let source = """
                extension Cardinal {
                    public static func + (lhs: Self, rhs: Self) -> Self {
                        Cardinal(lhs.rawValue + rhs.rawValue)
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`raw value access Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `a parameter written as the enclosing type name is NOT flagged`() {
            let source = """
                extension Cardinal {
                    public func combined(with other: Cardinal) -> Int {
                        other.rawValue
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`raw value access Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `self rawValue in the brand's own serializer is NOT flagged`() {
            let source = """
                extension Cardinal {
                    public var description: String {
                        String(self.rawValue)
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`raw value access Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `a borrowing Self parameter is NOT flagged`() {
            let source = """
                struct Cardinal {
                    func compare(to other: borrowing Self) -> Bool {
                        other.rawValue == 0
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`raw value access Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `a foreign brand parameter in the brand's own extension is still flagged`() {
            let source = """
                extension Cardinal {
                    public func scaled(by factor: Ordinal) -> Int {
                        factor.rawValue
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`raw value access Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `a Self parameter accessed from a nested closure is still flagged`() {
            let source = """
                extension Cardinal {
                    public func each(_ other: Self) {
                        run { other.rawValue }
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`raw value access Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `a Self-named parameter outside any type is still flagged`() {
            let source = """
                func op(tag: Cardinal) -> Int {
                    tag.rawValue
                }
                """
            let findings = `Lint.Rule Tests`.`raw value access Tests`.findings(in: source)
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`raw value access Tests`.`Edge Case` {
        @Test
        func `rawValue remains governed beside ordinary position vocabulary`() {
            let source = """
                struct Cursor {
                    var position: Int
                }
                func op(tag: MyTag) {
                    use(tag.rawValue)
                }
                """
            let findings = `Lint.Rule Tests`.`raw value access Tests`.findings(in: source)
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`raw value access Tests`.`Edge Case` {
        @Test
        func `a Glibc enum constant's raw value is NOT flagged`() {
            let source = """
                #if canImport(Glibc)
                import Glibc
                #endif
                func hints() -> Int32 {
                    Int32(SOCK_STREAM.rawValue)
                }
                """
            let findings = `Lint.Rule Tests`.`raw value access Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `an upper-case constant without a C module import is still flagged`() {
            let source = """
                func hints() -> Int32 {
                    Int32(SOCK_STREAM.rawValue)
                }
                """
            let findings = `Lint.Rule Tests`.`raw value access Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `a Swift-named value in a file importing Glibc is still flagged`() {
            let source = """
                import Glibc
                func op(tag: MyTag) -> Int32 {
                    tag.rawValue
                }
                """
            let findings = `Lint.Rule Tests`.`raw value access Tests`.findings(in: source)
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`raw value access Tests`.`Edge Case` {
        static func count(_ source: Swift::String, file: Swift::String = "Sources/X/File.swift") -> Swift::Int {
            `Lint.Rule Tests`.`raw value access Tests`.findings(in: source, file: file).count
        }

        @Test
        func `a test reads raw values freely`() {
            let source = "func f(tag: Tag) { use(tag.rawValue) }"
            #expect(Self.count(source, file: "Tests/X Tests/File.swift") == 0)
            #expect(Self.count(source, file: "/work/x/Tests/X Tests/File.swift") == 0)
            #expect(Self.count(source, file: "Sources/X/Tests") == 1)
        }

        @Test(arguments: ["Kind", "Kind?", "Kind!", "inout Kind", "Outer.Kind"])
        func `the raw value of an enum is its spelling`(type: Swift::String) {
            let kind = "enum Kind: Swift.String { case a }\n"
            #expect(Self.count(kind + "func f(kind: \(type)) { use(kind.rawValue) }") == 0, "\(type)")
            #expect(Self.count(kind + "func f(value: \(type)) { use(value?.rawValue) }") == 0, "\(type)")
            #expect(Self.count(kind + "func f(value: \(type)) { use(value!.rawValue) }") == 0, "\(type)")
        }

        @Test
        func `an enum is also known by a name that repeats its own`() {
            let kind = "enum Kind: String { case a }\n"
            #expect(Self.count(kind + "func f() { use(entry.kind.rawValue) }") == 0)
            #expect(Self.count(kind + "func f() { use(entry.Kind.rawValue) }") == 1)
            #expect(Self.count(kind + "func f(kind: [Kind]) { use(kind.rawValue) }") == 1)
            #expect(Self.count(kind + "func f() { use(kinds[0].rawValue) }") == 1)
            #expect(Self.count("enum Kind: Error { case a }\nfunc f() { use(entry.kind.rawValue) }") == 1)
        }

        @Test
        func `a C constant has underscores and capitals, and only where a C module is imported`() {
            #expect(Self.count("import Glibc\nfunc f() { use(_FOO_1.rawValue) }") == 0)
            #expect(Self.count("import Glibc\nfunc f() { use(FOO.rawValue) }") == 1)
            #expect(Self.count("import Glibc\nfunc f() { use(Foo_bar().rawValue) }") == 1)
            #expect(Self.count("func Glibc() {}\nfunc f() { use(_FOO_1.rawValue) }") == 1)
        }

        static func inside(_ body: Swift::String, parameters: Swift::String = "") -> Swift::Int {
            count("typealias Mine = Tag\ntypealias Loop = Loop\nextension Tag { static func f(\(parameters)) { \(body) } }")
        }

        @Test
        func `inside its own type a local is left alone unless it is known to be another type's`() {
            #expect(Self.inside("let a = Tag(1); use(a.rawValue)") == 0)
            #expect(Self.inside("let a: Tag = make(); use(a.rawValue)") == 0)
            #expect(Self.inside("let a: Mine = make(); use(a.rawValue)") == 0)
            #expect(Self.inside("let a: Self = make(); use(a.rawValue)") == 0)
            #expect(Self.inside("let a: Other = make(); use(a.rawValue)") == 1)
            #expect(Self.inside("let a: Loop = make(); use(a.rawValue)") == 1)
            #expect(Self.inside("var a; use(a.rawValue)") == 0)
            #expect(Self.inside("let a = self; use(a.rawValue)") == 0)
            #expect(Self.inside("let a = other; use(a.rawValue)") == 1)
            #expect(Self.inside("let a = Other; use(a.rawValue)") == 0)
            #expect(Self.inside("let a = entry.tag; use(a.rawValue)") == 1)
            #expect(Self.inside("let a = entry.tag; use(a?.rawValue)") == 1)
            #expect(Self.inside("let a = Tag.first; use(a.rawValue)") == 0)
            #expect(Self.inside("let a = Self.first; use(a.rawValue)") == 0)
            #expect(Self.inside("let a = Outer.Other.first; use(a.rawValue)") == 0)
            #expect(Self.inside("let a = Outer.other.first; use(a.rawValue)") == 1)
            #expect(Self.inside("let a = make().first; use(a.rawValue)") == 1)
            #expect(Self.inside("let a = .first; use(a.rawValue)") == 0)
            #expect(Self.inside("let a = entries[0]; use(a.rawValue)") == 1)
            #expect(Self.inside("let b = entries[0]; let a = b; use(a.rawValue)") == 1)
            #expect(Self.inside("let b = Tag(1); let a = b; use(a.rawValue)") == 0)
            #expect(Self.inside("let a = b; use(a.rawValue)", parameters: "b: Tag") == 0)
            #expect(Self.inside("let a = b; use(a.rawValue)", parameters: "b: Other") == 1)
            #expect(Self.inside("use(b.rawValue)", parameters: "a: Tag") == 1)
        }

        @Test
        func `a local is followed through seven others and no further`() {
            let chain = (1...8).map { "let a\($0) = a\($0 - 1)" }.joined(separator: "; ")
            #expect(Self.inside("let a0 = entries[0]; \(chain); use(a8.rawValue)") == 0)
            #expect(Self.inside("let a0 = entries[0]; \(chain); use(a7.rawValue)") == 1)
        }

        @Test
        func `a local is found where it is bound`() {
            #expect(Self.inside("guard let a = entries.first else { return }; use(a.rawValue)") == 1)
            #expect(Self.inside("guard let a = Tag(1) else { return }; use(a.rawValue)") == 0)
            #expect(Self.inside("if let a = entries.first { use(a.rawValue) }") == 1)
            #expect(Self.inside("if let a = Tag(1) { use(a.rawValue) }") == 0)
            #expect(Self.inside("if let a: Other = make() { use(a.rawValue) }") == 1)
            #expect(Self.inside("if ready, let b = make() { use(a.rawValue) }") == 1)
            #expect(Self.inside("while let a = Tag(1) { use(a.rawValue) }") == 0)
            #expect(Self.inside("while let a = entries.first { use(a.rawValue) }") == 1)
            #expect(Self.inside("while ready { use(a.rawValue) }") == 1)
            #expect(Self.inside("guard ready else { return }; log(); let (b, c) = pair; use(a.rawValue)") == 1)
            #expect(Self.inside("let a = Tag(1); if ready { use(a.rawValue) } else { use(a.rawValue) }") == 0)
            #expect(Self.inside("use(a.rawValue); let a = Tag(1)") == 1)
        }

        @Test
        func `a body ends the search for a local`() {
            #expect(Self.count("struct Tag { var b: Int { let a = Tag(1); return a.rawValue } }") == 0)
            #expect(Self.count("struct Tag { var b: Int { a.rawValue } }") == 1)
            #expect(Self.count("struct Tag { var b: Int { get { a.rawValue } } }") == 1)
            #expect(Self.count("func f() { let a = Tag(1); struct Tag { let c = { a.rawValue } } }") == 1)
            #expect(Self.count("let c = { a.rawValue }") == 1)
            #expect(Self.count("extension [Tag] { func f(a: [Other]) { use(a.rawValue) } }") == 1)
            #expect(Self.count("extension [Tag] { func f(a: [Tag]) { use(a.rawValue) } }") == 0)
        }

        @Test
        func `an initializer reads raw values freely, a function inside it does not`() {
            #expect(Self.count("struct S { init(tag: Tag) { use(tag.rawValue) } }") == 0)
            #expect(Self.count("struct S { init(tag: Tag) { func f() { use(tag.rawValue) } } }") == 1)
            #expect(Self.count("func f() { struct S { init(tag: Tag) { use(tag.rawValue) } } }") == 0)
        }
    }
#endif
