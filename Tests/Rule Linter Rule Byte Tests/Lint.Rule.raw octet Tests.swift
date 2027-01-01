#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Byte

    extension `Lint.Rule Tests` {
        @Suite struct `raw octet Tests` {
            static func messages(
                _ source: Swift::String,
                types: Swift::Set<Swift::String> = []
            ) -> [Swift::String] {
                Lint.Rule.`raw octet`.observe(Lint.Source.parsed(from: source, file: "Sources/Ledger/Ledger.swift", types: types), .warning).findings.map(\.message)
            }

            @Test func `the rule's controls hold`() {
                for outcome in Lint.Rule.`raw octet`.outcomes() { #expect(outcome.holds, "\(outcome)") }
            }

            @Test(arguments: [
                ("let a: [Swift.UInt8]?", 1), ("let a: [[UInt8]]", 1), ("let a: ([UInt8], Set<UInt8>)", 2), ("let a: [UInt8?]", 1), ("let a: [(UInt8)]", 1),
                ("let a: ([UInt8]) -> [UInt8]", 2), ("let a: Result<[UInt8], E>", 1), ("let a: Swift.Array<UInt8>", 1), ("let a: [Kit.UInt8]", 0),
                ("let a: [Unicode.UTF8.CodeUnit]", 1), ("let a: [UTF16.CodeUnit]", 0), ("let a: [(UInt8, Int)]", 0), ("let a: [Int: UInt8]", 0),
                ("let a: Tagged<Key, UInt8>", 0), ("let a: UnsafePointer<UInt8>", 0), ("let a = [UInt8]()", 0), ("let a: [Byte] = b as [UInt8]", 0),
                ("var a: Int { let b: [UInt8] = []; return b.count }", 0), ("var a: [UInt8] { [] }", 1), ("func a(_ b: Int = [UInt8]().count) {}", 0),
                ("subscript(a: [UInt8]) -> Int { 0 }", 1), ("init(a: [UInt8]) {}", 1), ("func a() { func b(_ c: [UInt8]) {} }", 0),
                ("func a<B: Sequence<UInt8>>(_ b: B) where B.SubSequence.Element == UInt8 {}", 2), ("func a<B>(_ b: B) where UInt8 == B.Element {}", 1),
                ("func a<B>(_ b: B) where B == UInt8 {}", 0), ("@c func a(_ b: Span<UInt8>) {}", 0), ("@inlinable func a(_ b: Span<UInt8>) {}", 1),
            ])
            func `a collection of UInt8 is found once for each place a declaration writes it`(member: Swift::String, count: Swift::Int) {
                #expect(Self.messages("struct A { \(member) }").count == count)
            }

            @Test func `a collection that the package makes itself is a collection too`() {
                let ring = "struct Ring<Element>: Collection {}\n"
                #expect(Self.messages(ring + "struct A { let ring: Ring<UInt8> }").count == 1)
                #expect(Self.messages("struct A { let ring: Ring<UInt8> }").isEmpty)
            }

            @Test func `the message writes the same type with Byte`() throws {
                let message = try #require(Self.messages("struct A { let a: Array<\n  Swift.UInt8\n> }").first)
                #expect(message.contains("`Array< Swift.UInt8 >`"))
                #expect(message.contains("write `Array< Byte >`"))
            }

            @Test func `the package that declares Byte is passed over`() {
                #expect(Self.messages("struct A { let a: [UInt8] }", types: ["Byte"]).isEmpty)
            }
        }
    }
#endif
