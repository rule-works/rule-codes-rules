#if Command && !os(Windows)
    import Fleet
    import Fleet_Command
    import Fleet_Policy
    import Lint
    import Lint_Place
    import Rule_Policy
    import Testing

    extension Fleet.Policy {
        static func located(in repository: Swift.String, kind: Swift.String) -> Fleet.Policy {
            let own = Fleet.Policy.rule(identity: .init())
            var located = own
            located.bundles = { read in
                own.bundles { name in
                    switch name {
                    case Fleet.Repository.Coordinate.variable: repository
                    case "RULE_STANDING_CLASS": kind
                    default: read(name)
                    }
                }
            }
            return located
        }
    }

    @Suite struct `Fleet.Policy.rule.catalog Tests` {
        struct Entry {
            let id: Swift.String
            var lines: [Swift.String]

            var applies: Swift.Bool { !lines.contains { $0.hasPrefix("  not in this repository") } }
            var statement: Swift.String? { lines.first { $0.hasPrefix("  rule: ") } }
            var isWanted: Swift.Bool { lines.contains { $0.hasPrefix("  check: wanted in ") } }
        }

        static let unexampled: Swift.Set<Swift.String> = [
            "malformed suppression directive", "redundant refinement", "unchecked sendable categorization",
            "unchecked sendable noncopyable",
        ]

        static func entries(_ text: Swift.String) -> [Entry] {
            var entries: [Entry] = []
            for line in text.split(separator: "\n", omittingEmptySubsequences: false).dropFirst() {
                if let head = line.firstMatch(of: /^([^ =].*) \((?:warning|error|note|remark)\)(?: \[.*\])?$/) {
                    entries.append(.init(id: Swift.String(head.1), lines: [Swift.String(line)]))
                } else if !entries.isEmpty {
                    entries[entries.count - 1].lines.append(Swift.String(line))
                }
            }
            return entries
        }

        static func judge(_ text: Swift.String, repository: Swift.String, kind: Swift.String) {
            let entries = Self.entries(text)
            let bundle = Fleet.Policy.located(in: repository, kind: kind).bundles { _ in nil }["rule"] ?? []
            let enabled = bundle.filter { $0.mode == .enabled }.map(\.rule.id.underlying)
            #expect(!enabled.isEmpty)
            #expect(entries.filter { !$0.isWanted }.map(\.id) == enabled.sorted())
            for entry in entries where entry.applies && !entry.isWanted {
                #expect(entry.statement?.hasPrefix("  rule: not stated") == false, "\(entry.id) has no statement")
                #expect(entry.lines.contains { $0.hasPrefix("  in: ") && $0.count > "  in: ".count }, "\(entry.id) names no kind of file")
                let isUnexampled = entry.lines.contains { $0.hasPrefix("  passes: no example") }
                #expect(!isUnexampled || Self.unexampled.contains(entry.id), "\(entry.id) has no example")
            }
        }

        @Test(.timeLimit(.minutes(5)))
        func `every rule of the bundle of an atom is in the catalog once, with a statement and an example`() async throws {
            let ended = await #expect(processExitsWith: .success, observing: [\.standardOutputContent]) {
                await Fleet.Application.run(under: .located(in: "rule-codes/byte", kind: "atom"), arguments: ["swift-linter", "--catalog", "rule"])
            }
            let text = Swift.String(decoding: try #require(ended).standardOutputContent, as: Swift.UTF8.self)
            Self.judge(text, repository: "rule-codes/byte", kind: "atom")
            let named = Self.entries(text).first { $0.id == "variable named impl" }
            #expect(named?.lines.first == "variable named impl (error) [API-NAME-012]")
            #expect(named?.statement == "  rule: do not bind a local as `impl` or `_impl` — it hides the type's identity.")
            #expect(named?.lines.contains { $0.hasPrefix("  seen: every variable bound as `impl`") } == true)
        }

        @Test(.timeLimit(.minutes(5)))
        func `every rule of the bundle of a standard is in the catalog once, with a statement and an example`() async throws {
            let ended = await #expect(processExitsWith: .success, observing: [\.standardOutputContent]) {
                await Fleet.Application.run(under: .located(in: "rule-codes/ietf-rfc-3339", kind: "standard"), arguments: ["swift-linter", "--catalog", "rule"])
            }
            let text = Swift.String(decoding: try #require(ended).standardOutputContent, as: Swift.UTF8.self)
            Self.judge(text, repository: "rule-codes/ietf-rfc-3339", kind: "standard")
        }

        @Test(.timeLimit(.minutes(5)))
        func `a rule placed in a layer applies in a composition`() async throws {
            let ended = await #expect(processExitsWith: .success, observing: [\.standardOutputContent]) {
                await Fleet.Application.run(under: .located(in: "rule-codes/json", kind: "composition"), arguments: ["swift-linter", "--catalog", "rule"])
            }
            let text = Swift.String(decoding: try #require(ended).standardOutputContent, as: Swift.UTF8.self)
            Self.judge(text, repository: "rule-codes/json", kind: "composition")
            #expect(Self.entries(text).first { $0.id == "libc import in composition" }?.applies == true)
        }

        @Test(.timeLimit(.minutes(5)))
        func `a rule placed in a layer does not apply in a repository outside the layers`() async throws {
            let ended = await #expect(processExitsWith: .success, observing: [\.standardOutputContent]) {
                await Fleet.Application.run(under: .located(in: "rule-codes/rule", kind: "control"), arguments: ["swift-linter", "--catalog", "rule"])
            }
            let text = Swift.String(decoding: try #require(ended).standardOutputContent, as: Swift.UTF8.self)
            Self.judge(text, repository: "rule-codes/rule", kind: "control")
            #expect(Self.entries(text).first { $0.id == "libc import in composition" }?.applies == false)
        }

        @Test(.timeLimit(.minutes(5)))
        func `the rules for a manifest and for a test file are those that give findings there`() async throws {
            let manifest = await #expect(processExitsWith: .success, observing: [\.standardOutputContent]) {
                await Fleet.Application.run(under: .located(in: "rule-codes/byte", kind: "atom"), arguments: ["swift-linter", "--catalog", "rule", "manifest"])
            }
            let test = await #expect(processExitsWith: .success, observing: [\.standardOutputContent]) {
                await Fleet.Application.run(under: .located(in: "rule-codes/byte", kind: "atom"), arguments: ["swift-linter", "--catalog", "rule", "test"])
            }
            let manifests = Swift.String(decoding: try #require(manifest).standardOutputContent, as: Swift.UTF8.self)
            let own = manifests.firstRange(of: "\n== ").flatMap { first in
                manifests[first.upperBound...].firstRange(of: "\n== ").map { Swift.String(manifests[..<$0.lowerBound]) }
            }
            let written = Self.entries(own ?? manifests).map(\.id)
            #expect(written.contains("path dependency"))
            #expect(!written.contains("variable named impl"))
            let tests = Self.entries(Swift.String(decoding: try #require(test).standardOutputContent, as: Swift.UTF8.self)).filter { !$0.isWanted }.map(\.id)
            #expect(tests.contains("test file suffix"))
            #expect(!tests.contains("untyped throws"))
            #expect(!tests.contains("fatal error outside tests"))
            #expect(!tests.contains("path dependency"))
        }
    }
#endif
