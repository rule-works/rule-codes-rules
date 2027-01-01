#if Command
    public import Lint_Place
    internal import Rule

    extension Lint.Definition {
        public static var `raw html tag element`: Self {
            Self(
                Rule(
                    "raw html tag element",
                    statement: "A tag that `HTML` has a typed element for is written with that element, not `HTML.Tag.Element`.",
                    reason: nil,
                    basis: .judgement(nil),
                    fix: nil,
                    cases: [
                        .init("typed element", "use the typed `HTML.‹tag›` element instead of `HTML.Tag.Element(tag: \"‹tag›\")`.")
                    ],
                    check: .detector(sees: "an `HTML.Tag.Element(tag:)` call whose literal tag has a typed element", repair: .cheap)
                ),
                applies: .always,
                examples: [
                    .breach(
                        "input",
                        at: "Sources/Product HTML/Page.swift",
                        #"let x = HTML.Tag.Element<Never>(tag: "input")"#
                    ),
                    .breach(
                        "form",
                        at: "Sources/Product HTML/Page.swift",
                        #"let x = HTML.Tag.Element(tag: "form") { "ok" }"#
                    ),
                    .passes(
                        "custom element",
                        at: "Sources/Product HTML/Page.swift",
                        #"let x = HTML.Tag.Element(tag: "my-widget") { "ok" }"#
                    ),
                    .passes(
                        "typed",
                        at: "Sources/Product HTML/Page.swift",
                        #"let x = HTML.input.hidden(name: "class", value: .init("atom"))"#
                    ),
                ]
            )
        }
    }
#endif
