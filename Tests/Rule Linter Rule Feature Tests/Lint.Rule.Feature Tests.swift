#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import Testing

    @testable import Rule_Linter_Rule_Feature

    @Suite
    struct `Feature Tests` {
        @Suite struct Unit {}
        @Suite struct Integration {}
    }

    extension `Feature Tests` {
        static func findings(
            _ rule: Lint.Rule,
            _ source: Swift::String,
            file: Swift::String = "Sources/Noticeboard/Sweep.swift"
        ) -> [Diagnostic.Record] {
            rule.observe(Lint.Source.parsed(from: source, file: Lint.Source.Name(file)), .warning).findings
        }

        static let outside = """
            struct Helper {
              @AppStorage("k") var stored = 0
              func f() { withAnimation { }; _ = UserDefaults.standard }
            }
            """
    }

    extension `Feature Tests`.Unit {
        @Test
        func `user defaults forms fire inside a feature`() {
            let source = """
                @MainActor @Feature public struct Sweep {
                  struct State { @AppStorage("k") var stored = 0 }
                  func f(_ d: UserDefaults) { _ = UserDefaults.standard; @Shared(.appStorage("x")) var x = 0 }
                }
                """
            #expect(`Feature Tests`.findings(.`user defaults`, source).count == 4)
        }

        @Test
        func `outside a feature fires too: what an app persists lives in SQLite wherever it is written`() {
            #expect(`Feature Tests`.findings(.`user defaults`, `Feature Tests`.outside).count == 2)
            #expect(`Feature Tests`.findings(.`user defaults`, `Feature Tests`.outside, file: "Sources/Lookout Platform/Preferences.swift").count == 2)
        }

        @Test
        func `a test does not fire`() {
            #expect(`Feature Tests`.findings(.`user defaults`, `Feature Tests`.outside, file: "Tests/Lookout Tests/Fixture.swift").isEmpty)
            #expect(`Feature Tests`.findings(.`user defaults`, `Feature Tests`.outside, file: "/Users/x/lookout/Tests/Lookout Tests/Fixture.swift").isEmpty)
        }

        @Test
        func `extension of a feature in the same file fires`() {
            let source = """
                extension Noticeboard { @Feature struct Sweep {} }
                extension Noticeboard.Sweep { func f() { _ = UserDefaults.standard } }
                """
            #expect(`Feature Tests`.findings(.`user defaults`, source).count == 1)
        }

        @Test
        func `extension of a feature in another file fires`() throws {
            let fixture = try Lint.Source.Fixture(files: [
                "Sources/Noticeboard/Sweep.swift": "extension Noticeboard { @Feature struct Sweep {} }",
                "Sources/Noticeboard/Sweep+Body.swift": "extension Noticeboard.Sweep { func f() { withAnimation { } } }",
            ])
            let findings = Lint.Rule.`feature with animation`.observe(
                fixture.parsed("Sources/Noticeboard/Sweep+Body.swift"),
                .warning
            ).findings
            #expect(findings.count == 1)
        }
    }

    extension `Feature Tests`.Unit {
        @Test
        func `withAnimation fires inside a feature`() {
            let source = "@Feature struct Sweep { func f() { withAnimation(.default) { }; SwiftUI.withAnimation { } } }"
            #expect(`Feature Tests`.findings(.`feature with animation`, source).count == 2)
        }

        @Test
        func `Observing animation does not fire`() {
            let source = "@Feature struct Sweep { var rows = Observing(query).animation() }"
            #expect(`Feature Tests`.findings(.`feature with animation`, source).isEmpty)
        }

        @Test
        func `feature-named attribute lookalikes do not fire`() {
            let source = "@FeatureState struct Sweep { func f() { withAnimation { } } }"
            #expect(`Feature Tests`.findings(.`feature with animation`, source).isEmpty)
        }
    }

    extension `Feature Tests`.Unit {
        @Test(arguments: [
            "Sources/Noticeboard Feature/Helper.swift",
            "Sources/Noticeboard Feature/Nested/Helper.swift",
            "Tests/Noticeboard Feature/Helper.swift",
        ])
        func `every file of a Feature target is in scope`(file: Swift::String) {
            let rule = Lint.Rule.`feature with animation`
            #expect(`Feature Tests`.findings(rule, `Feature Tests`.outside, file: file).count == 1)
            let defaults = Lint.Rule.`user defaults`
            #expect(`Feature Tests`.findings(defaults, `Feature Tests`.outside, file: file).count == (file.hasPrefix("Tests/") ? 0 : 2))
        }

        @Test(arguments: [
            "Helper.swift",
            "Noticeboard Feature.swift",
            "Sources/Noticeboard Feature.swift",
            "Sources/Feature/Helper.swift",
            "Sources/NoticeboardFeature/Helper.swift",
            "Sources/Noticeboard Feature Tests/Helper.swift",
            "Sources/Noticeboard/Noticeboard Feature/Helper.swift",
            "Sources/ Feature/Helper.swift",
        ])
        func `near misses outside a Feature target do not fire`(file: Swift::String) {
            let rule = Lint.Rule.`feature with animation`
            #expect(`Feature Tests`.findings(rule, `Feature Tests`.outside, file: file).isEmpty)
        }

        @Test
        func `bare filename feature type still fires`() {
            let source = "@Feature struct Sweep { func f() { withAnimation { } } }"
            #expect(`Feature Tests`.findings(.`feature with animation`, source, file: "Sweep.swift").count == 1)
        }
    }

    extension `Feature Tests`.Integration {
        @Test
        func `controls hold for every rule`() {
            let rules: [Lint.Rule] = [
                .`user defaults`, .`feature with animation`, .`observing animation`, .`unlanded modify`, .`derived state`,
                .`change of computed`, .`state library`, .`device check`, .`feature suite isolation`,
            ]
            for rule in rules {
                let outcomes = rule.outcomes()
                #expect(outcomes.contains { $0.expected.count > 0 }, "\(rule.id)")
                for outcome in outcomes { #expect(outcome.holds, "\(outcome)") }
            }
        }
    }

    extension `Feature Tests`.Unit {
        @Test
        func `a view nested in a feature's namespace is not feature code`() {
            let source = """
                extension Noticeboard { @Feature struct Sweep {} }
                extension Noticeboard.Sweep.Row { func f() { withAnimation { } } }
                """
            #expect(`Feature Tests`.findings(.`feature with animation`, source, file: "Sources/Noticeboard SwiftUI/Row.swift").isEmpty)
        }
    }

    extension `Feature Tests`.Unit {
        static func feature(_ members: Swift::String) -> Swift::String { "@Feature struct Sweep { \(members) }" }

        @Test(arguments: [
            "a.filter { $0 }", "a.sorted()", "Dictionary(grouping: a, by: b)", "a.first(where: { $0 })", "a.first { $0 }", "a.contains { $0 }",
        ])
        func `state that builds a collection each time it is read is derived`(value: Swift::String) {
            for getter in [value, "get { \(value) }", "_read { yield \(value) }"] {
                #expect(`Feature Tests`.findings(.`derived state`, Self.feature("struct State { var rows: Int { \(getter) } }")).count == 1, "\(getter)")
            }
            #expect(`Feature Tests`.findings(.`derived state`, Self.feature("struct Row { var rows: Int { \(value) } }")).isEmpty)
            #expect(`Feature Tests`.findings(.`derived state`, Self.feature("struct State { var rows = 0 { didSet { \(value) } } }")).isEmpty)
            #expect(`Feature Tests`.findings(.`derived state`, "var rows: Int { \(value) }", file: "Sources/Sweep Feature/Rows.swift").isEmpty)
        }

        @Test(arguments: ["a.first", "a.contains(b)", "a.count", "Dictionary", "filter(a)", "a.max()"])
        func `state that reads one value is not derived`(value: Swift::String) {
            #expect(`Feature Tests`.findings(.`derived state`, Self.feature("struct State { var row: Int { \(value) } }")).isEmpty, "\(value)")
        }

        @Test
        func `state in an extension of State counts, in another extension not`() {
            let sweep = "extension Noticeboard { @Feature struct Sweep {} }\n"
            let rows = "{ var rows: Int { a.sorted() } }"
            #expect(`Feature Tests`.findings(.`derived state`, sweep + "extension Noticeboard.Sweep.State \(rows)").count == 1)
            #expect(`Feature Tests`.findings(.`derived state`, sweep + "extension Noticeboard.Sweep.Estate \(rows)").isEmpty)
            #expect(`Feature Tests`.findings(.`derived state`, "extension State \(rows)", file: "Sources/Sweep Feature/State.swift").count == 1)
        }

        @Test(arguments: [
            ("store.addTask { await load(); store.modify { $0 = 1 } }", 1),
            ("store.addTask(operation: { await load(); self.store.modify { $0 = 1 } })", 1),
            ("store.addTask { await load(); each { store.modify { $0 = 1 } } }", 1),
            ("store.addTask { store.modify { $0 = 1 }; await load() }", 0),
            ("store.addTask { await load(); store.modify(animation: .default) { $0 = 1 } }", 0),
            ("store.addTask { await load(); store.modify(.default) { $0 = 1 } }", 0),
            ("store.addTask { await load(); other.modify { $0 = 1 } }", 0),
            ("store.addTask { await load(); store.change { $0 = 1 } }", 0),
            ("await load(); store.modify { $0 = 1 }", 0),
            ("let work = { await load(); store.modify { $0 = 1 } }", 0),
            ("run { await load(); store.modify { $0 = 1 } }", 0),
        ])
        func `only the store's own modify after an await in its task is late`(body: Swift::String, count: Swift::Int) {
            #expect(`Feature Tests`.findings(.`unlanded modify`, Self.feature("func f() async { \(body) }")).count == count, "\(body)")
        }

        @Test(arguments: [
            ("store.rows", 1), ("store.rows.count", 1), ("store?.rows", 1), ("store.title", 0), ("other.rows", 0), ("make().rows", 0),
            (".rows", 0), ("store", 0),
        ])
        func `a change is watched on what the store holds`(path: Swift::String, count: Swift::Int) {
            let state = "struct State { var title = 0\nvar rows: Int { title } }\n"
            let source = Self.feature(state + "var body: some View { view.onChange(of: \(path)) { } }")
            #expect(`Feature Tests`.findings(.`change of computed`, source).count == count, "\(path)")
            #expect(`Feature Tests`.findings(.`change of computed`, Self.feature(state + "func f() { view.onChange(\(path)) }")).isEmpty)
        }

        @Test
        func `what State computes is known from the whole package, and read from disk once`() throws {
            let view = "@Feature struct Sweep { var body: some View { view.onChange(of: store.rows) { } } }"
            let fixture = try Lint.Source.Fixture(files: [
                "Sources/Noticeboard/State.swift": "extension Noticeboard.State { var rows: Int { 1 } }", "Sources/Noticeboard/Sweep.swift": view,
            ])
            let parsed = fixture.parsed("Sources/Noticeboard/Sweep.swift")
            #expect(Lint.Rule.`change of computed`.observe(parsed, .warning).findings.count == 1)
            Lint.Source.Fixture.remove(fixture.root + "/Sources/Noticeboard/State.swift")
            #expect(Lint.Feature.Computed.cached(root: fixture.root) == ["rows"])
            #expect(Lint.Rule.`change of computed`.observe(parsed, .warning).findings.count == 1)
            #expect(`Feature Tests`.findings(.`change of computed`, view).isEmpty)
            #expect(Lint.Feature.Computed.cached(root: "").isEmpty)
        }

        @Test(arguments: [
            ("let a: ViewStore<Int>", 1), ("let a: ViewStoreOf<Int>", 1), ("let a = ViewStore(store)", 1), ("let a = Reduce { }", 1), ("let a: Store", 0),
        ])
        func `the first version's names count as an expression and as a type`(member: Swift::String, count: Swift::Int) {
            #expect(`Feature Tests`.findings(.`state library`, Self.feature(member)).count == count, "\(member)")
        }

        @Test(arguments: [
            ("let a: UIDevice", 1), ("let a = UIDevice.current", 1), ("let a = userInterfaceIdiom", 1), ("let a = UIScreen.main", 1),
            ("let a = Screen.main", 0), ("let a = UIScreen.screens", 0),
        ])
        func `the device's names count as an expression and as a type`(member: Swift::String, count: Swift::Int) {
            #expect(`Feature Tests`.findings(.`device check`, Self.feature(member)).count == count, "\(member)")
        }

        @Test(arguments: [
            ("Observing(q).animation()", 0), ("Observing(q).sorted().animation()", 0), ("Observing(q).sorted()", 1), ("Observing(q).rows", 1),
            ("view.animation(Observing(q))", 1),
        ])
        func `a query is animated anywhere in its chain`(value: Swift::String, count: Swift::Int) {
            #expect(`Feature Tests`.findings(.`observing animation`, Self.feature("var a = \(value)")).count == count, "\(value)")
        }

        @Test(arguments: [
            ("@MainActor struct T {}", 1), ("@MainActor @Suite(.serialized) final class T {}", 2), ("@MainActor extension T {}", 1),
            ("@Suite(.tags(.a)) struct T {}", 0), ("@Suite struct T {}", 0), ("@MainActor enum T {}", 0),
            ("#if DEBUG\n@MainActor\n#endif\nstruct T {}", 0),
        ])
        func `a feature's suite is found on a struct, a class and an extension`(source: Swift::String, count: Swift::Int) {
            let found = `Feature Tests`.findings(.`feature suite isolation`, source, file: "Tests/Sweep Feature Tests/T.swift")
            #expect(found.count == count, "\(source)")
            #expect(found.allSatisfy { $0.message.contains("`T` carries `") })
        }
    }
#endif
