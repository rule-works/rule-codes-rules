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
        struct `phantom suppression Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`phantom suppression Tests` {
        static func findings(in source: String, file: String = "test.swift") -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`phantom suppression`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`phantom suppression Tests`.Unit {
        @Test
        func `extension Tagged where Tag is ~Copyable-only is flagged`() {
            let source = """
                extension Tagged where Underlying == Ordinal, Tag: ~Copyable {
                    public var probe: Int { 0 }
                }
                """
            let findings = `Lint.Rule Tests`.`phantom suppression Tests`.findings(in: source)
            #expect(findings.count == 1)
            if findings.count == 1 {
                #expect(findings[0].identifier == "phantom suppression")
                #expect(findings[0].severity == .warning)
            }
        }

        @Test
        func `init generic Tag used as Tagged discriminator is flagged`() {
            let source = """
                extension Int {
                    public init<Tag: ~Copyable>(_ x: Tagged<Tag, Ordinal>) { self = 0 }
                }
                """
            let findings = `Lint.Rule Tests`.`phantom suppression Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `typealias Index phantom Element is flagged`() {
            let source = "public typealias Index<Element: ~Copyable> = Tagged<Element, Ordinal>"
            let findings = `Lint.Rule Tests`.`phantom suppression Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `extension Property where Tag is ~Copyable-only is flagged`() {
            let source = """
                extension Property where Tag: ~Copyable {
                    public var probe: Int { 0 }
                }
                """
            let findings = `Lint.Rule Tests`.`phantom suppression Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `function generic Tag used as Tagged discriminator is flagged`() {
            let source = """
                extension Int {
                    public func make<Tag: ~Copyable>(_ x: Tagged<Tag, Ordinal>) -> Int { 0 }
                }
                """
            let findings = `Lint.Rule Tests`.`phantom suppression Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `subscript generic Tag used as Tagged discriminator is flagged`() {
            let source = """
                extension Int {
                    public subscript<Tag: ~Copyable>(x: Tagged<Tag, Ordinal>) -> Int { 0 }
                }
                """
            let findings = `Lint.Rule Tests`.`phantom suppression Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `doc comment prose does not silence a genuine finding`() {
            let source = """
                /// See [Tag] for background.
                extension Tagged where Underlying == Ordinal, Tag: ~Copyable {
                    public var probe: Int { 0 }
                }
                """
            let findings = `Lint.Rule Tests`.`phantom suppression Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `doc comment prose does not manufacture a false positive`() {
            let source = """
                extension Sequence {
                    /// Works like `Tagged<Tag, Underlying>` conceptually.
                    public func collect<Tag: ~Copyable>(_ x: [Tag]) {}
                }
                """
            let findings = `Lint.Rule Tests`.`phantom suppression Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`phantom suppression Tests`.`Edge Case` {
        @Test
        func `already-maximal ~Copyable and ~Escapable is NOT flagged`() {
            let source = """
                extension Tagged where Underlying == Ordinal, Tag: ~Copyable & ~Escapable {
                    public var probe: Int { 0 }
                }
                """
            let findings = `Lint.Rule Tests`.`phantom suppression Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `stored Element parameter is NOT flagged`() {
            let source = """
                extension Sequence {
                    public func collect<Element: ~Copyable>(_ x: [Element]) {}
                }
                """
            let findings = `Lint.Rule Tests`.`phantom suppression Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `param both phantom and stored is conservatively NOT flagged`() {
            let source = """
                extension Int {
                    public init<Tag: ~Copyable>(_ x: Tagged<Tag, Ordinal>, raw: Tag) { self = 0 }
                }
                """
            let findings = `Lint.Rule Tests`.`phantom suppression Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `extension of a non-wrapper type is NOT flagged`() {
            let source = """
                extension MyContainer where Element: ~Copyable {
                    public var probe: Int { 0 }
                }
                """
            let findings = `Lint.Rule Tests`.`phantom suppression Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `stored Underlying requirement in Tagged extension is NOT flagged`() {
            let source = """
                extension Tagged where Tag: ~Copyable & ~Escapable, Underlying: ~Copyable {
                    public var probe: Int { 0 }
                }
                """
            let findings = `Lint.Rule Tests`.`phantom suppression Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `positive Escapable composition on stored Underlying is NOT flagged`() {
            let source = """
                extension Tagged: Escapable where Tag: ~Copyable & ~Escapable, Underlying: Escapable & ~Copyable {}
                """
            let findings = `Lint.Rule Tests`.`phantom suppression Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `Index extension with copyable-only Element phantom IS flagged`() {
            let source = """
                extension Index where Element: ~Copyable {
                    public var probe: Int { 0 }
                }
                """
            let findings = `Lint.Rule Tests`.`phantom suppression Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `same-signature where-clause container binding is NOT flagged`() {
            let source = """
                struct Container<S: ~Copyable> {
                    init<E: ~Copyable, Resource: ~Copyable>(initialCapacity: Index<E>.Count)
                    where S == Buffer<Storage::Storage<Memory.Allocator<Resource>>.Contiguous<E>>.Linear {
                        fatalError()
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`phantom suppression Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `where-clause binding on an unrelated parameter still flags the true phantom`() {
            let source = """
                struct Container<S: ~Copyable> {
                    init<E: ~Copyable, Tag: ~Copyable, Resource: ~Copyable>(
                        initialCapacity: Index<E>.Count, x: Tagged<Tag, Ordinal>
                    )
                    where S == Buffer<Storage::Storage<Memory.Allocator<Resource>>.Contiguous<E>>.Linear {
                        fatalError()
                    }
                }
                """
            let findings = `Lint.Rule Tests`.`phantom suppression Tests`.findings(in: source)
            #expect(findings.count == 1)
            if findings.count == 1 {
                #expect(findings[0].identifier == "phantom suppression")
            }
        }
    }

    extension `Lint.Rule Tests`.`phantom suppression Tests`.`Edge Case` {
        @Test
        func `parameter used as UnsafeMutablePointer Pointee is NOT flagged`() {
            let source = """
                func store<E: ~Copyable>(
                    _ pointer: UnsafeMutablePointer<E>,
                    at index: Index<E>
                ) {}
                """
            let findings = `Lint.Rule Tests`.`phantom suppression Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `parameter used as UnsafePointer Pointee is NOT flagged`() {
            let source = """
                func load<E: ~Copyable>(
                    _ pointer: UnsafePointer<E>,
                    at index: Index<E>
                ) {}
                """
            let findings = `Lint.Rule Tests`.`phantom suppression Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `parameter used as UnsafeBufferPointer Element is NOT flagged`() {
            let source = """
                func scan<E: ~Copyable>(
                    _ buffer: UnsafeBufferPointer<E>,
                    from index: Index<E>
                ) {}
                """
            let findings = `Lint.Rule Tests`.`phantom suppression Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `phantom discriminator without a pointer position is still flagged`() {
            let source = """
                func advance<E: ~Copyable>(_ index: Index<E>, by step: Int) {}
                """
            let findings = `Lint.Rule Tests`.`phantom suppression Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `a non-stdlib pointer-like generic does NOT exempt the phantom`() {
            let source = """
                func advance<E: ~Copyable>(_ handle: MyPointer<E>, at index: Index<E>) {}
                """
            let findings = `Lint.Rule Tests`.`phantom suppression Tests`.findings(in: source)
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`phantom suppression Tests`.`Edge Case` {
        @Test
        func `module-qualified ~Swift.Escapable counts as maximal`() {
            let findings = `Lint.Rule Tests`.`phantom suppression Tests`.findings(
                in: "extension Tagged: Swift.Escapable where Tag: ~Copyable & ~Swift.Escapable, Underlying: Swift.Escapable & ~Copyable {}"
            )
            #expect(findings.isEmpty)
        }

        @Test
        func `module-qualified ~Swift.Copyable alone is still flagged`() {
            let findings = `Lint.Rule Tests`.`phantom suppression Tests`.findings(
                in: "extension Tagged where Underlying == Ordinal, Tag: ~Swift.Copyable { public var probe: Int { 0 } }"
            )
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`phantom suppression Tests`.`Edge Case` {
        static func count(_ source: Swift::String, file: Swift::String = "Sources/X/File.swift") -> Swift::Int {
            `Lint.Rule Tests`.`phantom suppression Tests`.findings(in: source, file: file).count
        }

        @Test
        func `a parameter that only tags needs no Copyable suppressed`() {
            #expect(Self.count("func f<T: ~Copyable>(a: Tagged<T, Int>) {}") == 1)
            #expect(Self.count("func f<T: ~Swift.Copyable>(a: Tagged<T, Int>) {}") == 1)
            #expect(Self.count("func f<T: ~Copyable & Sendable>(a: Index<T>) {}") == 1)
            #expect(Self.count("func f<T: ~Copyable & ~Escapable>(a: Index<T>) {}") == 0)
            #expect(Self.count("func f<T: Sendable & Hashable>(a: Index<T>) {}") == 0)
            #expect(Self.count("func f<T: ~Escapable>(a: Index<T>) {}") == 0)
            #expect(Self.count("func f<T: Sendable>(a: Index<T>) {}") == 0)
            #expect(Self.count("func f<T>(a: Index<T>) {}") == 0)
            #expect(Self.count("func f(a: Index<Int>) {}") == 0)
            #expect(Self.count("func f<T: ~Copyable>(a: Other<T>) {}") == 0)
            #expect(Self.count("typealias A<T: ~Copyable> = Property<T, Int>") == 1)
            #expect(Self.count("struct S { init<T: ~Copyable>(a: Index<T>) {} }") == 1)
            #expect(Self.count("struct S { subscript<T: ~Copyable>(a: Index<T>) -> Int { 0 } }") == 1)
        }

        @Test(arguments: [
            "consuming T", "borrowing T", "inout T", "[T]", "T?", "UnsafePointer<T>", "ManagedBuffer<T, Int>",
        ])
        func `a parameter whose values are also held needs it`(type: Swift::String) {
            #expect(Self.count("func f<T: ~Copyable>(a: Index<T>, b: \(type)) {}") == 0, "\(type)")
        }

        @Test(arguments: [
            ("Base == Tagged<T, Int>", 0), ("Tagged<T, Int> == Base", 0), ("Base == Tagged<T, Int>.Raw", 0), ("Base == Outer.Tagged<T, Int>", 0),
            ("Base == Tagged<T, Int>?", 0), ("Base == Box<Index<T>>", 0), ("Base == Index<Int>", 1), ("Base == Vector<3>", 1), ("Base == (Int, Int)", 1), ("Base: Sendable", 1),
        ])
        func `a parameter that a where clause binds inside another type needs it`(clause: Swift::String, count: Swift::Int) {
            #expect(Self.count("func f<T: ~Copyable, Base>(a: Index<T>, c: Base) where \(clause) {}") == count, "\(clause)")
        }

        @Test
        func `an extension of a wrapper suppresses nothing for its own tag`() {
            #expect(Self.count("extension Tagged where Tag: ~Copyable {}") == 1)
            #expect(Self.count("extension Tagging.Tagged where Tag: ~Copyable {}") == 1)
            #expect(Self.count("extension Index where Element: ~Copyable {}") == 1)
            #expect(Self.count("extension Property where Tag: ~Copyable, Base: ~Copyable {}") == 1)
            #expect(Self.count("extension Index where Tag: ~Copyable {}") == 0)
            #expect(Self.count("extension Tagged where Tag: Sendable {}") == 0)
            #expect(Self.count("extension Tagged where Tag == Int {}") == 0)
            #expect(Self.count("extension Tagged where Tag.A: ~Copyable {}") == 0)
            #expect(Self.count("extension Tagged {}") == 0)
            #expect(Self.count("extension [Int] where Tag: ~Copyable {}") == 0)
            #expect(Self.count("extension Other where Tag: ~Copyable {}") == 0)
        }
    }
#endif
