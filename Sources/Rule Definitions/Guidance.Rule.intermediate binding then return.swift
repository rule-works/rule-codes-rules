#if Command
    public import Lint_Place

    extension Guidance.Rule<Lint.Place> {
        public static var `intermediate binding then return`: Self {
            Self(
                "intermediate binding then return",
                statement: "`let <name> = <expr>; return <name>` adds mechanism.",
                reason: "Return the expression directly: `return <expr>`. The binding is justified only when the name "
                    + "communicates domain knowledge the expression doesn't, or when the value is consumed more than once "
                    + "— neither applies here. (An explicitly-typed binding, `let <name>: T = <expr>`, is exempt — the "
                    + "annotation itself is a domain/intent signal. So is a binding with a modifier or an attribute, such as "
                    + "`nonisolated(unsafe)`: the expression alone would lose what it says.)",
                basis: .judgement("IMPL-EXPR-001"),
                fix: nil,
                applies: .always,
                check: .detector(
                    sees: "a `let` without a written type, modifier or attribute that the next statement returns by name",
                    repair: .cheap
                ),
                examples: [
                    .breach(
                        "redundant",
                        at: "Sources/Idiom Core/IntermediateReturn.swift",
                        "func value() -> Int { let result = compute(); return result }"
                    ),
                    .passes(
                        "annotated",
                        at: "Sources/Idiom Core/AnnotatedReturn.swift",
                        "func value() -> Int { let result: Int = compute(); return result }"
                    ),
                    .passes(
                        "modified",
                        at: "Sources/Idiom Core/ModifiedReturn.swift",
                        "func value() -> sending Box { nonisolated(unsafe) let result = compute(); return result }"
                    ),
                    .passes(
                        "direct",
                        at: "Sources/Idiom Core/DirectReturn.swift",
                        "func value() -> Int { return compute() }"
                    ),
                ]
            )
        }
    }
#endif
