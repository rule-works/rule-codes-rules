#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Fleet
    import SwiftParser
    import Testing

    @testable import Rule_Linter_Rule_Allocation

    enum `Lint.Rule Tests` {}

    extension `Lint.Rule Tests` {
        @Suite
        struct `allocation Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
        }
    }

    extension `Lint.Rule Tests`.`allocation Tests` {
        static let all: [Lint.Rule] = [
            .`transform then reduce`,
            .`sort then extreme`,
            .`array of literal count`,
            .`array of utf8 view`,
            .`transform then join`,
            .`append loop without reserve`,
            .`split then pick`,
            .`actor call in loop`,
        ]

        static func rules(in repository: Lint.Place.Repository) -> [Lint.Rule] {
            all.map { $0.located(in: repository) }
        }

        static func observe(_ rule: Lint.Rule, _ source: Swift::String, path: Swift::String) -> Lint.Rule.Observation {
            rule.observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(path)), .note)
        }

        static func observe(_ rule: Lint.Rule, _ control: Lint.Rule.Control) -> Lint.Rule.Observation {
            rule.observe(
                Lint.Source.parsed(
                    from: control.source,
                    file: Lint.Source.Name(control.path.portable),
                    types: Lint.Brand.types(in: Parser.parse(source: control.source)),
                    index: control.index(tree: Parser.parse(source: control.source), parse: { Parser.parse(source: $0) })
                ),
                .note
            )
        }

        static let standard = Lint.Place.Repository("fips-180-4", kind: "standard")
    }

    extension `Lint.Rule Tests`.`allocation Tests`.Unit {
        @Test
        func `an array of text that a conversion by hand maps is left to that rule`() {
            let rule = Lint.Rule.`array of utf8 view`.located(in: `Lint.Rule Tests`.`allocation Tests`.standard)
            let path = "/workspace/fips-180-4/Sources/FIPS 180-4/Copy.swift"
            let counts = [
                "func f(_ text: String) { g(Array(text.utf8).map(Byte.init(bitPattern:))) }", "func f(_ text: String) { g(Array(text.utf8).map { $0 + 1 }) }",
            ].map { `Lint.Rule Tests`.`allocation Tests`.observe(rule, $0, path: path).findings.count }
            #expect(counts == [0, 1])
        }

        @Test
        func `every control holds`() {
            for rule in `Lint.Rule Tests`.`allocation Tests`.all {
                for control in rule.controls {
                    let observation = `Lint.Rule Tests`.`allocation Tests`.observe(rule, control)
                    #expect(observation.applicability == control.applicability, "\(control.id.underlying)")
                    #expect(observation.findings.count == control.expectation.count, "\(control.id.underlying)")
                    #expect(observation.findings.allSatisfy { $0.severity == .note }, "\(control.id.underlying)")
                }
            }
        }

        @Test(arguments: [Fleet.Kind.atom, .standard, .composition, .extensions])
        func `every library kind is judged`(kind: Fleet.Kind) {
            let repository = Lint.Place.Repository("kernel", kind: kind.name)
            for rule in `Lint.Rule Tests`.`allocation Tests`.rules(in: repository) {
                for control in rule.controls where control.expectation.count > 0 {
                    let observation = `Lint.Rule Tests`.`allocation Tests`.observe(rule, control.source, path: control.path.portable)
                    #expect(observation.findings.count == control.expectation.count, "\(control.id.underlying)")
                }
            }
        }

        @Test
        func `the reductions and the utf8 view copy are warnings and every other rule is a note`() {
            let warnings: Swift::Set<Swift::String> = ["transform then reduce", "sort then extreme", "array of utf8 view"]
            for rule in `Lint.Rule Tests`.`allocation Tests`.rules(in: `Lint.Rule Tests`.`allocation Tests`.standard) {
                let expected: Diagnostic.Severity = warnings.contains(rule.id.underlying) ? .warning : .note
                #expect(rule.severity.default == expected, "\(rule.id.underlying)")
            }
        }

        @Test
        func `the measured sites of fips-180-4 and binary are found`() {
            let schedule = "func digest() { var w = [UInt32](repeating: 0, count: 80); w[0] = 1 }"
            let decode = "func decode(_ text: String) { let bytes = Array(text.utf8); let inverse = [UInt8](repeating: 0xFF, count: 256); _ = (bytes, inverse) }"
            let repository = `Lint.Rule Tests`.`allocation Tests`.standard
            let literal = Lint.Rule.`array of literal count`.located(in: repository)
            let utf8 = Lint.Rule.`array of utf8 view`.located(in: repository)
            #expect(`Lint.Rule Tests`.`allocation Tests`.observe(literal, schedule, path: "Sources/FIPS 180-4/SHA1.swift").findings.count == 1)
            #expect(`Lint.Rule Tests`.`allocation Tests`.observe(literal, decode, path: "Sources/Binary/Base32.swift").findings.isEmpty)
            #expect(`Lint.Rule Tests`.`allocation Tests`.observe(utf8, decode, path: "Sources/Binary/Base32.swift").findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`allocation Tests`.`Edge Case` {
        @Test(arguments: [
            ("func f() -> Double { var a = [Double](repeating: 0, count: 24); let b = a; a[0] = b[1]; return a[0] }", 1),
            ("func f() { let a = [UInt32](repeating: 0, count: 8); for x in a { g(x) } }", 1),
            ("func f() { var a = [UInt8](repeating: 0, count: 8); read(into: a.mutableSpan); g(a.count) }", 1),
            ("func f() { let a = [SIMD4<Float>](repeating: .zero, count: 65); g(a[0]) }", 0),
            ("func f() { let a = [SIMD4<Float>](repeating: .zero, count: 64); g(a[0]) }", 1),
            ("func f() { let a = [Int](repeating: 0, count: 129); g(a[0]) }", 0),
            ("func f() { let a = [SIMD9000000000000000000<Double>](repeating: .zero, count: 2); g(a[0]) }", 1),
            ("func f() { let a = [SIMD3<Float>](repeating: .zero, count: 65); g(a[0]) }", 0),
            ("func f() { let a = [SIMD3<Float>](repeating: .zero, count: 64); g(a[0]) }", 1),
            ("func f() { let a = [SIMD64<Double>](repeating: .zero, count: 3); g(a[0]) }", 0),
            ("func f() { let a = [SIMD64<Double>](repeating: .zero, count: 2); g(a[0]) }", 1),
            ("func f() { let a = [Int](repeating: 0, count: 0); g(a.count) }", 0),
            ("func f() { let a = [Int](repeating: 0, count: 8); g(a[0..<4]) }", 0),
            ("func f() { var a = [Int](repeating: 0, count: 8); let b = a; a[0] = 1; g(b) }", 0),
            ("func f() { let a = [Int](repeating: 0, count: 8); if g { let a = a; h(a[0]) } }", 1),
            ("func f() { g([Int](repeating: 0, count: 8)) }", 0),
            ("func f() { let a = Array<Int>(repeating: 0, count: 128); g(a[0]) }", 1),
            ("func f() { let a = Array<UInt128>(repeating: 0, count: 65); g(a[0]) }", 0),
            ("func f() { let a = ContiguousArray(repeating: 0, count: 8); g(a[0]) }", 1),
            ("func f() { let a = Swift.Array(repeating: 0, count: 8); g(a[0]) }", 1),
            ("func f() { let a = Own.Array(repeating: 0, count: 8); g(a[0]) }", 0),
            ("func f() { let a = Swift.Set(repeating: 0, count: 8); g(a[0]) }", 0),
            ("func f() { let a = Array(repeating: UInt128(0), count: 65); g(a[0]) }", 0),
            ("func f() { let a = Array(repeating: UInt128(0), count: 64); g(a[0]) }", 1),
            ("func f() { let a = [Swift.Int128](repeating: 0, count: 65); g(a[0]) }", 0),
            ("func f() { let a = [Swift::Int128](repeating: 0, count: 65); g(a[0]) }", 0),
            ("func f() { let a = [any P](repeating: p, count: 8); g(a[0]) }", 1),
            ("func f() { let a = [Foo<Int>](repeating: p, count: 8); g(a[0]) }", 1),
            ("func f() { let a = [foo](repeating: p, count: 8); g(a[0]) }", 0),
            ("func f() { let a = [Foo.bar](repeating: p, count: 8); g(a[0]) }", 0),
            ("func f() { let a = [g()](repeating: p, count: 8); g(a[0]) }", 0),
            ("func f() { let a = [Int, Int](repeating: p, count: 8); g(a[0]) }", 0),
            ("func f() { let a = g()(repeating: p, count: 8); g(a[0]) }", 0),
            ("func f() { let a = [Int](repeating: 0, size: 8); g(a[0]) }", 0),
            ("func f() { let a = [Int](filled: 0, count: 8); g(a[0]) }", 0),
            ("func f() { let a = [Int](repeating: 0, count: 8); g(a[at: 0]) }", 0),
            ("func f() { let a = [Int](repeating: 0, count: 8); g(a[0, default: 1]) }", 0),
            ("func f() { let a = [Int](repeating: 0, count: 8); g(b[a]) }", 0),
            ("func f() { let a = [Int](repeating: 0, count: 8); g(a.first) }", 0),
            ("func f() { let a = [Int](repeating: 0, count: 8); g(a[0], b.a) }", 1),
            ("func f() { let a = [Int](repeating: 0, count: 8); while a { g() } }", 0),
            ("func f() { let (a, b) = [Int](repeating: 0, count: 8) }", 0),
            ("init() { let a = [Int](repeating: 0, count: 8); g(a[0]) }", 1),
            ("class C { deinit { let a = [Int](repeating: 0, count: 8); g(a[0]) } }", 1),
            ("struct S { var v: Int { let a = [Int](repeating: 0, count: 8); return a[0] } }", 1),
            ("struct S { subscript(i: Int) -> Int { let a = [Int](repeating: 0, count: 8); return a[0] } }", 1),
            ("func f() { struct S { let a = [Int](repeating: 0, count: 8) } }", 0),
            ("func f() { switch g { case 1: let a = [Int](repeating: 0, count: 8); h(a[0]); default: h(a) } }", 1),
            ("func f() { let g = { let a = [Int](repeating: 0, count: 8); return a[0] }; h(a) }", 1),
            ("let a = [Int](repeating: 0, count: 8)\ng(a[0])", 0),
            ("func f() { self.a = [Int](repeating: 0, count: 8) }", 0),
            ("enum E { static let t: Int = { let a = [Int](repeating: 0, count: 8); return a[0] }() }", 0),
        ])
        func `a small array of literal count is judged only where it stays in its function`(source: Swift::String, count: Swift::Int) {
            let rule = Lint.Rule.`array of literal count`.located(in: `Lint.Rule Tests`.`allocation Tests`.standard)
            #expect(`Lint.Rule Tests`.`allocation Tests`.observe(rule, source, path: "Sources/FIPS 180-4/SHA1.swift").findings.count == count)
        }

        @Test(arguments: [Fleet.Kind.control, nil])
        func `tools and repositories without a library kind are not judged`(kind: Fleet.Kind?) {
            let repository = Lint.Place.Repository("rule", kind: kind?.name ?? "")
            for rule in `Lint.Rule Tests`.`allocation Tests`.rules(in: repository) {
                let observation = `Lint.Rule Tests`.`allocation Tests`.observe(
                    rule,
                    "func f(_ s: Substring) -> Int { s.split(separator: \" \").count + [1].map { $0 }.count }",
                    path: "Sources/Fleet/Words.swift"
                )
                #expect(observation.applicability == .inapplicable, "\(rule.id.underlying)")
                #expect(observation.findings.isEmpty)
            }
        }

        @Test
        func `a macro target file without the import is not judged when a sibling has it`() {
            let rule = Lint.Rule.`transform then reduce`.located(in: `Lint.Rule Tests`.`allocation Tests`.standard)
            let control = Lint.Rule.Control(
                id: "macro sibling",
                source: "func f(_ xs: [Int]) -> Int { xs.map { $0 }.count }",
                path: "Sources/Kernel Macro/Derivation.swift",
                expectation: .clean,
                applicability: .inapplicable,
                files: ["Sources/Kernel Macro/Plugin.swift": "#if Syntax\nimport SwiftCompilerPlugin\n#endif\n"]
            )
            #expect(`Lint.Rule Tests`.`allocation Tests`.observe(rule, control).applicability == .inapplicable)
        }

        @Test
        func `an append in a loop of an array declared elsewhere is not judged`() {
            let rule = Lint.Rule.`append loop without reserve`.located(in: `Lint.Rule Tests`.`allocation Tests`.standard)
            let source = "func f(_ out: inout [Int], _ xs: [Int]) { for x in xs { out.append(x) } }"
            #expect(`Lint.Rule Tests`.`allocation Tests`.observe(rule, source, path: "Sources/Kernel/A.swift").findings.isEmpty)
        }

        @Test
        func `a plain loop that appends every element to one array is reported`() {
            let rule = Lint.Rule.`append loop without reserve`.located(in: `Lint.Rule Tests`.`allocation Tests`.standard)
            let source = "func f(_ xs: [Int]) -> [Int] { var out: [Int] = []; for x in xs { out.append(x) }; return out }"
            #expect(`Lint.Rule Tests`.`allocation Tests`.observe(rule, source, path: "Sources/Kernel/A.swift").findings.count == 1)
        }

        @Test
        func `a loop that appends to two arrays is not reported`() {
            let rule = Lint.Rule.`append loop without reserve`.located(in: `Lint.Rule Tests`.`allocation Tests`.standard)
            let source = """
                func f(_ xs: [Int]) -> ([Int], [Int]) {
                    var even: [Int] = []
                    var odd: [Int] = []
                    for x in xs { if x % 2 == 0 { even.append(x) }; odd.append(x) }
                    return (even, odd)
                }
                """
            #expect(`Lint.Rule Tests`.`allocation Tests`.observe(rule, source, path: "Sources/Kernel/A.swift").findings.isEmpty)
        }

        @Test
        func `an append under if or after guard in the loop is not reported`() {
            let rule = Lint.Rule.`append loop without reserve`.located(in: `Lint.Rule Tests`.`allocation Tests`.standard)
            let under = "func f(_ xs: [Int]) -> [Int] { var out: [Int] = []; for x in xs { if x > 0 { out.append(x) } }; return out }"
            let after = "func f(_ xs: [Int]) -> [Int] { var out: [Int] = []; for x in xs { guard x > 0 else { continue }; out.append(x) }; return out }"
            #expect(`Lint.Rule Tests`.`allocation Tests`.observe(rule, under, path: "Sources/Kernel/A.swift").findings.isEmpty)
            #expect(`Lint.Rule Tests`.`allocation Tests`.observe(rule, after, path: "Sources/Kernel/B.swift").findings.isEmpty)
        }

        @Test
        func `a pack loop is not reported`() {
            let rule = Lint.Rule.`append loop without reserve`.located(in: `Lint.Rule Tests`.`allocation Tests`.standard)
            let source = """
                func f<each T>(_ values: repeat each T) -> [Any] {
                    var out: [Any] = []
                    for value in repeat each values { out.append(value) }
                    return out
                }
                """
            #expect(`Lint.Rule Tests`.`allocation Tests`.observe(rule, source, path: "Sources/Kernel/A.swift").findings.isEmpty)
        }

        @Test(arguments: [
            ("func f(_ xs: [Int]) { var out = [Int](); for x in xs { out.append(x) } }", 1),
            ("func f(_ xs: [Int]) { var out = Array<Int>(); for x in xs { out.append(x) } }", 1),
            ("func f(_ xs: [Int]) { var out: [Int] = []; for x in xs { out.append(x) }; out.sort() }", 1),
            ("func f(_ xs: [Int]) { var out: [Int] = []; repeat { out.append(1) } while g() }", 1),
            ("func f(_ xs: [Int]) { var out: [Int] = []; while g() { out.append(1) } }", 1),
            ("func f(_ xs: [Int]) { var out: [Int] = []; for x in xs { do { out.append(x) }; guard g() else { break } } }", 1),
            ("func f(_ xs: [Int]) { var out: [Int] = []; for x in xs { out.append(x); out.sort() } }", 1),
            ("func f(_ xs: [Int]) { var out: [Int] = []; for x in xs { out.append(x); xs.g(); g(x) } }", 1),
            ("func f(_ xs: [Int]) { var out: [Int] = []; g(); var own: [Int] = []; for x in xs { own.append(x) }; out.append(1) }", 1),
            ("func f(_ xs: [Int]) { var out: [Int] = []; for x in xs { out.append(x); all.append(x) } }", 1),
            ("func f(_ xs: [Int]) { for x in xs { out.append(x) }; var out: [Int] = [] }", 0),
            ("func f(_ xs: [Int]) { var out: [Int] = []; out.reserveCapacity(1); for x in xs { out.append(x) } }", 0),
            ("func f(_ xs: [Int]) { var out: [Int] = []; for x in xs { guard g() else { h(); break }; k(); out.append(x) } }", 0),
            ("func f(_ xs: [Int]) { var out: [Int] = []; for x in xs { guard g(out.append(x)) else { break } } }", 0),
            ("func f(_ xs: [Int]) { var out: [Int] = [1]; for x in xs { out.append(x) } }", 0),
            ("func f(_ xs: [Int]) { var out = []; for x in xs { out.append(x) } }", 0),
            ("func f(_ xs: [Int]) { var out: Own = []; for x in xs { out.append(x) } }", 0),
            ("func f(_ xs: [Int]) { let out: [Int] = []; for x in xs { out.append(x) } }", 0),
            ("func f(_ xs: [Int]) { var out: [Int]; for x in xs { out.append(x) } }", 0),
            ("func f(_ xs: [Int]) { var out = [Int](xs); for x in xs { out.append(x) } }", 0),
            ("func f(_ xs: [Int]) { var out = [Int]() { 1 }; for x in xs { out.append(x) } }", 0),
            ("func f(_ xs: [Int]) { var out = other; for x in xs { out.append(x) } }", 0),
            ("func f(_ xs: [Int]) { var out = Own(); for x in xs { out.append(x) } }", 0),
            ("func f(_ xs: [Int]) { var out: [Int] = [], own: [Int] = []; for x in xs { out.append(x) } }", 0),
            ("func f(_ xs: [Int]) { var out: [Int] = []; for x in xs { g().append(x); self.out.append(x) } }", 0),
            ("func f(_ xs: [Int]) { var out: [Int] = []; for x in xs { g { out.append(x) } } }", 0),
            ("func f(_ xs: [Int]) { var out: [Int] = []; for x in xs { func g() { out.append(x) } } }", 0),
            ("var out: [Int] = []\nout.append(1)", 0),
        ])
        func `an array that grows in a loop is found where its size is known before`(source: Swift::String, count: Swift::Int) {
            let rule = Lint.Rule.`append loop without reserve`.located(in: `Lint.Rule Tests`.`allocation Tests`.standard)
            #expect(`Lint.Rule Tests`.`allocation Tests`.observe(rule, source, path: "Sources/Kernel/A.swift").findings.count == count)
        }

        @Test(arguments: [
            ("for x in xs { await a.g(x) }", 1),
            ("for x in xs { await self.a.g(x) }", 1),
            ("for x in xs { await a.value }", 1),
            ("for x in xs { await try a.g(x) }", 1),
            ("while g { await a.g(1) }", 1),
            ("repeat { await a.g(1) } while g", 1),
            ("for x in xs { for y in xs { await a.g(x) } }", 1),
            ("for x in xs { await a.free(x) }", 0),
            ("for x in xs { await a.calm }", 0),
            ("for x in xs { await a.held(x) }", 1),
            ("for x in xs { await a.kept }", 1),
            ("for x in xs { await g(x) }", 0),
            ("for x in xs { await .g(x) }", 0),
            ("for x in xs { await g().g(x) }", 0),
            ("for x in xs { await other.a.g(x) }", 0),
            ("for x in xs { await self.other.g(x) }", 0),
            ("for x in xs { await other.g(x) }", 0),
            ("for x in xs { a.g(x) }", 0),
            ("for a in xs { await a.g(1) }", 0),
            ("for x in xs { let a = x; await a.g(1) }", 0),
            ("for x in xs { g { let a = x }; await a.g(1) }", 1),
            ("for x in xs { g { await a.g(1) } }", 0),
            ("await a.g(1)", 0),
        ])
        func `an actor is named in a loop that waits for it each time`(body: Swift::String, count: Swift::Int) {
            let actors = """
                actor A {
                    nonisolated func free(_ x: Int) {}
                    nonisolated var calm: Int { 1 }, other: Int { 1 }
                    nonisolated init() {}
                    func held(_ x: Int) {}
                    var kept = 1
                    #if X
                    #endif
                }

                """
            let rule = Lint.Rule.`actor call in loop`.located(in: `Lint.Rule Tests`.`allocation Tests`.standard)
            for head in [
                "func f(a: A) async {", "func f(_ a: A) async {", "func f(b: B) async { let a: A = b;", "func f() async { let a = A();",
                "func f() async throws { let a = try await A();",
            ] {
                let observed = `Lint.Rule Tests`.`allocation Tests`.observe(rule, "\(actors)\(head) \(body) }", path: "Sources/Kernel/A.swift")
                #expect(observed.findings.count == count, "\(head)")
            }
            for head in ["func f(a: B) async {", "func f(a: [A]) async {", "func f() async { let a = B();", "func f() async { let a = A.g();", "func f() async { let a = b;"] {
                let observed = `Lint.Rule Tests`.`allocation Tests`.observe(rule, "\(actors)\(head) \(body) }", path: "Sources/Kernel/A.swift")
                #expect(observed.findings.isEmpty, "\(head)")
            }
        }

        @Test(arguments: [
            ("x == Array(s.utf8)", 1),
            ("Array(s.utf8) == x", 1),
            ("g && Array(s.utf8) == x", 1),
            ("g || Array(s.utf8) == x || g", 1),
            ("x == Array(s.utf8) && g", 1),
            ("y = x == Array(s.utf8) ? 1 : 2", 1),
            ("y = Array(s.utf8) == x", 1),
            ("x += Array(s.utf8)", 1),
            ("x.append(contentsOf: Array(s.utf8))", 1),
            ("Array(s.utf8).count", 1),
            ("[UInt8](s.utf8).count", 1),
            ("x += Array(s.utf8) + y", 0),
            ("y + Array(s.utf8) == x", 0),
            ("x == Array(s.utf8) + y", 0),
            ("Array(s.utf8) + y", 0),
            ("y + Array(s.utf8)", 0),
            ("x != Array(s.utf8)", 0),
            ("x.insert(contentsOf: Array(s.utf8), at: 0)", 0),
            ("x.append(Array(s.utf8))", 0),
            ("append(contentsOf: Array(s.utf8))", 0),
            ("g.Array(s.utf8).count", 0),
            ("Array(s.utf16).count", 0),
            ("Array(utf8: s.utf8).count", 0),
            ("Array(s.utf8, 1).count", 0),
            ("Set(s.utf8).count", 0),
        ])
        func `a copy of the bytes of a text is found where the text itself would do`(body: Swift::String, count: Swift::Int) {
            let rule = Lint.Rule.`array of utf8 view`.located(in: `Lint.Rule Tests`.`allocation Tests`.standard)
            let source = "func f() { \(body) }"
            #expect(`Lint.Rule Tests`.`allocation Tests`.observe(rule, source, path: "Sources/Kernel/A.swift").findings.count == count)
        }

        @Test(arguments: [
            (Lint.Rule.`transform then reduce`, "xs.map { $0 }.count", 1),
            (.`transform then reduce`, "xs.map(g).count", 1),
            (.`transform then reduce`, ".map { $0 }.count", 1),
            (.`transform then reduce`, "xs.g().map { $0 }.count", 1),
            (.`transform then reduce`, "xs.lazy.map { $0 }.count", 0),
            (.`transform then reduce`, "xs.lazy.g().map { $0 }.count", 0),
            (.`transform then reduce`, "xs.map { $0 }.g", 0),
            (.`transform then reduce`, "xs.g { $0 }.count", 0),
            (.`transform then reduce`, "xs.map(by: g).count", 0),
            (.`transform then reduce`, "xs.map(g) { $0 }.count", 0),
            (.`transform then reduce`, "xs.map(g, h).count", 0),
            (.`transform then reduce`, "xs.map().count", 0),
            (.`transform then reduce`, "xs.map.count", 0),
            (.`transform then reduce`, "map { $0 }.count", 0),
            (.`transform then reduce`, "xs.compactMap { $0 }.first", 0),
            (.`transform then reduce`, "xs.compactMap { $0 }.first { g }", 1),
            (.`transform then reduce`, "xs.compactMap { $0 }.last", 1),
            (.`transform then reduce`, "xs.map { $0 }.first", 1),
            (.`transform then join`, "xs.map { $0 }.joined()", 1),
            (.`transform then join`, "xs.map { $0 }.joined", 0),
            (.`transform then join`, "xs.map(by: g).joined()", 0),
            (.`transform then join`, "xs.filter { $0 }.joined()", 0),
            (.`sort then extreme`, "xs.sorted().first", 1),
            (.`sort then extreme`, "xs.sorted(by: >).last", 1),
            (.`sort then extreme`, "xs.sorted(using: g).last", 0),
            (.`sort then extreme`, "xs.sorted().count", 0),
            (.`sort then extreme`, "xs.shuffled().first", 0),
            (.`split then pick`, "s.split(g)[0]", 1),
            (.`split then pick`, "s.components(g).last", 1),
            (.`split then pick`, "s.split(g)[at: 0]", 0),
            (.`split then pick`, "s.split(g)[0, 1]", 0),
            (.`split then pick`, "s.split(g).isEmpty", 0),
            (.`split then pick`, "s.lines()[0]", 0),
            (.`split then pick`, "s.lines().first", 0),
        ])
        func `a step that makes an array only to read it once is found`(rule: Lint.Rule, body: Swift::String, count: Swift::Int) {
            let source = "func f() { \(body) }"
            let judged = rule.located(in: `Lint.Rule Tests`.`allocation Tests`.standard)
            #expect(`Lint.Rule Tests`.`allocation Tests`.observe(judged, source, path: "Sources/Kernel/A.swift").findings.count == count)
        }

        @Test func `a file outside a source target is not judged`() {
            let rule = Lint.Rule.`transform then reduce`.located(in: `Lint.Rule Tests`.`allocation Tests`.standard)
            let source = "func f() { xs.map { $0 }.count }"
            #expect(`Lint.Rule Tests`.`allocation Tests`.observe(rule, source, path: "Tests/Kernel Tests/A.swift").applicability == .inapplicable)
            for module in ["SwiftSyntaxMacros", "SwiftCompilerPlugin", "SwiftSyntaxMacroExpansion"] {
                let macro = `Lint.Rule Tests`.`allocation Tests`.observe(rule, "import \(module)\n\(source)", path: "Sources/Kernel/A.swift")
                #expect(macro.applicability == .inapplicable)
            }
            #expect(`Lint.Rule Tests`.`allocation Tests`.observe(rule, "import SwiftSyntax\n\(source)", path: "Sources/Kernel/A.swift").findings.count == 1)
        }
    }
#endif
