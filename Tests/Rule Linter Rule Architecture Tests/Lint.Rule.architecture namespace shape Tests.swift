#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Architecture

    enum `Lint.Rule Tests` {}

    extension `Lint.Rule Tests` {
        @Suite
        struct `architecture namespace shape Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`architecture namespace shape Tests` {
        static func findings(
            in source: String,
            file: String = "Sources/Model Core/Model.swift"
        ) -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`architecture namespace shape`.observe(parsed, .warning).findings
        }

        @Test
        func `an instance method in a caseless enum is flagged`() {
            let source = """
                public enum Render {
                  public func run() {}
                }
                """
            #expect(Self.findings(in: source).count == 1)
        }

        @Test
        func `an instance computed property in a caseless enum is flagged`() {
            let source = """
                enum Format {
                  var width: Int { 80 }
                }
                """
            #expect(Self.findings(in: source).count == 1)
        }

        @Test
        func `an initializer in a caseless enum is flagged`() {
            let source = """
                enum Order {
                  init() {}
                }
                """
            #expect(Self.findings(in: source).count == 1)
        }

        @Test
        func `a subscript in a caseless enum is flagged`() {
            let source = """
                enum Table {
                  subscript(index: Int) -> Int { index }
                }
                """
            #expect(Self.findings(in: source).count == 1)
        }

        @Test
        func `static members in a namespace are the correct shape`() {
            let source = """
                public enum Render {
                  public static let defaultWidth = 80
                  public static func run() {}
                  public struct Options {}
                  public typealias Width = Int
                }
                """
            #expect(Self.findings(in: source).isEmpty)
        }

        @Test
        func `an enum WITH cases keeps its instance members`() {
            let source = """
                public enum Order {
                  case ascending
                  case descending
                  public func reversed() -> Order { self == .ascending ? .descending : .ascending }
                }
                """
            #expect(Self.findings(in: source).isEmpty)
        }

        @Test
        func `a Never-style caseless enum with a conformance clause is exempt`() {
            let source = """
                public enum Impossible: CustomStringConvertible {
                  public var description: String { "impossible" }
                }
                """
            #expect(Self.findings(in: source).isEmpty)
        }

        @Test
        func `a caseless enum nested in a cased enum is judged on its own`() {
            let source = """
                public enum Outer {
                  case value
                  public enum Inner {
                    func hidden() {}
                  }
                }
                """
            #expect(Self.findings(in: source).count == 1)
        }

        @Test
        func `a struct with instance members is out of population`() {
            let source = """
                public struct Render {
                  public func run() {}
                }
                """
            #expect(Self.findings(in: source).isEmpty)
        }

        @Test
        func `every phantom instance member is reported`() {
            let source = """
                enum Namespace {
                  func first() {}
                  var second: Int { 2 }
                  static func fine() {}
                }
                """
            #expect(Self.findings(in: source).count == 2)
        }

        @Test(arguments: [
            ("enum A { typealias B = Int }", 0), ("enum A { subscript(i: Int) -> Int { i } }", 1), ("enum A { static subscript(i: Int) -> Int { i } }", 0),
            ("enum A { init() {} }", 1), ("enum A { var b: Int { 1 } }", 1), ("enum A { class func b() {} }", 0), ("enum A: P { func b() {} }", 0), ("enum A { case a; func b() {} }", 0),
        ])
        func `an instance member of an enum without cases or conformances is found, and no other`(source: Swift::String, count: Swift::Int) {
            let parsed = Lint.Source.parsed(from: source, file: "Sources/A/A.swift")
            #expect(Lint.Rule.`architecture namespace shape`.observe(parsed, .warning).findings.count == count)
        }
    }
#endif
