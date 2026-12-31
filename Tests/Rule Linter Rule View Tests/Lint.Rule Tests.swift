#if Command
    import Lint
    import Lint_Place
    import Lint_Rule_Test_Support
    import SwiftParser
    import SwiftSyntax
    import Testing

    @testable import Rule_Linter_Rule_View

    @Suite
    struct `Lint.Rule Tests` {
        static let rules: [Lint.Rule] = [
            .`with animation`, .`animation modifier`, .`state identity`, .`view state`, .`view logic`, .`unanimated send`, .`unanimated binding`, .`collection reread`,
            .`toolbar identity`, .`toolbar hidden`, .`toolbar condition`, .`toolbar item style`, .`toolbar symbol`, .`animation curve`, .`view border`, .`row identity`,
        ]

        static func messages(_ rule: Lint.Rule, _ source: Swift::String) -> [Swift::String] {
            rule.observe(Lint.Source.parsed(from: source, file: "Sources/Kit SwiftUI/Screen.swift"), .warning).findings.map(\.message)
        }

        static func count(_ rule: Lint.Rule, _ body: Swift::String, members: Swift::String = "") -> Swift::Int {
            messages(rule, "struct Screen: View {\n  let store: StoreOf<Feature>\n  \(members)\n  var body: some View {\n    \(body)\n  }\n}").count
        }

        static func expression(_ text: Swift::String) -> ExprSyntax {
            var parser = Parser(text)
            return ExprSyntax.parse(from: &parser)
        }

        @Test(arguments: rules)
        func `each control yields its finding count`(rule: Lint.Rule) {
            #expect(!rule.outcomes().isEmpty)
            for outcome in rule.outcomes() { #expect(outcome.holds, "\(outcome)") }
        }

        @Test(arguments: [
            ("SwiftUI.withAnimation(.spring) { store.send(.a) }", 1), ("withAnimation(.default) { store.send(.a) }", 0), ("withAnimation { store.send(.a) }", 0),
            ("withAnimation({ store.send(.a) })", 0),
            ("Text(\"\").animation(.spring)", 0), ("$store.text.animation(.spring)", 1), ("$store.text.animation(.default)", 0), ("$store.text.animation()", 0),
            ("Observing(a) { }.animation(.spring)", 1), ("Observing(a) { }.animation(Animation.default)", 0), ("other(a).animation(.spring)", 0),
        ])
        func `a curve of its own is found where an action is animated`(body: Swift::String, count: Swift::Int) {
            #expect(Self.count(.`animation curve`, body) == count, "\(body)")
        }

        @Test(arguments: [
            ("Text(\"\").border(.red)", 1), ("Circle().stroke()", 1), ("Text(\"\").padding()", 0),
        ])
        func `a drawn border is found`(body: Swift::String, count: Swift::Int) {
            #expect(Self.count(.`view border`, body) == count, "\(body)")
        }

        @Test(arguments: [
            ("ForEach(a, id: \\.self) { b in }", 1), ("ForEach(a, id: \\.id) { b in }", 0), ("ForEach(a) { b in Text(\"\").tag(b) }", 1), ("ForEach(a) { b in Text(\"\").tag(b.id) }", 0),
            ("ForEach(a) { b in Text(\"\").tag(id) }", 0), ("ForEach(a) { b in Text(\"\").tag() }", 0), ("Text(\"\").tag(b)", 0), ("ForEach(a) { b in let c = Text(\"\").tag(b) }", 1),
            ("ForEach(a) { b in func c() { Text(\"\").tag(b) } }", 0),
        ])
        func `a row is known by its own identity`(body: Swift::String, count: Swift::Int) {
            #expect(Self.count(.`row identity`, body) == count, "\(body)")
        }

        @Test(arguments: [
            ("EmptyView()", 1), ("Label(\"\", systemImage: \"plus\")", 1), ("Text(\"\")", 1), ("Button(\"\") { }", 1), ("Button(\"a\") { }", 0), ("Button(role: .cancel) { }", 0), ("Text(a)", 0),
            ("Other(\"\")", 0),
            ("Text(\"a\").tint(.red)", 1), ("Text(\"a\").bold()", 0),
        ])
        func `an item of a toolbar has content and keeps the system's style`(item: Swift::String, count: Swift::Int) {
            #expect(Self.count(.`toolbar item style`, "List { }.toolbar { \(item) }") == count, "\(item)")
            #expect(Self.count(.`toolbar item style`, item) == 0)
        }

        @Test(arguments: [
            ("if let a = b { Text(\"a\") }", 1), ("if a == nil { Text(\"a\") }", 1), ("if nil != a { Text(\"a\") }", 1), ("if a == b { Text(\"a\") }", 0), ("if a > 1 { Text(\"a\") }", 0),
            ("Button(\"a\") { }.disabled(a == nil)", 0), ("Button(\"a\") { }.other(a == nil)", 1), ("a == nil", 1), ("if a && b == nil { Text(\"a\") }", 1), ("if nil > a { Text(\"a\") }", 0),
        ])
        func `an item that comes and goes is found by its condition`(item: Swift::String, count: Swift::Int) {
            #expect(Self.count(.`toolbar condition`, "List { }.toolbar { \(item) }") == count, "\(item)")
        }

        @Test(arguments: [
            ("Label(\"a\", systemImage: \"plus.circle\")", 1), ("Label(\"a\", systemImage: \"plus.circle.fill\")", 1), ("Label(\"a\", systemImage: \"plus\")", 0),
            ("Label(\"a\", systemImage: name)", 0),
            ("Label(\"a\", systemImage: \"ellipsis\")", 1), ("Menu { Label(\"a\", systemImage: \"ellipsis\") }", 0), ("Label(\"a\", systemImage: \"plus\"); Label(\"b\", systemImage: \"plus\")", 1),
            ("Image(systemName: \"plus\")", 1), ("Label { Text(\"a\") } icon: { Image(systemName: \"plus\") }", 0), ("Other(systemName: \"plus\")", 0), ("Other(name: \"plus.circle\")", 0),
        ])
        func `a symbol of a toolbar is plain, titled and there once`(item: Swift::String, count: Swift::Int) {
            #expect(Self.count(.`toolbar symbol`, "List { }.toolbar { \(item) }") == count, "\(item)")
            #expect(Self.count(.`toolbar symbol`, "List { }.toolbar(content: { \(item) })") == count, "\(item)")
        }

        @Test(arguments: [
            ("List { }.toolbar(id: \"a\") { }", 1), ("List { }.toolbar { }.id(\"a\")", 1), ("List { }.id(\"a\").toolbar { }", 1), ("List { }.id(\"a\").padding()", 0), ("List { }.toolbar { }", 0),
        ])
        func `a toolbar without an identity of its own keeps its items`(body: Swift::String, count: Swift::Int) {
            #expect(Self.count(.`toolbar identity`, body) == count, "\(body)")
        }

        @Test(arguments: [
            ("ToolbarItem { Text(\"a\") } label: { Text(\"b\").hidden() }", 1), ("Other { Text(\"a\").hidden() }", 0), ("Kit.toolbar { Text(\"a\").hidden() }", 1), ("{ Text(\"a\").hidden() }()", 0),
            ("[a] { Text(\"a\").hidden() }", 0), ("List { }.toolbar { let a = Text(\"a\").hidden() }", 1), ("List { }.toolbar { func a() { Text(\"a\").hidden() } }", 0),
        ])
        func `what is hidden in a builder of a toolbar still takes its place`(body: Swift::String, count: Swift::Int) {
            #expect(Self.count(.`toolbar hidden`, body) == count, "\(body)")
        }

        @Test(arguments: [
            ("ForEach(store.rows) { a in Text(store.rows.count) }", 1), ("ForEach(self.store.rows) { a in Text(self.store.rows[0]) }", 1), ("ForEach(rows) { a in Text(rows.count) }", 0),
            ("ForEach(store.rows, content: { a in Text(store.rows.count) })", 1), ("ForEach(store.rows, content: row)", 0), ("ForEach(store.rows) { a in Text(store.other) }", 0),
            ("ForEach(data: store.rows) { a in Text(store.rows.count) }", 0),
        ])
        func `a list is not read again for each of its rows`(body: Swift::String, count: Swift::Int) {
            #expect(Self.count(.`collection reread`, body) == count, "\(body)")
        }

        @Test(arguments: [
            ("store.send(.a)", 1), ("self.store.send(.a)", 1), ("withAnimation { store.send(.a) }", 0), ("other.send(.a)", 0), ("send(.a)", 0), ("Kit.withAnimation { store.send(.a) }", 1),
            ("withAnimation { func a() { store.send(.a) } }", 1),
        ])
        func `an action is sent with an animation`(body: Swift::String, count: Swift::Int) {
            #expect(Self.count(.`unanimated send`, body) == count, "\(body)")
        }

        @Test(arguments: [
            ("Toggle(a, isOn: $store.isOn)", 1), ("Toggle(a, isOn: $store.isOn.animation())", 0), ("Toggle(a, isOn: self.$store.isOn)", 1), ("Toggle(a, isOn: $other.isOn)", 0),
            ("Toggle(a, isOn: other.$store.isOn)", 0),
            ("use($store.rows[0])", 1), ("use($store.rows[0].a)", 1), ("use($store.rows[0]())", 1), ("use($store.scope(a))", 0), ("use($store.scope(a).b)", 0), ("use(!$store.isOn)", 1),
            ("use($store.a!)", 1), ("use($store.a?.b)", 1),
            ("use($store[a].b)", 1), ("use(\"a\".count)", 0), ("use([1].count)", 0),
        ])
        func `a control bound to the store is animated`(body: Swift::String, count: Swift::Int) {
            #expect(Self.count(.`unanimated binding`, body) == count, "\(body)")
        }

        @Test(arguments: [
            ("@Bindable var kit: Kit", 1), ("let kit: StoreOf<Kit>", 1), ("let kit = Store(a)", 1), ("let kit = StoreOf<Kit>(a)", 1), ("let kit = Kit.Store(a)", 0), ("let kit = other", 0),
            ("let kit: Kit", 0), ("let other: StoreOf<Kit>", 0),
        ])
        func `a store is known by its declaration`(member: Swift::String, count: Swift::Int) {
            #expect(Self.count(.`unanimated binding`, "use($kit.isOn)", members: member) == count, "\(member)")
            #expect(Self.count(.`unanimated binding`, "\(member)\n    use($kit.isOn)") == count, "\(member)")
        }

        @Test(arguments: [
            ("Text(a).animation(.spring, body: { a in })", 1), ("Text(a).animation(.spring) { a in }", 1), ("Text(a).animation(.spring, value: b)", 1), ("Text(a).animation(.spring)", 1),
            ("Text(a).animation(.spring, other: b)", 0),
            ("$other.isOn.animation()", 1), ("$store.isOn.animation()", 0), ("self.$other.animation()", 1), ("$other.a!.b[0].animation()", 1), ("$other.a?.b().animation()", 1),
        ])
        func `an animation on a view is found in each form`(body: Swift::String, count: Swift::Int) {
            #expect(Self.count(.`animation modifier`, body) == count, "\(body)")
        }

        @Test(arguments: [
            ("a", false), ("Kit", true), ("Self", true), ("Kit.Part", true), ("kit.Part", false), ("Kit.part", false), ("Kit<Int>", true), ("kit<Int>", false), ("[Int]", false), ("1", false),
            (".Part", false), ("(Int, Int).self", false), ("any Kit", true),
        ])
        func `an expression names a type when each part of it does`(text: Swift::String, names: Swift::Bool) {
            #expect(Lint.SwiftUI.Expression.isTypeReference(Self.expression(text)) == names, "\(text)")
        }

        @Test(arguments: [
            ("\"a\"", true), ("\"a\\(b)\"", false), ("1", true), ("1.5", true), ("true", true), ("nil", true), ("-1", true), ("-1.5", true), ("-a", false), ("!true", false), (".a", true),
            ("Kit.a", true), ("kit.a", false), ("a", false), ("a()", false),
        ])
        func `an identity is stable when nothing in it changes`(text: Swift::String, stable: Swift::Bool) {
            #expect(Lint.SwiftUI.Expression.isStable(Self.expression(text)) == stable, "\(text)")
        }

        @Test(arguments: [
            ("() -> Void", true), ("@escaping () -> Void", true), ("(() -> Void)?", true), ("(() -> Void)!", true), ("(a: Int, b: Int)", false), ("(Int)", false), ("Int", false),
            ("[() -> Void]", false),
        ])
        func `a function is one behind attributes, parentheses and an optional`(text: Swift::String, isFunction: Swift::Bool) {
            var parser = Parser(text)
            #expect(Lint.SwiftUI.Expression.isFunctionType(TypeSyntax.parse(from: &parser)) == isFunction, "\(text)")
        }

        @Test(arguments: [
            ("struct Screen: View { let a: UserDefaults }", 1), ("struct Screen: View { let a = FileManager.default }", 1), ("struct Model { let a: UserDefaults }", 0), ("let a: UserDefaults", 0),
            ("struct Screen: View { protocol P { var a: UserDefaults { get } } }", 0), ("struct Screen: View { struct Model { let a: UserDefaults } }", 0),
            ("struct Screen: UIViewRepresentable, View { let a: UserDefaults }", 0),
            ("extension [Screen] { var a: UserDefaults { b } }", 0),
        ])
        func `a service is found in a view alone`(source: Swift::String, count: Swift::Int) {
            #expect(Self.messages(.`view logic`, source).count == count, "\(source)")
        }

        @Test(arguments: [
            ("extension Screen: View { @State private var a = false }", 1), ("struct Hover: ViewModifier { @State private var a = false }", 0),
            ("struct Hover: ViewModifier { @State private var a: Bool }", 0), ("struct Hover: ViewModifier { @State private var a = 1 }", 1),
            ("struct Other: View { @State private var a = false }", 1), ("struct Hover: ViewModifier { @State var a = false }", 1),
            ("struct Hover: ViewModifier { @State private var a = false; @State private var b = false }", 2),
            ("@Observable class Kit {}\nstruct Screen: View { let a: Kit? }", 1), ("@Observable class Kit {}\nstruct Screen: View { let a = Kit() }", 1),
            ("struct Screen: View { let a: () -> Void { didSet { } } }", 1),
            ("struct Screen: View { var a: () -> Void { b } }", 0), ("struct Screen: View { var a: () -> Void { get { b } } }", 0), ("struct Screen: View { static let a: () -> Void = b }", 0),
            ("struct Screen: View {\n#if A\n@State\n#endif\nvar a = 1 }", 0),
        ])
        func `a view holds no state but the hover's one flag`(source: Swift::String, count: Swift::Int) {
            #expect(Self.messages(.`view state`, source).count == count, "\(source)")
        }
    }
#endif
