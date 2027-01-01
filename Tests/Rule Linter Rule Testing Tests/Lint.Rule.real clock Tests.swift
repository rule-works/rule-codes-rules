#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Rule_Linter_Rule_Testing
    import SwiftParser
    import Testing

    extension `Lint.Rule Tests` {
        @Suite
        struct `real clock Tests` {}
    }

    extension `Lint.Rule Tests`.`real clock Tests` {
        static func findings(_ source: Swift::String, license: Lint.Source.Index.License = .absent) -> [Diagnostic.Record] {
            var index = Lint.Source.Index.collect(from: Parser.parse(source: source))
            index.license = license
            let parsed = Lint.Source.parsed(from: source, file: "Tests/Fixture Tests/Fixture Tests.swift", index: index)
            return Lint.Rule.`real clock`.observe(parsed, .note).findings
        }

        static let link = ".bug(\"https://github.com/owner/name/issues/7\")"

        @Test(arguments: [
            ("let clock = ContinuousClock()", "ContinuousClock"),
            ("let clock = Swift::ContinuousClock()", "ContinuousClock"),
            ("let clock = Swift.SuspendingClock()", "SuspendingClock"),
            ("let moment: ContinuousClock.Instant? = nil", "ContinuousClock"),
            ("let end = DispatchTime.now() + 1", "DispatchTime.now"),
            ("let start = Date()", "Date()"),
            ("let start = Foundation.Date()", "Date()"),
            ("let start = Foundation::Date()", "Date()"),
            ("let start = Date.now", "Date.now"),
            ("try await Task.sleep(for: .seconds(1))", "Task.sleep"),
            ("try await Task<Never, Never>.sleep(nanoseconds: 1)", "Task.sleep"),
            ("Thread.sleep(forTimeInterval: 1)", "Thread.sleep"),
            ("sleep(1)", "sleep"),
            ("Darwin.sleep(1)", "sleep"),
            ("usleep(1)", "usleep"),
            ("nanosleep(&time, nil)", "nanosleep"),
        ])
        func `each real clock and sleep is one finding that names it`(body: Swift::String, name: Swift::String) {
            let findings = Self.findings("@Test func `a`() async throws { \(body) }")
            #expect(findings.map { $0.message.contains("`\(name)`") } == [true])
        }

        @Test func `measure is a finding where XCTest is imported, and another measure is none`() {
            let body = "final class A: XCTestCase { func testA() { measure { a() }; self.measure { b() } } }"
            #expect(Self.findings("import XCTest\n" + body).count == 2)
            #expect(Self.findings("import Testing\n@Test func `a`() { measure { a() } }").isEmpty)
        }

        @Test func `a sleep that the file declares, a method named sleep and a test clock are none`() {
            #expect(Self.findings("func sleep(_ count: Int) {}\n@Test func `a`() { sleep(1) }").isEmpty)
            #expect(Self.findings("@Test func `a`() async throws { try await clock.sleep(for: .seconds(1)); robot.sleep() }").isEmpty)
            #expect(Self.findings("@Test func `a`() { let clock = Clock.Test(); clock.advance(by: .seconds(1)) }").isEmpty)
        }

        @Test func `a sleep that is handed its waiter by a trailing closure or by: is none`() {
            #expect(Self.findings("@Test func `a`() { POSIX.Kernel.Thread.sleep(.seconds(3)) { d in d } }").isEmpty)
            #expect(Self.findings("@Test func `a`() { POSIX.Kernel.Thread.sleep(.seconds(3), by: { d in d }) }").isEmpty)
            #expect(Self.findings("@Test func `a`() { sleep(1) { d in d } }").isEmpty)
            #expect(Self.findings("@Test func `a`() { Thread.sleep(forTimeInterval: 1) }").count == 1)
        }

        @Test func `a date with a value and a Date that the file declares are none`() {
            #expect(Self.findings("@Test func `a`() { let start = Date(timeIntervalSince1970: 0) }").isEmpty)
            #expect(Self.findings("struct Date {}\n@Test func `a`() { let start = Date() }").isEmpty)
        }

        @Test func `a file under an upstream's licence is passed over`() {
            let source = "@Test func `a`() async throws { try await Task.sleep(for: .seconds(1)) }"
            let upstream = "Apache License\nVersion 2.0, January 2004\n\nCopyright 2024 Apple Inc. and the project authors"
            #expect(Self.findings(source, license: .text(upstream)).isEmpty)
            #expect(Self.findings(source).count == 1)
        }

        @Test func `a test or a suite that links its issue is passed over, a bug without a link is not`() {
            let body = "func `a`() async throws { try await Task.sleep(for: .seconds(1)) }"
            #expect(Self.findings("@Test(\(Self.link)) \(body)").isEmpty)
            #expect(Self.findings("@Suite(\(Self.link)) struct A { @Suite struct B { @Test \(body) } }").isEmpty)
            #expect(Self.findings("@Test(.bug(id: 7)) \(body)").count == 1)
            #expect(Self.findings("@Test(.bug(\"it is slow\")) \(body)").count == 1)
            #expect(Self.findings("@Test(\(Self.link)) func `b`() {}\n@Test \(body)").count == 1)
        }
    }
#endif
