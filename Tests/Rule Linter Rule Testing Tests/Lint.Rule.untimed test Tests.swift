#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Testing

    extension `Lint.Rule Tests` {
        @Suite
        struct `untimed test Tests` {
            @Suite struct Unit {}
            @Suite struct `Edge Case` {}
        }
    }

    extension `Lint.Rule Tests`.`untimed test Tests` {
        static func findings(_ source: Swift::String, in file: Lint.Source.Name = "Tests/Fixture Tests/Fixture Tests.swift") -> [Diagnostic.Record] {
            let parsed = Lint.Source.parsed(from: source, file: file)
            return Lint.Rule.`untimed test`.observe(parsed, .warning).findings
        }
    }

    extension `Lint.Rule Tests`.`untimed test Tests`.Unit {
        @Test
        func `a socket test without a time limit is a finding`() {
            let findings = `Lint.Rule Tests`.`untimed test Tests`.findings(
                "@Test func `echoes`() async throws {\n    let listener = try await Socket.TCP.Listener.bind(port: 0)\n}"
            )
            #expect(findings.count == 1)
            #expect(findings.first?.identifier == "untimed test")
            #expect(findings.first?.message.contains("`Socket.TCP.Listener.bind`") == true)
        }

        @Test
        func `a socket test with its own time limit is no finding`() {
            let source =
                "@Test(.timeLimit(.minutes(1))) func `echoes`() async throws {\n"
                + "    let listener = try await Socket.TCP.Listener.bind(port: 0)\n}"
            #expect(`Lint.Rule Tests`.`untimed test Tests`.findings(source).isEmpty)
        }

        @Test
        func `a socket test whose suite has a time limit is no finding`() {
            let source =
                "@Suite(.timeLimit(.minutes(1))) struct Echo {\n    @Test func `echoes`() async throws {\n"
                + "        let listener = try await Socket.TCP.Listener.bind(port: 0)\n    }\n}"
            #expect(`Lint.Rule Tests`.`untimed test Tests`.findings(source).isEmpty)
        }

        @Test(arguments: ["@Test(.hang) func", "@Test func"])
        func `a test with hang is no finding, and one without a limit is told to take it`(head: Swift::String) {
            let findings = `Lint.Rule Tests`.`untimed test Tests`.findings("\(head) `echoes`() async throws {\n    try await echo()\n}")
            #expect(findings.map { $0.message.contains("`.hang`") } == (head.contains(".hang") ? [] : [true]))
        }

        @Test(arguments: [
            ("struct A { init(recv: () -> Void) { recv() } }", 0), ("struct A { init(other recv: () -> Void) { recv() } }", 0),
            ("struct A { init(recv other: () -> Void) { recv() } }", 1), ("struct A { subscript(recv: () -> Int) -> Int { recv() } }", 0),
            ("for recv in calls where recv() {}", 0), ("for call in calls where recv() {}", 1), ("while let recv = next() { recv() }", 0),
            ("do { try a() } catch let recv { recv() }", 0), ("run { (recv: () -> Void) in recv() }", 0), ("run { (recv other: () -> Void) in recv() }", 1),
        ])
        func `a call of a name that is bound around it is not the function of the system`(body: Swift::String, count: Swift::Int) {
            #expect(`Lint.Rule Tests`.`untimed test Tests`.findings("@Test func `echoes`() {\n    \(body)\n}").count == count, "\(body)")
        }

        @Test
        func `a pure value test is no finding`() {
            #expect(`Lint.Rule Tests`.`untimed test Tests`.findings("@Test func `adds`() {\n    #expect(1 + 1 == 2)\n}").isEmpty)
        }

        @Test
        func `a test that awaits a continuation is a finding`() {
            let source = "@Test func `resumes`() async {\n    await withCheckedContinuation { $0.resume() }\n}"
            let findings = `Lint.Rule Tests`.`untimed test Tests`.findings(source)
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("`withCheckedContinuation`") == true)
        }

        @Test
        func `an async test that only awaits another task is a finding`() {
            let source = "@Test func `writes`() async throws {\n    try await Task { try await database.insert(row) }.value\n}"
            let findings = `Lint.Rule Tests`.`untimed test Tests`.findings(source)
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("is `async`") == true)
        }

        @Test
        func `an async test whose suite has a time limit is no finding`() {
            let source =
                "@Suite(.timeLimit(.minutes(1))) struct Store {\n    @Test func `writes`() async throws {\n"
                + "        try await Task { try await database.insert(row) }.value\n    }\n}"
            #expect(`Lint.Rule Tests`.`untimed test Tests`.findings(source).isEmpty)
        }

        @Test
        func `a test that waits on a semaphore is a finding`() {
            let source = "@Test func `signals`() {\n    let semaphore = DispatchSemaphore(value: 0)\n    semaphore.wait()\n}"
            #expect(`Lint.Rule Tests`.`untimed test Tests`.findings(source).count == 1)
        }

        @Test
        func `a test that spawns a process is a finding`() {
            let source = "@Test func `runs`() throws {\n    _ = try Process.Spawn.run(configuration)\n}"
            #expect(`Lint.Rule Tests`.`untimed test Tests`.findings(source).count == 1)
        }
    }

    extension `Lint.Rule Tests`.`untimed test Tests`.`Edge Case` {
        @Test
        func `a checkout under a hidden folder is judged by its path in the package`() {
            let parsed = Lint.Source.parsed(
                from: "@Test func `echoes`() async throws {\n    let listener = try await Socket.TCP.Listener.bind(port: 0)\n}",
                file: "/__w/.github/.github/work/lintfleet/fixture/Tests/Fixture Tests/Fixture Tests.swift",
                path: Path::Path(stringLiteral: "Tests/Fixture Tests/Fixture Tests.swift")
            )
            #expect(Lint.Rule.`untimed test`.observe(parsed, .warning).findings.count == 1)
        }

        @Test
        func `a limit on a suite declared in the same file reaches the tests of its extension`() {
            let source =
                "extension Socket.Test {\n    @Suite(.timeLimit(.minutes(1))) struct Echo {}\n}\n"
                + "extension Socket.Test.Echo {\n    @Test func `echoes`() async throws {\n"
                + "        _ = try await Socket.TCP.Listener.bind(port: 0)\n    }\n}"
            #expect(`Lint.Rule Tests`.`untimed test Tests`.findings(source).isEmpty)
        }

        @Test
        func `I O in a helper of the same file is a finding`() {
            let source =
                "@Test func `echoes`() async throws {\n    try await serve()\n}\n"
                + "private func serve() async throws {\n    let connection = try await listener.accept()\n}"
            let findings = `Lint.Rule Tests`.`untimed test Tests`.findings(source)
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("`.accept(…)`") == true)
        }

        @Test
        func `a value of an I O namespace is no finding`() {
            let source = "@Test func `parses`() {\n    #expect(Socket.IP.Address(\"::1\") != nil)\n}"
            #expect(`Lint.Rule Tests`.`untimed test Tests`.findings(source).isEmpty)
        }

        @Test
        func `an initializer of an I O type is no finding`() {
            let source = "@Test func `holds its path`() {\n    let directory = File.Directory(path)\n    #expect(directory.path == path)\n}"
            #expect(`Lint.Rule Tests`.`untimed test Tests`.findings(source).isEmpty)
        }

        @Test
        func `a call of a local function named like a C function is no finding`() {
            let source =
                "@Test func `parses`() {\n    func read(_ text: String) -> Int? { Int(text) }\n"
                + "    for text in texts {\n        #expect(read(text) != nil)\n    }\n}"
            #expect(`Lint.Rule Tests`.`untimed test Tests`.findings(source).isEmpty)
        }

        @Test
        func `a call of a local function declared in a conditional block is no finding`() {
            let source =
                "@Test func `parses`() {\n    #if os(Linux)\n    func open(_ text: String) -> Int? { Int(text) }\n"
                + "    #endif\n    #expect(open(\"1\") == 1)\n}"
            #expect(`Lint.Rule Tests`.`untimed test Tests`.findings(source).isEmpty)
        }

        @Test
        func `I O inside a local function is a finding`() {
            let source =
                "@Test func `echoes`() {\n    func drain() {\n        _ = recv(descriptor, buffer, 1, 0)\n    }\n"
                + "    drain()\n}"
            let findings = `Lint.Rule Tests`.`untimed test Tests`.findings(source)
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("`recv(…)`") == true)
        }

        @Test
        func `a C call outside the scope of the local function of its name is a finding`() {
            let source =
                "@Test func `parses`() {\n    do {\n        func read(_ text: String) -> Int? { Int(text) }\n    }\n"
                + "    _ = read(descriptor, buffer, 1)\n}"
            let findings = `Lint.Rule Tests`.`untimed test Tests`.findings(source)
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("`read(…)`") == true)
        }

        @Test(arguments: [
            "func model(_ read: (Int) -> Int) -> Int {\n    read(1)\n}\n@Test func `parses`() {\n    #expect(model { $0 } == 1)\n}",
            "@Test func `parses`() {\n    func model(with read: (Int) -> Int) -> Int { read(1) }\n}",
            "@Test func `parses`() {\n    _ = readers.map { read in read(1) }\n}",
            "@Test func `parses`() {\n    _ = readers.map { (read: Reader) in read(1) }\n}",
            "@Test func `parses`() {\n    _ = { [read = reader] in read(1) }\n}",
            "@Test func `parses`() {\n    let read = reader\n    #expect(read(1) == 1)\n}",
            "@Test func `parses`() {\n    var (read, write) = pair\n    #expect(read(1) == write(1))\n}",
            "@Test func `parses`() {\n    guard let read = reader else { return }\n    #expect(read(1) == 1)\n}",
            "@Test func `parses`() {\n    if let read = reader, read(1) == 1 {\n        _ = read(2)\n    }\n}",
            "@Test func `parses`() {\n    for read in readers {\n        _ = read(1)\n    }\n}",
            "@Test func `parses`() {\n    switch reader {\n    case .some(let read): _ = read(1)\n    case .none: break\n    }\n}",
            "@Test func `parses`() {\n    switch reader {\n    case let .some(read) where read(1) == 1: _ = read(2)\n    default: break\n    }\n}",
        ])
        func `a call of a local name is no finding`(source: Swift::String) {
            #expect(`Lint.Rule Tests`.`untimed test Tests`.findings(source).isEmpty)
        }

        @Test(arguments: [
            "func model(_ read: (Int) -> Int) -> Int {\n    read(1)\n}\n@Test func `parses`() {\n    _ = read(descriptor, buffer, 1)\n}",
            "@Test func `parses`() {\n    _ = readers.map { read in read(1) }\n    _ = read(descriptor, buffer, 1)\n}",
            "@Test func `parses`() {\n    _ = read(descriptor, buffer, 1)\n    let read = reader\n}",
            "@Test func `parses`() {\n    let read = read(descriptor, buffer, 1)\n}",
            "@Test func `parses`() {\n    if let read = reader {\n    } else {\n        _ = read(descriptor, buffer, 1)\n    }\n}",
        ])
        func `a C call outside the scope of a local name is a finding`(source: Swift::String) {
            let findings = `Lint.Rule Tests`.`untimed test Tests`.findings(source)
            #expect(findings.count == 1)
            #expect(findings.first?.message.contains("`read(…)`") == true)
        }

        @Test
        func `a counted test has the limit of its generated suite, and no other test has it`() {
            let test = "    @Test func `writes`() async {\n        await store.write()\n    }\n}"
            let counted: Lint.Source.Name = "Tests/Allocations/Fixture/Fixture Counted Tests.swift"
            func count(_ opening: Swift::String, in file: Lint.Source.Name) -> Swift::Int {
                `Lint.Rule Tests`.`untimed test Tests`.findings("\(opening) {\n\(test)", in: file).count
            }
            #expect(count("extension Allocations", in: counted) == 0)
            #expect(count("@Suite struct Store", in: counted) == 1)
            #expect(count("extension Allocations", in: "Tests/Fixture Tests/Allocations Tests.swift") == 1)
            #expect(count("extension Allocations", in: "Allocations/Tests/Fixture Tests.swift") == 1)
        }

        @Test
        func `a test outside the tests is not judged`() {
            let parsed = Lint.Source.parsed(
                from: "@Test func `echoes`() async throws {\n    _ = try await Socket.TCP.Listener.bind(port: 0)\n}",
                file: "Sources/Fixture/Fixture.swift"
            )
            #expect(Lint.Rule.`untimed test`.observe(parsed, .warning).findings.isEmpty)
        }
    }
#endif
