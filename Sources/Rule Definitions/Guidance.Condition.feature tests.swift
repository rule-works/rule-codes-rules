#if Command
    public import Lint_Place

    extension Guidance.Condition<Lint.Place> {
        public static var `feature tests`: Self {
            .holds(
                Guidance.Fact(
                    "in a Feature test target",
                    test: Predicate { place in
                        let components = place.path.portable.split(separator: "/").filter { $0 != "." }
                        return components.count >= 3 && components.first == "Tests" && components.dropFirst().first?.hasSuffix(" Feature Tests") == true
                    }
                )
            )
        }
    }
#endif
