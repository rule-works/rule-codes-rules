#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Path
    import Fleet
    import Testing

    @testable import Rule_Linter_Rule_Architecture

    extension `Lint.Rule Tests` {
        @Suite struct `concept Tests` {
            @Test func `raw concept's controls hold`() {
                for outcome in Lint.Rule.`raw concept`.outcomes() { #expect(outcome.holds, "\(outcome)") }
            }

            @Test func `concept parallel's controls hold`() {
                for outcome in Lint.Rule.`concept parallel`.outcomes() { #expect(outcome.holds, "\(outcome)") }
            }

            static func count(_ source: Swift::String, by rule: Lint.Rule, file: Swift::String = "Sources/Ledger/Ledger.swift") -> Swift::Int {
                rule.observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(file)), .warning).findings.count
            }

            @Test(arguments: [
                ("Sources/Ledger/A.swift", "Ledger"), ("x/Sources/Old/Sources/Ledger/In/A.swift", "Ledger"), ("Sources/A.swift", nil), ("Ledger/A.swift", nil),
                ("Tests/Sources/Ledger/A.swift", nil), ("Sources", nil),
            ])
            func `a file's target is the folder after the last Sources, and a test has none`(file: Path::Path, target: Swift::String?) {
                #expect(Fleet::Fleet.Concept.target(of: file) == target)
            }

            @Test(arguments: [
                ("struct A { let url: String }", 1), ("struct A { let url = make() }", 0), ("struct A { let (url, b): (String, String) }", 0), ("let url: String", 0),
                ("func f(url: String?) {}", 1), ("func f(_ url: Swift.String) {}", 1), ("init(url: Substring) {}", 1), ("func f(url: URI) {}", 0),
                ("func f(port: Int?) {}", 1), ("func f(port: String) {}", 0), ("func f(url: Int) {}", 0), ("func f(baseURL: String) {}", 1), ("func f(urlBase: String) {}", 0),
                ("func f(url: String = #function) {}", 0), ("func f(module: String, path: String) {}", 0), ("func f(path: String) {}", 1), ("func f(path: [String]?) {}", 0),
                ("struct A { func f(module: String, label: String) {}; func g(path: String) {} }", 1), ("struct A { func f(module: String, path: String) {}; let path: String }", 0),
                ("struct Download { struct Declaration { let path: String } }", 0), ("enum JSON { struct Path { let path: String } }", 0),
                ("enum JSON { struct Pointer { let path: String } }", 0), ("struct CodeBlock { let language: String }", 0), ("struct Code { let language: String }", 1),
                ("func f(keyPath: String, filePath: String) {}", 1), ("struct ContentDisposition { let filename: String }", 0),
            ])
            func `a raw value under a concept's name is found once, where it is no other thing`(source: Swift::String, count: Swift::Int) {
                #expect(Self.count(source, by: .`raw concept`) == count)
            }

            @Test(arguments: [("Sources/Ledger/A.swift", 1), ("Sources/Ledger SQL/A.swift", 0), ("Sources/Ledger CLI/A.swift", 0), ("A.swift", 0), ("Sources/Ledger Words/A.swift", 0)])
            func `a leaf holds raw values, and a member of a words target is a word`(file: Swift::String, count: Swift::Int) {
                #expect(Self.count("struct A { let url: String }", by: .`raw concept`, file: file) == count)
            }

            @Test
            func `only a type or a call of the owner's function is a parallel, and not every statement is a type`() {
                let source = "print(1)\nfunc Path() {}\nstruct Path {}\nstruct Other { struct Path {} }\nSecItemAdd(a, nil)"
                #expect(Self.count(source, by: .`concept parallel`) == 2)
                #expect(Self.count(source, by: .`concept parallel`, file: "Path.swift") == 0)
                #expect(Self.count(source, by: .`concept parallel`, file: "Sources/Path/Path.swift") == 1)
            }
        }
    }
#endif
