#if Command
    public import Lint_Place

    extension Guidance.Condition<Lint.Place> {
        public static var consumer: Self {
            .holds(
                Guidance.Fact(
                    "in a product, an instance or a host",
                    test: Predicate { place in place.repository.map { ["product", "instance", "host"].contains($0.kind) } == true }
                )
            )
        }
    }
#endif
