#if Command
    import Lint
    import Lint_Place
    import Lint_Rule
    import Linter_Product_Rules
    import Linter_Rule_Rules
    import Testing

    private let takenRuleIDs: Swift::Set<Swift::String> = [
        "callback result over throws thunk",
        "closure typed throws annotation",
        "configuration before content",
        "counter loop iteration",
        "detached task",
        "discarded task",
        "do throws for typed catch",
        "do throws for typed catch with throw",
        "existential parameter",
        "fatal error outside tests",
        "field copies",
        "for loop in result builder",
        "hoisted error in public throws",
        "intermediate binding then return",
        "isolation assumption",
        "legacy lock",
        "lifecycle order",
        "lock value escape",
        "nonisolated unsafe without invariant",
        "nonstandard lock",
        "pointer advanced by",
        "result wrapper for rethrows shim",
        "retained self in task loop",
        "scan in loop",
        "standard sequence forEach",
        "state split across await",
        "statement where expression fits",
        "string utf8 scanning",
        "try optional",
        "unchecked sendable revalidation anchor",
        "unchecked sendable without reason",
        "unchecked try outside tests",
        "unconditional unchecked sendable",
        "unknown default",
        "unlabeled lifecycle closure",
        "unmarked secret",
        "unsafe assignment granularity",
        "unsafe pointer in public signature",
        "unsafe storage visibility",
        "untyped throws",
    ]

    extension Lint.Rule.Bundle.Test {
        @Suite
        struct `rules of lint Tests` {
            @Test
            func `the product bundle lists every rule it took from lint, by the same id`() {
                let listed = Swift::Set(Lint.Rule.Bundle.product.map(\.rule.id.underlying))
                #expect(takenRuleIDs.subtracting(listed).isEmpty)
            }
        }
    }
#endif
