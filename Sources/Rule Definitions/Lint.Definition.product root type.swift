#if Command
    public import Lint_Place
    internal import Rule

    extension Lint.Definition {
        public static var `product root type`: Self {
            Self(
                Rule(
                    "product root type",
                    statement: "Product types nest under the product's root enum.",
                    reason: nil,
                    basis: .judgement("G3"),
                    fix: nil,
                    check: .detector(
                        sees: "a top-level public or package struct, enum, class, actor or protocol in a target under `Sources`; a "
                            + "type named for the target's leading words, macro, plugin and Test Support targets and tests are "
                            + "passed over",
                        repair: .cheap
                    )
                ),
                applies: .always,
                examples: [
                    .breach(
                        "bare top level struct",
                        at: "Sources/The Kite/Flame.swift",
                        "public struct Flame {}"
                    ),
                    .breach(
                        "package bare enum",
                        at: "Sources/The Kite Stills/Scenes.swift",
                        "package enum Scenes {}"
                    ),
                    .passes(
                        "product namespace allowed",
                        at: "Sources/The Kite/The_Kite.swift",
                        "public enum The_Kite {}"
                    ),
                    .passes(
                        "target namespace allowed for schema",
                        at: "Sources/Acme Books Schema/Acme_Books_Schema.swift",
                        "public enum Acme_Books_Schema {}"
                    ),
                    .passes(
                        "nested extension allowed",
                        at: "Sources/The Kite/The_Kite.Flame.swift",
                        "extension The_Kite {\n    public struct Flame {}\n}"
                    ),
                    .passes(
                        "internal type allowed",
                        at: "Sources/The Kite/Helper.swift",
                        "struct Helper {}"
                    ),
                    .passes(
                        "tests exempt",
                        at: "Tests/The Kite Tests/Fixture.swift",
                        "public struct Fixture {}"
                    ),
                    .passes(
                        "test support exempt",
                        at: "Sources/The Kite Test Support/Fixture.swift",
                        "public struct Fixture {}"
                    ),
                ]
            )
        }
    }
#endif
