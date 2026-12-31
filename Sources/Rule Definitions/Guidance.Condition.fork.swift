#if Command
    public import Lint_Place

    extension Guidance.Condition<Lint.Place> {
        public static var fork: Self {
            .holds(Guidance.Fact("in a fork", test: Predicate { $0.repository?.kind == "fork" }))
        }
    }
#endif
