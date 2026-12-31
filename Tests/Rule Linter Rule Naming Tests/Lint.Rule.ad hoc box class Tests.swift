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
        struct `ad hoc box class Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`ad hoc box class Tests` {
        static func findings(in source: String, file: String = "test.swift") -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`ad hoc box class`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`ad hoc box class Tests`.Unit {
        @Test
        func `_Box class is flagged`() {
            let source = """
                final class _Box<T> {
                    var value: T
                    init(_ value: T) { self.value = value }
                }
                """
            let findings = `Lint.Rule Tests`.`ad hoc box class Tests`.findings(in: source)
            #expect(findings.count == 1)
            if findings.count == 1 {
                #expect(findings[0].identifier == "ad hoc box class")
            }
        }

        @Test
        func `Storage class is flagged`() {
            let source = """
                final class Storage {
                    var buffer: [Int] = []
                }
                """
            let findings = `Lint.Rule Tests`.`ad hoc box class Tests`.findings(in: source)
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`ad hoc box class Tests`.`Edge Case` {
        @Test
        func `class with inheritance is NOT flagged`() {
            let source = """
                final class _Storage: ManagedBuffer<Int, Element> { }
                """
            let findings = `Lint.Rule Tests`.`ad hoc box class Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `unrelated class name is NOT flagged`() {
            let source = """
                final class Inventory {
                    var items: [Int] = []
                }
                """
            let findings = `Lint.Rule Tests`.`ad hoc box class Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `usableFromInline final class Storage canonical CoW backing is NOT flagged`() {
            let source = """
                @usableFromInline
                final class Storage {
                    @usableFromInline
                    var value: Int
                    @usableFromInline
                    init(_ value: Int) { self.value = value }
                }
                """
            let findings = `Lint.Rule Tests`.`ad hoc box class Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `usableFromInline final class _Box canonical backing is NOT flagged`() {
            let source = """
                @usableFromInline
                final class _Box<T> {
                    @usableFromInline
                    var value: T
                    @usableFromInline
                    init(_ value: T) { self.value = value }
                }
                """
            let findings = `Lint.Rule Tests`.`ad hoc box class Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `Storage without usableFromInline IS still flagged`() {
            let source = """
                final class Storage {
                    var value: Int = 0
                }
                """
            let findings = `Lint.Rule Tests`.`ad hoc box class Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `non-final class with usableFromInline IS still flagged`() {
            let source = """
                @usableFromInline
                class Storage {
                    @usableFromInline
                    var value: Int = 0
                }
                """
            let findings = `Lint.Rule Tests`.`ad hoc box class Tests`.findings(in: source)
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`ad hoc box class Tests`.`Edge Case` {
        static func count(_ source: Swift::String, file: Swift::String = "Sources/X/File.swift") -> Swift::Int {
            `Lint.Rule Tests`.`ad hoc box class Tests`.findings(in: source, file: file).count
        }

        @Test
        func `a box in a test, and the backing of a copy-on-write value, are meant`() {
            #expect(Self.count("class Box {}") == 1)
            #expect(Self.count("class _Box {}") == 1)
            #expect(Self.count("class __Box {}") == 0)
            #expect(Self.count("class Boxed {}") == 0)
            #expect(Self.count("class Box: Base {}") == 0)
            #expect(Self.count("class Box {}", file: "Tests/X Tests/File.swift") == 0)
            #expect(Self.count("@usableFromInline final class Storage {}") == 0)
            #expect(Self.count("@usableFromInline class Storage {}") == 1)
            #expect(Self.count("public final class Storage {}") == 1)
            #expect(Self.count("@frozen final class Storage {}") == 1)
        }
    }
#endif
