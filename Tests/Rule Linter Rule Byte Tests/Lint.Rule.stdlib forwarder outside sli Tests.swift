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
        struct `stdlib forwarder outside sli Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`stdlib forwarder outside sli Tests` {
        static func findings(
            in source: Swift::String,
            file: Swift::String = "test.swift"
        ) -> [Diagnostic
            .Record]
        {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`stdlib forwarder outside sli`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`stdlib forwarder outside sli Tests`.Unit {
        @Test
        func `disfavored init taking a qualified Swift Array of UInt8 in primary module is flagged`() {
            let source = """
                extension Array where Element == UInt8 {
                    @_disfavoredOverload
                    public init(bytes: Swift.Array<UInt8>) {
                        self = []
                    }
                }
                """
            let result = `Lint.Rule Tests`.`stdlib forwarder outside sli Tests`.findings(
                in: source,
                file: "/pkg/Sources/Foo/Bar.swift"
            )
            #expect(result.count == 1)
        }

        @Test
        func `disfavored Array UInt8 init in primary module is flagged`() {
            let source = """
                extension Array where Element == UInt8 {
                    @_disfavoredOverload
                    public init<S: Binary.Serializable>(_ s: S) {
                        self = []
                    }
                }
                """
            let result = `Lint.Rule Tests`.`stdlib forwarder outside sli Tests`.findings(
                in: source,
                file: "/pkg/Sources/Foo/Bar.swift"
            )
            #expect(result.count == 1)
            if result.count == 1 {
                #expect(result[0].identifier == "stdlib forwarder outside sli")
            }
        }

        @Test
        func `disfavored ContiguousArray UInt8 init in primary module is flagged`() {
            let source = """
                extension ContiguousArray where Element == UInt8 {
                    @_disfavoredOverload
                    public init<S: Binary.Serializable>(_ s: S) {
                        self = []
                    }
                }
                """
            let result = `Lint.Rule Tests`.`stdlib forwarder outside sli Tests`.findings(
                in: source,
                file: "/pkg/Sources/Foo/Bar.swift"
            )
            #expect(result.count == 1)
        }

        @Test
        func `disfavored Swift Array explicit qualifier UInt8 init in primary module is flagged`() {
            let source = """
                extension Swift.Array where Element == UInt8 {
                    @_disfavoredOverload
                    public init<S: Binary.Serializable>(_ s: S) {
                        self = []
                    }
                }
                """
            let result = `Lint.Rule Tests`.`stdlib forwarder outside sli Tests`.findings(
                in: source,
                file: "/pkg/Sources/Foo/Bar.swift"
            )
            #expect(result.count == 1)
        }

        @Test
        func `disfavored RangeReplaceableCollection UInt8 append in primary module is flagged`() {
            let source = """
                extension RangeReplaceableCollection where Element == UInt8 {
                    @_disfavoredOverload
                    public mutating func append<S: Binary.Serializable>(_ s: S) {}
                }
                """
            let result = `Lint.Rule Tests`.`stdlib forwarder outside sli Tests`.findings(
                in: source,
                file: "/pkg/Sources/Foo/Bar.swift"
            )
            #expect(result.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`stdlib forwarder outside sli Tests`.`Edge Case` {
        @Test
        func `an init of a type without a constraint is flagged where it takes a UInt8 itself, and not for another type`() {
            let source = """
                extension Array { @_disfavoredOverload init(_ a: UInt8) {} }
                extension Array { @_disfavoredOverload init(_ a: Byte) {} }
                """
            let result = `Lint.Rule Tests`.`stdlib forwarder outside sli Tests`.findings(in: source, file: "/pkg/Sources/Foo/Bar.swift")
            #expect(result.map(\.location.line) == [1])
        }

        @Test
        func `disfavored Array UInt8 in Standard Library Integration module is NOT flagged`() {
            let source = """
                extension Array where Element == UInt8 {
                    @_disfavoredOverload
                    public init<S: Binary.Serializable>(_ s: S) {
                        self = []
                    }
                }
                """
            let result = `Lint.Rule Tests`.`stdlib forwarder outside sli Tests`.findings(
                in: source,
                file: "/pkg/Sources/Foo Standard Library Integration/Bar.swift"
            )
            #expect(result.isEmpty)
        }

        @Test
        func
            `disfavored Array UInt8 in SLI module is NOT flagged with an earlier Sources path segment`()
        {
            let source = """
                extension Array where Element == UInt8 {
                    @_disfavoredOverload
                    public init<S: Binary.Serializable>(_ s: S) {
                        self = []
                    }
                }
                """
            let result = `Lint.Rule Tests`.`stdlib forwarder outside sli Tests`.findings(
                in: source,
                file: "/Users/dev/Sources/checkout/Sources/Foo Standard Library Integration/Bar.swift"
            )
            #expect(result.isEmpty)
        }

        @Test
        func `Array UInt8 init without disfavoredOverload is NOT flagged`() {
            let source = """
                extension Array where Element == UInt8 {
                    public init<S: Binary.Serializable>(_ s: S) {
                        self = []
                    }
                }
                """
            let result = `Lint.Rule Tests`.`stdlib forwarder outside sli Tests`.findings(
                in: source,
                file: "/pkg/Sources/Foo/Bar.swift"
            )
            #expect(result.isEmpty)
        }

        @Test
        func `disfavored Array Byte function without UInt8 surface is NOT flagged`() {
            let source = """
                extension Array where Element == Byte {
                    @_disfavoredOverload
                    public func bar(_ value: Byte) {}
                }
                """
            let result = `Lint.Rule Tests`.`stdlib forwarder outside sli Tests`.findings(
                in: source,
                file: "/pkg/Sources/Foo/Bar.swift"
            )
            #expect(result.isEmpty)
        }

        @Test
        func `extension on rule type Byte Input with disfavored UInt8 init is NOT flagged`() {
            let source = """
                extension ArraySlice<Byte> {
                    @_disfavoredOverload
                    public init<Bytes: Swift.Collection>(_ bytes: Bytes) where Bytes.Element == UInt8 {
                        self.init(Swift.Array(bytes))
                    }
                }
                """
            let result = `Lint.Rule Tests`.`stdlib forwarder outside sli Tests`.findings(
                in: source,
                file: "/pkg/Sources/Foo/Bar.swift"
            )
            #expect(result.isEmpty)
        }

        @Test
        func `extension on rule type Foo with disfavored UInt8 ArraySlice init is NOT flagged`() {
            let source = """
                extension Foo {
                    @_disfavoredOverload
                    public init(_ bytes: ArraySlice<UInt8>) {}
                }
                """
            let result = `Lint.Rule Tests`.`stdlib forwarder outside sli Tests`.findings(
                in: source,
                file: "/pkg/Sources/Foo/Bar.swift"
            )
            #expect(result.isEmpty)
        }

        @Test
        func `extension on RFC namespaced type with disfavored UInt8 init is NOT flagged`() {
            let source = """
                extension RFC_4122.UUID {
                    @_disfavoredOverload
                    public init(_ data: [UInt8]) {}
                }
                """
            let result = `Lint.Rule Tests`.`stdlib forwarder outside sli Tests`.findings(
                in: source,
                file: "/pkg/Sources/Foo/Bar.swift"
            )
            #expect(result.isEmpty)
        }

        @Test
        func `disfavored Array UInt8 init with Optional in primary module is flagged`() {
            let source = """
                extension Array where Element == UInt8? {
                    @_disfavoredOverload
                    public init<S: Binary.Serializable>(_ s: S) {
                        self = []
                    }
                }
                """
            let result = `Lint.Rule Tests`.`stdlib forwarder outside sli Tests`.findings(
                in: source,
                file: "/pkg/Sources/Foo/Bar.swift"
            )
            #expect(result.count == 1)
        }

        @Test
        func `top-level disfavored UInt8 function is NOT flagged`() {
            let source = """
                @_disfavoredOverload
                public func bar(_ value: UInt8) {}
                """
            let result = `Lint.Rule Tests`.`stdlib forwarder outside sli Tests`.findings(
                in: source,
                file: "/pkg/Sources/Foo/Bar.swift"
            )
            #expect(result.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`stdlib forwarder outside sli Tests`.Integration {
        @Test
        func `multiple disfavored UInt8 forwarders in stdlib type extension are all flagged`() {
            let source = """
                extension Array where Element == UInt8 {
                    @_disfavoredOverload
                    public init<S: Binary.Serializable>(_ s: S) { self = [] }
                    @_disfavoredOverload
                    public func bytes() -> [UInt8] { [] }
                    public func unrelated() {}
                }
                """
            let result = `Lint.Rule Tests`.`stdlib forwarder outside sli Tests`.findings(
                in: source,
                file: "/pkg/Sources/Foo/Bar.swift"
            )
            #expect(result.count == 2)
        }

        @Test
        func `mixed primary and SLI fixtures separate independently`() {
            let primarySource = """
                extension Array where Element == UInt8 {
                    @_disfavoredOverload
                    public init<S: Binary.Serializable>(_ s: S) { self = [] }
                }
                """
            let primary = `Lint.Rule Tests`.`stdlib forwarder outside sli Tests`.findings(
                in: primarySource,
                file: "/pkg/Sources/Foo/Bar.swift"
            )
            let sli = `Lint.Rule Tests`.`stdlib forwarder outside sli Tests`.findings(
                in: primarySource,
                file: "/pkg/Sources/Foo Standard Library Integration/Bar.swift"
            )
            #expect(primary.count == 1)
            #expect(sli.isEmpty)
        }

        @Test
        func `mixed rule and stdlib extensions in same file fire selectively`() {
            let source = """
                extension ArraySlice<Byte> {
                    @_disfavoredOverload
                    public init(_ bytes: ArraySlice<UInt8>) {}
                }
                extension Array where Element == UInt8 {
                    @_disfavoredOverload
                    public init<S: Binary.Serializable>(_ s: S) { self = [] }
                }
                """
            let result = `Lint.Rule Tests`.`stdlib forwarder outside sli Tests`.findings(
                in: source,
                file: "/pkg/Sources/Foo/Bar.swift"
            )
            #expect(result.count == 1)
        }

        @Test
        func `large file with no disfavored UInt8 surfaces yields no findings`() {
            let source = String(repeating: "extension Foo { func bar() {} }\n", count: 200)
            let result = `Lint.Rule Tests`.`stdlib forwarder outside sli Tests`.findings(
                in: source,
                file: "/pkg/Sources/Foo/Bar.swift"
            )
            #expect(result.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`stdlib forwarder outside sli Tests` {
        @Test
        func `a forwarder is found behind each type that can hold the octet`() {
            let source = """
                extension Array {
                    @_disfavoredOverload func a(_ x: Swift.UInt8) {}
                    @_disfavoredOverload func b(_ x: Kit.Box<UInt8>) {}
                    @_disfavoredOverload func c(_ x: Kit.Box<Int>) {}
                    @_disfavoredOverload func d(_ x: [Int: UInt8]) {}
                    @_disfavoredOverload func e(_ x: [UInt8: Int]) {}
                    @_disfavoredOverload func f(_ x: UInt8!) {}
                    @_disfavoredOverload func g(_ x: inout UInt8) {}
                    @_disfavoredOverload func h(_ x: UInt8?) {}
                    @_disfavoredOverload func i(_ x: some Sequence<UInt8>) {}
                    @_disfavoredOverload func j(_ x: (Int, UInt8)) {}
                    @_disfavoredOverload func k(_ x: (Int, Int)) {}
                    @_disfavoredOverload func l(_ x: (UInt8) -> Int) {}
                    @_disfavoredOverload func m(_ x: (Int) -> UInt8) {}
                    @_disfavoredOverload func n(_ x: Int.Type) {}
                    @_disfavoredOverload func o() -> UInt8 { 0 }
                    @_disfavoredOverload func p<T>(_ x: T) where T == UInt8 {}
                    @_disfavoredOverload func q<T>(_ x: T) where UInt8 == T {}
                    @_disfavoredOverload func r<T>(_ x: T) where T: C, T == Int {}
                    @_disfavoredOverload init<T>(_ x: T) where T == UInt8 {}
                    @_disfavoredOverload init<T>(_ x: T) where T == Int {}
                    @_disfavoredOverload init(_ x: Int) {}
                    @inlinable @_disfavoredOverload func s(_ x: Box<Int, UInt8>) {}
                    @inlinable func t(_ x: UInt8) {}
                    @_disfavoredOverload func u() {}
                    @_disfavoredOverload func v() -> Int { 0 }
                }
                """
            let observation = Lint.Rule.`stdlib forwarder outside sli`.observe(Lint.Source.parsed(from: source, file: "test.swift"), .warning)
            #expect(observation.findings.map(\.location.line) == [2, 3, 5, 6, 7, 8, 9, 10, 11, 13, 14, 16, 17, 18, 20, 23])
        }

        @Test
        func `only an extension of a standard type is a place for a forwarder`() {
            let source = """
                extension Swift.Array { @_disfavoredOverload func a(_ x: UInt8) {} }
                extension Kit.Array { @_disfavoredOverload func a(_ x: UInt8) {} }
                extension Kit.Swift.Array { @_disfavoredOverload func a(_ x: UInt8) {} }
                extension [Int] { @_disfavoredOverload func a(_ x: UInt8) {} }
                extension Kite { @_disfavoredOverload func a(_ x: UInt8) {} }
                extension Array<Int> { @_disfavoredOverload func a(_ x: UInt8) {} }
                extension Array<Swift.Int> { @_disfavoredOverload func a(_ x: UInt8) {} }
                extension Array<Kit.Int> { @_disfavoredOverload func a(_ x: UInt8) {} }
                extension Array<Kite> { @_disfavoredOverload func a(_ x: UInt8) {} }
                extension Array<(Int, Int)> { @_disfavoredOverload func a(_ x: UInt8) {} }
                extension Array<Array<UInt8>> { @_disfavoredOverload func a() {} }
                extension Array<3> { @_disfavoredOverload func a(_ x: UInt8) {} }
                extension Array where Element == UInt8 { @_disfavoredOverload func a() {} }
                extension Array where Element == UInt8 { @_disfavoredOverload init() {} }
                extension Array where Element: C { @_disfavoredOverload func a() {} }
                struct Kite { @_disfavoredOverload func a(_ x: UInt8) {} }
                """
            let observation = Lint.Rule.`stdlib forwarder outside sli`.observe(Lint.Source.parsed(from: source, file: "test.swift"), .warning)
            #expect(observation.findings.map(\.location.line) == [1, 6, 7, 11, 12, 13, 14])
        }

        @Test
        func `an attribute behind a condition marks no forwarder`() {
            let source = """
                extension Array {
                    #if A
                    @_disfavoredOverload
                    #endif
                    func a(_ x: UInt8) {}
                }
                """
            let observation = Lint.Rule.`stdlib forwarder outside sli`.observe(Lint.Source.parsed(from: source, file: "test.swift"), .warning)
            #expect(observation.findings.map(\.location.line) == [])
        }

        @Test
        func `the integration of the standard library may hold forwarders`() {
            let source = """
                extension Array { @_disfavoredOverload func a(_ x: UInt8) {} }
                """
            let observation = Lint.Rule.`stdlib forwarder outside sli`.observe(Lint.Source.parsed(from: source, file: "Kit/Sources/Kit Standard Library Integration/A.swift"), .warning)
            #expect(observation.findings.map(\.location.line) == [])
        }

        @Test
        func `the target after the last folder of sources decides`() {
            let source = """
                extension Array { @_disfavoredOverload func a(_ x: UInt8) {} }
                """
            let observation = Lint.Rule.`stdlib forwarder outside sli`.observe(Lint.Source.parsed(from: source, file: "Kit Standard Library Integration/Sources/Kit/A.swift"), .warning)
            #expect(observation.findings.map(\.location.line) == [1])
        }

        @Test
        func `a folder outside the sources is no integration`() {
            let source = """
                extension Array { @_disfavoredOverload func a(_ x: UInt8) {} }
                """
            let observation = Lint.Rule.`stdlib forwarder outside sli`.observe(Lint.Source.parsed(from: source, file: "Kit Standard Library Integration/A.swift"), .warning)
            #expect(observation.findings.map(\.location.line) == [1])
        }
    }
#endif
