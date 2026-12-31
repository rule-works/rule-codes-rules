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
        struct `uint8 ascii extension Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`uint8 ascii extension Tests` {
        static func findings(
            in source: Swift::String,
            file: Swift::String = "test.swift"
        ) -> [Diagnostic
            .Record]
        {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`uint8 ascii extension`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`uint8 ascii extension Tests`.Unit {
        @Test
        func `extension UInt8 dot ASCII is flagged`() {
            let source = """
                extension UInt8.ASCII {
                    public static let lf: UInt8 = 0x0A
                }
                """
            let result = `Lint.Rule Tests`.`uint8 ascii extension Tests`.findings(in: source)
            #expect(result.count == 1)
        }

        @Test
        func `extension UInt8 with static var ascii is flagged`() {
            let source = """
                extension UInt8 {
                    public static var ascii: Self { 0 }
                }
                """
            let result = `Lint.Rule Tests`.`uint8 ascii extension Tests`.findings(in: source)
            #expect(result.count == 1)
        }

        @Test
        func `extension UInt8 with nested ASCII enum is flagged`() {
            let source = """
                extension UInt8 {
                    public enum ASCII {
                        public static let lf: UInt8 = 0x0A
                    }
                }
                """
            let result = `Lint.Rule Tests`.`uint8 ascii extension Tests`.findings(in: source)
            #expect(result.count == 1)
        }

        @Test
        func `extension UInt8 with nested ASCII class is flagged`() {
            let source = """
                extension UInt8 {
                    public class ASCII {}
                }
                """
            let result = `Lint.Rule Tests`.`uint8 ascii extension Tests`.findings(in: source)
            #expect(result.count == 1)
        }

        @Test
        func `extension UInt8 with nested ASCII actor is flagged`() {
            let source = """
                extension UInt8 {
                    actor ASCII {}
                }
                """
            let result = `Lint.Rule Tests`.`uint8 ascii extension Tests`.findings(in: source)
            #expect(result.count == 1)
        }

        @Test
        func `extension UInt8 with ASCII typealias is flagged`() {
            let source = """
                extension UInt8 {
                    typealias ASCII = ASCIINamespace
                }
                """
            let result = `Lint.Rule Tests`.`uint8 ascii extension Tests`.findings(in: source)
            #expect(result.count == 1)
        }

        @Test
        func `non-public static var ascii is still flagged`() {
            let source = """
                extension UInt8 {
                    static var ascii: Int { 0 }
                }
                """
            let result = `Lint.Rule Tests`.`uint8 ascii extension Tests`.findings(in: source)
            #expect(result.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`uint8 ascii extension Tests`.`Edge Case` {
        @Test
        func `extension ASCII Code is NOT flagged`() {
            let source = """
                extension ASCII.Code {
                    public static let lf: ASCII.Code = 0x0A
                }
                """
            let result = `Lint.Rule Tests`.`uint8 ascii extension Tests`.findings(in: source)
            #expect(result.isEmpty)
        }

        @Test
        func `extension UInt8 with non-ascii members is NOT flagged`() {
            let source = """
                extension UInt8 {
                    public static var max: UInt8 { 0xFF }
                }
                """
            let result = `Lint.Rule Tests`.`uint8 ascii extension Tests`.findings(in: source)
            #expect(result.isEmpty)
        }

        @Test
        func `extension Byte dot ASCII is NOT flagged`() {
            let source = """
                extension Byte.ASCII {}
                """
            let result = `Lint.Rule Tests`.`uint8 ascii extension Tests`.findings(in: source)
            #expect(result.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`uint8 ascii extension Tests`.Integration {
        @Test
        func `module-qualified Swift dot UInt8 dot ASCII is flagged`() {
            let source = """
                extension Swift.UInt8.ASCII {}
                """
            let result = `Lint.Rule Tests`.`uint8 ascii extension Tests`.findings(in: source)
            #expect(result.count == 1)
        }

        @Test
        func `large file without UInt8 ascii extensions yields no findings`() {
            let source = String(repeating: "extension Foo: Sendable {}\n", count: 200)
            let result = `Lint.Rule Tests`.`uint8 ascii extension Tests`.findings(in: source)
            #expect(result.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`uint8 ascii extension Tests` {
        @Test
        func `a namespace of ASCII on the octet is flagged in each form it can have`() {
            let source = """
                extension UInt8.ASCII {}
                extension Swift.UInt8.ASCII {}
                extension Kit.UInt8.ASCII {}
                extension Kit.Swift.UInt8.ASCII {}
                extension Swift.Int.ASCII {}
                extension Int.ASCII {}
                extension [Int].ASCII {}
                extension UInt8.Other {}
                extension UInt8 { func ascii() {} }
                extension UInt8 { typealias ASCII = Int }
                extension UInt8 { enum ASCII {} }
                extension UInt8 { typealias Other = Int; func other() {}; enum Else {}; static var (ascii, b) = (1, 2); init(a: Int) {} }
                extension Swift.UInt8 { static var ascii: Int { 1 } }
                extension Kit.UInt8 { static var ascii: Int { 1 } }
                extension Kit.Swift.UInt8 { static var ascii: Int { 1 } }
                extension Swift.Int { static var ascii: Int { 1 } }
                extension [UInt8] { static var ascii: Int { 1 } }
                """
            let observation = Lint.Rule.`uint8 ascii extension`.observe(Lint.Source.parsed(from: source, file: "test.swift"), .warning)
            #expect(observation.findings.map(\.location.line) == [1, 2, 9, 10, 11, 13])
        }
    }
#endif
