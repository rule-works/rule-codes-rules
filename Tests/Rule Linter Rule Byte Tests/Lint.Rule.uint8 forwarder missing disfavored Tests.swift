#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Byte

    extension `Lint.Rule Tests` {
        @Suite
        struct `uint8 forwarder missing disfavored Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`uint8 forwarder missing disfavored Tests` {
        static func findings(
            in source: Swift::String,
            file: Swift::String = "test.swift"
        ) -> [Diagnostic
            .Record]
        {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`uint8 forwarder missing disfavored`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`uint8 forwarder missing disfavored Tests`.Unit {
        @Test
        func `function in extension on Byte array taking UInt8 is flagged`() {
            let source = """
                extension Array where Element == Byte {
                    public func append(_ value: UInt8) {}
                }
                """
            let result = `Lint.Rule Tests`.`uint8 forwarder missing disfavored Tests`.findings(in: source)
            #expect(result.count == 1)
        }

        @Test
        func `function on bracket-Byte returning UInt8 array is flagged`() {
            let source = """
                extension [Byte] {
                    public func raw() -> [UInt8] { [] }
                }
                """
            let result = `Lint.Rule Tests`.`uint8 forwarder missing disfavored Tests`.findings(in: source)
            #expect(result.count == 1)
        }

        @Test
        func `initializer in byte-domain extension taking UInt8 is flagged`() {
            let source = """
                extension Array where Element == Byte {
                    public init(byte: UInt8) { self = [] }
                }
                """
            let result = `Lint.Rule Tests`.`uint8 forwarder missing disfavored Tests`.findings(in: source)
            #expect(result.count == 1)
        }

        @Test
        func `protocol extension using Self dot Element equals Byte is flagged`() {
            let source = """
                extension Sequence where Self.Element == Byte {
                    public func append(_ value: UInt8) {}
                }
                """
            let result = `Lint.Rule Tests`.`uint8 forwarder missing disfavored Tests`.findings(in: source)
            #expect(result.count == 1)
        }

        @Test
        func `reversed Byte equals Element gate is flagged`() {
            let source = """
                extension Array where Byte == Element {
                    public func append(_ value: UInt8) {}
                }
                """
            let result = `Lint.Rule Tests`.`uint8 forwarder missing disfavored Tests`.findings(in: source)
            #expect(result.count == 1)
        }

        @Test
        func `function returning a some Collection of UInt8 is flagged`() {
            let source = """
                extension Array where Element == Byte {
                    public func raw() -> some Collection<UInt8> { [] }
                }
                """
            let result = `Lint.Rule Tests`.`uint8 forwarder missing disfavored Tests`.findings(in: source)
            #expect(result.count == 1)
        }

        @Test
        func `function taking a UInt8 tuple parameter is flagged`() {
            let source = """
                extension Array where Element == Byte {
                    public func pair(_ value: (UInt8, UInt8)) {}
                }
                """
            let result = `Lint.Rule Tests`.`uint8 forwarder missing disfavored Tests`.findings(in: source)
            #expect(result.count == 1)
        }

        @Test
        func `function taking a UInt8 callback parameter is flagged`() {
            let source = """
                extension Array where Element == Byte {
                    public func onByte(_ handler: (UInt8) -> Void) {}
                }
                """
            let result = `Lint.Rule Tests`.`uint8 forwarder missing disfavored Tests`.findings(in: source)
            #expect(result.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`uint8 forwarder missing disfavored Tests`.`Edge Case` {
        @Test
        func `function with disfavored overload is NOT flagged`() {
            let source = """
                extension Array where Element == Byte {
                    @_disfavoredOverload
                    public func append(_ value: UInt8) {}
                }
                """
            let result = `Lint.Rule Tests`.`uint8 forwarder missing disfavored Tests`.findings(in: source)
            #expect(result.isEmpty)
        }

        @Test
        func `Byte-typed function in byte-domain extension is NOT flagged`() {
            let source = """
                extension Array where Element == Byte {
                    public func append(_ value: Byte) {}
                }
                """
            let result = `Lint.Rule Tests`.`uint8 forwarder missing disfavored Tests`.findings(in: source)
            #expect(result.isEmpty)
        }

        @Test
        func `function in non-byte-domain extension taking UInt8 is NOT flagged`() {
            let source = """
                extension Array where Element == Int {
                    public func append(_ value: UInt8) {}
                }
                """
            let result = `Lint.Rule Tests`.`uint8 forwarder missing disfavored Tests`.findings(in: source)
            #expect(result.isEmpty)
        }

        @Test
        func `function in extension on UInt8 array is NOT flagged`() {
            let source = """
                extension Array where Element == UInt8 {
                    public func append(_ value: UInt8) {}
                }
                """
            let result = `Lint.Rule Tests`.`uint8 forwarder missing disfavored Tests`.findings(in: source)
            #expect(result.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`uint8 forwarder missing disfavored Tests`.Integration {
        @Test
        func `multiple UInt8 forwarders are all flagged independently`() {
            let source = """
                extension [Byte] {
                    public func one(_ value: UInt8) {}
                    public func two(_ value: UInt8) {}
                    @_disfavoredOverload
                    public func three(_ value: UInt8) {}
                }
                """
            let result = `Lint.Rule Tests`.`uint8 forwarder missing disfavored Tests`.findings(in: source)
            #expect(result.count == 2)
        }

        @Test
        func `large file with no byte-domain extensions yields no findings`() {
            let source = String(repeating: "extension Foo { func bar() {} }\n", count: 200)
            let result = `Lint.Rule Tests`.`uint8 forwarder missing disfavored Tests`.findings(in: source)
            #expect(result.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`uint8 forwarder missing disfavored Tests` {
        @Test
        func `a forwarder is found behind each type that can hold the octet`() {
            let source = """
                extension [Byte] {
                    func a(_ x: Swift.UInt8) {}
                    func b(_ x: Kit.Box<UInt8>) {}
                    func c(_ x: Kit.Box<Int>) {}
                    func d(_ x: [Int: UInt8]) {}
                    func e(_ x: [UInt8: Int]) {}
                    func f(_ x: UInt8!) {}
                    func g(_ x: inout UInt8) {}
                    func h(_ x: UInt8?) {}
                    func i(_ x: some Sequence<UInt8>) {}
                    func j(_ x: (Int, UInt8)) {}
                    func k(_ x: (Int, Int)) {}
                    func l(_ x: (UInt8) -> Int) {}
                    func m(_ x: (Int) -> UInt8) {}
                    func n(_ x: Int.Type) {}
                    func o() -> UInt8 { 0 }
                    func p() -> Int { 0 }
                    func q() {}
                    func r(_ x: Box<Int>) {}
                    init(_ x: UInt8) {}
                    init(_ x: Int) {}
                    init() {}
                    @_disfavoredOverload func s(_ x: UInt8) {}
                    @_disfavoredOverload init(s: UInt8) {}
                }
                """
            let observation = Lint.Rule.`uint8 forwarder missing disfavored`.observe(Lint.Source.parsed(from: source, file: "test.swift"), .warning)
            #expect(observation.findings.map(\.location.line) == [2, 3, 5, 6, 7, 8, 9, 10, 11, 13, 14, 16, 20])
        }

        @Test
        func `only a collection of bytes is the domain of the byte`() {
            let source = """
                extension Array<Byte> { func a(_ x: UInt8) {} }
                extension Array<Int> { func a(_ x: UInt8) {} }
                extension [Kit.Byte] { func a(_ x: UInt8) {} }
                extension [Int] { func a(_ x: UInt8) {} }
                extension [[Byte]] { func a(_ x: UInt8) {} }
                extension Kite<Byte> { func a(_ x: UInt8) {} }
                extension Swift.Array { func a(_ x: UInt8) {} }
                extension Array { func a(_ x: UInt8) {} }
                extension Array where Element == Byte { func a(_ x: UInt8) {} }
                extension Array where Byte == Element { func a(_ x: UInt8) {} }
                extension Array where Self.Element == Kit.Byte { init(_ x: UInt8) {} }
                extension Array where Element == Int { func a(_ x: UInt8) {} }
                extension Array where Index == Byte { func a(_ x: UInt8) {} }
                extension Array where Element: C { func a(_ x: UInt8) {} }
                extension Kite where Element == Byte { func a(_ x: UInt8) {} }
                struct Kite { func a(_ x: UInt8) {}; init(_ x: UInt8) {} }
                """
            let observation = Lint.Rule.`uint8 forwarder missing disfavored`.observe(Lint.Source.parsed(from: source, file: "test.swift"), .warning)
            #expect(observation.findings.map(\.location.line) == [1, 3, 9, 10, 11])
        }
    }
#endif
