#if Command
    public import Lint_Place
    internal import Rule

    extension Lint.Definition {
        public static var `tag suffix`: Self {
            Self(
                Rule(
                    "tag suffix",
                    statement: "phantom-type tags MUST use the concept name directly (`enum Cardinal {}`, `struct Millimeter {}`), "
                        + "never a `Tag` suffix.",
                    reason: nil,
                    basis: .judgement("API-NAME-010"),
                    fix: nil,
                    check: .detector(
                        sees: "a struct without stored instance properties, or an enum without cases, whose name ends in `Tag`; a type named "
                            + "`Tag`, one that carries `@Interface` and one that declares a nested protocol are passed over",
                        repair: .cheap
                    )
                ),
                applies: .always,
                examples: [
                    .breach(
                        "phantom type",
                        at: "Sources/Naming Core/PhantomTag.swift",
                        "struct CardinalTag {}"
                    ),
                    .passes(
                        "concept name",
                        at: "Sources/Naming Core/ConceptName.swift",
                        "struct Cardinal {}"
                    ),
                    .passes(
                        "data type",
                        at: "Sources/Naming Core/DataType.swift",
                        "struct XMLTag { let name: String }"
                    ),
                ]
            )
        }
    }
#endif
