#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Memory

    extension `Lint.Rule Tests` {
        @Suite
        struct `clone-less box Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`clone-less box Tests` {
        static func findings(
            in source: Swift::String,
            file: Swift::String = "test.swift"
        ) -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`clone-less box`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`clone-less box Tests`.Unit {
        @Test
        func `suppressed-only box replacement without a twin is flagged`() {
            let findings = `Lint.Rule Tests`.`clone-less box Tests`.findings(
                in: """
                    extension Dictionary where S: ~Copyable {
                        public mutating func removeAll<K: Swift.Hashable & ~Copyable, V: ~Copyable>()
                        where S == Shared<Hash.Entry<K, V>, Engine<K, V>> {
                            self.store = Shared(Engine<K, V>())
                        }
                    }
                    """
            )
            let count = findings.count
            #expect(count == 1)
            if count == 1 {
                #expect(findings[0].identifier == "clone-less box")
                #expect(findings[0].severity == .warning)
            }
        }

        @Test
        func `suppressed initializer constructing the box without a twin is flagged`() {
            let findings = `Lint.Rule Tests`.`clone-less box Tests`.findings(
                in: """
                    extension Stack {
                        public init<Element: ~Copyable>(building: Element) {
                            self.store = Shared(Buffer<Storage<Memory.Allocator<Memory.Heap>>.Contiguous<Element>>.Linear())
                        }
                    }
                    """
            )
            #expect(findings.count == 1)
        }

        @Test
        func `where-clause suppression on an own parameter counts`() {
            let findings = `Lint.Rule Tests`.`clone-less box Tests`.findings(
                in: """
                    extension Queue {
                        public mutating func reset<E>() where E: ~Copyable, S == Shared<E, Ring<E>> {
                            self.store = Shared(Ring<E>())
                        }
                    }
                    """
            )
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`clone-less box Tests`.`Edge Case` {
        @Test
        func `extension-level column suppression alone does not count`() {
            let findings = `Lint.Rule Tests`.`clone-less box Tests`.findings(
                in: """
                    extension Deque where S: ~Copyable {
                        public mutating func reset() {
                            self.store = Shared(Ring())
                        }
                    }
                    """
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `suppressed overload without a box assignment is silent`() {
            let findings = `Lint.Rule Tests`.`clone-less box Tests`.findings(
                in: """
                    extension Dictionary {
                        public mutating func removeAll<K: ~Copyable, V: ~Copyable>() {
                            store.removeAll()
                        }
                    }
                    """
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `local Shared construction without self assignment is silent`() {
            let findings = `Lint.Rule Tests`.`clone-less box Tests`.findings(
                in: """
                    extension SlotMap {
                        public func snapshot<E: ~Copyable>() -> Shared<E, Slots<E>> {
                            let fresh = Shared(Slots<E>())
                            return fresh
                        }
                    }
                    """
            )
            #expect(findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`clone-less box Tests`.Unit {
        @Test
        func `the pinned pair is lawful — suppressed overload with an implicitly-Copyable twin`() {
            let findings = `Lint.Rule Tests`.`clone-less box Tests`.findings(
                in: """
                    extension Dictionary where S: ~Copyable {
                        public mutating func removeAll<K: Swift.Hashable, V>()
                        where S == Shared<Hash.Entry<K, V>, Engine<K, V>> {
                            self.store = Shared(Engine<K, V>())
                        }

                        public mutating func removeAll<K: Swift.Hashable & ~Copyable, V: ~Copyable>()
                        where S == Shared<Hash.Entry<K, V>, Engine<K, V>> {
                            self.store = Shared(Engine<K, V>())
                        }
                    }
                    """
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `suppression-free box replacement is lawful alone`() {
            let findings = `Lint.Rule Tests`.`clone-less box Tests`.findings(
                in: """
                    extension Array {
                        public mutating func reset<E>() where S == Shared<E, Linear<E>> {
                            self.store = Shared(Linear<E>())
                        }
                    }
                    """
            )
            #expect(findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`clone-less box Tests`.`Edge Case` {
        @Test(arguments: [
            ("func f<E: ~Copyable>() { self.a = Shared(b) }", 1),
            ("func f<E: Sendable & ~Copyable>() { self.a = Shared(b) }", 1),
            ("func f<E: ~Escapable>() { self.a = Shared(b) }", 0),
            ("func f<E: Sendable & ~Escapable>() { self.a = Shared(b) }", 0),
            ("func f<E: Sendable>() { self.a = Shared(b) }", 0),
            ("func f<E>() where S: ~Copyable { self.a = Shared(b) }", 0),
            ("func f<E>() where E.A: ~Copyable { self.a = Shared(b) }", 0),
            ("func f<E>() where E: Sendable { self.a = Shared(b) }", 0),
            ("func f<E>() where E == Int, E: ~Copyable { self.a = Shared(b) }", 1),
            ("func f() where E: ~Copyable { self.a = Shared(b) }", 0),
            ("func f<E: ~Copyable>()", 0),
            ("init<E: ~Copyable>()", 0),
            ("func f<E: ~Copyable>() { a.b = Shared(b) }", 0),
            ("func f<E: ~Copyable>() { a = Shared(b) }", 0),
            ("func f<E: ~Copyable>() { self.a = Other(b) }", 0),
            ("func f<E: ~Copyable>() { self.a = b }", 0),
            ("func f<E: ~Copyable>() { self.a = a.Shared(b) }", 0),
            ("func f<E: ~Copyable>() { self.a == Shared(b) }", 0),
            ("func f<E: ~Copyable>() { c = 1; self.a = Shared(b); self.d = Shared(b) }", 1),
            ("func f<E: ~Copyable>() { if c { self.a = Shared(b) } }", 1),
            ("func f<E: ~Copyable>() { self.a = Shared(b) }\nfunc g<E>() { self.a = Shared(b) }", 1),
            ("init<E: ~Copyable>() { self.a = Shared(b) }\ninit() {}", 0),
        ])
        func `an overload is flagged when it suppresses a parameter of its own and replaces the box`(source: Swift::String, count: Swift::Int) {
            #expect(`Lint.Rule Tests`.`clone-less box Tests`.findings(in: "extension A {\n\(source)\n}").count == count, "\(source)")
        }

        @Test func `the finding of an initializer stands at its keyword`() {
            let source = "extension A {\n    public init<E: ~Copyable>() { self.a = Shared(b) }\n}"
            #expect(`Lint.Rule Tests`.`clone-less box Tests`.findings(in: source).map { "\($0.location.line):\($0.location.column)" } == ["2:12"])
        }
    }
#endif
