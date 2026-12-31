#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_Platform

    enum `Lint.Rule Tests` {}

    extension `Lint.Rule Tests` {
        @Suite
        struct `c type in public api Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
            @Suite struct Integration {}
        }
    }

    extension `Lint.Rule Tests`.`c type in public api Tests` {
        static func findings(
            in source: Swift::String,
            file: Swift::String = "test.swift"
        ) -> [Diagnostic
            .Record]
        {
            let parsed = Lint.Source.parsed(from: source, file: Lint.Source.Name(file))
            return Lint.Rule.`c type in public api`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`c type in public api Tests`.Unit {
        @Test
        func `public func with kevent parameter is flagged`() {
            let source = """
                public func register(events: [kevent]) -> Int { 0 }
                """
            let findings = `Lint.Rule Tests`.`c type in public api Tests`.findings(in: source)
            #expect(findings.count == 1)
            if findings.count == 1 {
                #expect(findings[0].identifier == "c type in public api")
            }
        }

        @Test
        func `member of a public extension with kevent parameter is flagged`() {
            let source = """
                public extension Reactor {
                    func register(events: [kevent]) {}
                }
                """
            let findings = `Lint.Rule Tests`.`c type in public api Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `public func with HANDLE return type is flagged`() {
            let source = """
                public func open() -> HANDLE { fatalError() }
                """
            let findings = `Lint.Rule Tests`.`c type in public api Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `public init with epoll_event parameter is flagged`() {
            let source = """
                public struct Foo {
                    public init(event: epoll_event) {}
                }
                """
            let findings = `Lint.Rule Tests`.`c type in public api Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `public func with generic member-type C type is flagged`() {
            let source = """
                public func register(pointer: Swift.UnsafePointer<kevent>) {}
                """
            let findings = `Lint.Rule Tests`.`c type in public api Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `public func with C type callback parameter is flagged`() {
            let source = """
                public func onEvent(_ handler: (kevent) -> Void) {}
                """
            let findings = `Lint.Rule Tests`.`c type in public api Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `public func with C type callback return is flagged`() {
            let source = """
                public func makeHandler() -> () -> kevent { fatalError() }
                """
            let findings = `Lint.Rule Tests`.`c type in public api Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `public func with C type in tuple is flagged`() {
            let source = """
                public func poll() -> (Int, kevent) { fatalError() }
                """
            let findings = `Lint.Rule Tests`.`c type in public api Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `public func with C type array element is flagged`() {
            let source = """
                public func register(events: [kevent]) {}
                """
            let findings = `Lint.Rule Tests`.`c type in public api Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `public func with C type dictionary key is flagged`() {
            let source = """
                public func register(table: [kevent: Int]) {}
                """
            let findings = `Lint.Rule Tests`.`c type in public api Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `public func with C type dictionary value is flagged`() {
            let source = """
                public func register(table: [Int: kevent]) {}
                """
            let findings = `Lint.Rule Tests`.`c type in public api Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `public func with C type metatype is flagged`() {
            let source = """
                public func register(type: kevent.Type) {}
                """
            let findings = `Lint.Rule Tests`.`c type in public api Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `public func with implicitly unwrapped optional C type is flagged`() {
            let source = """
                public func register(event: kevent!) {}
                """
            let findings = `Lint.Rule Tests`.`c type in public api Tests`.findings(in: source)
            #expect(findings.count == 1)
        }

        @Test
        func `public func with any-constrained C type is flagged`() {
            let source = """
                public func register(event: any kevent) {}
                """
            let findings = `Lint.Rule Tests`.`c type in public api Tests`.findings(in: source)
            #expect(findings.count == 1)
        }
    }

    extension `Lint.Rule Tests`.`c type in public api Tests`.`Edge Case` {
        @Test
        func `internal func with C type is NOT flagged`() {
            let source = """
                internal func raw(event: kevent) {}
                """
            let findings = `Lint.Rule Tests`.`c type in public api Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }

        @Test
        func `public func with ecosystem types is NOT flagged`() {
            let source = """
                public func register(events: [Kernel.Kqueue.Event]) {}
                """
            let findings = `Lint.Rule Tests`.`c type in public api Tests`.findings(in: source)
            #expect(findings.isEmpty)
        }
    }

    extension `Lint.Rule Tests`.`c type in public api Tests` {
        @Test
        func `a type of C is found behind each type that can hold it`() {
            let source = """
                public func a(_ x: Box<Int, pid_t>) {}
                public func b(_ x: Box<Int>) {}
                public func c(_ x: pid_t?) {}
                public func d(_ x: pid_t!) {}
                public func e(_ x: inout pid_t) {}
                public func f(_ x: some Sequence<pid_t>) {}
                public func g(_ x: pid_t.Type) {}
                public func h(_ x: (Int, pid_t)) {}
                public func i(_ x: (Int, Int)) {}
                public func j(_ x: (pid_t) -> Int) {}
                public func k(_ x: (Int) -> pid_t) {}
                public func l(_ x: Glibc.pid_t) {}
                public func m(_ x: Kit.Box<pid_t>) {}
                public func n(_ x: Kit.Box<Int>) {}
                public func o(_ x: A & B) {}
                public func p(_ x: [pid_t]) {}
                public func q(_ x: [Int: pid_t]) {}
                public func r(_ x: [pid_t: Int]) {}
                public func s() -> pid_t { 0 }
                public func t() -> Int { 0 }
                public func u() {}
                public struct S { public init(_ x: pid_t) {}; public init(a: Int) {} }
                func v(_ x: pid_t) {}
                """
            let observation = Lint.Rule.`c type in public api`.observe(Lint.Source.parsed(from: source, file: "test.swift"), .warning)
            #expect(observation.findings.map(\.location.line) == [1, 3, 4, 5, 6, 7, 8, 10, 11, 12, 13, 16, 17, 18, 19, 22])
        }
    }
#endif
