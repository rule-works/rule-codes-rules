#if Command
    internal import Fleet_Policy
    public import Lint_Place
    internal import Fleet

    extension Guidance.Condition<Lint.Place> {
        public static var standard: Self {
            .holds(
                Guidance.Fact(
                    "in a standard whose place in the fleet is known",
                    test: Predicate { $0.repository?.kind == "standard" && $0.repository?.namespaces != nil }
                )
            )
        }

        public static var titleTarget: Self {
            .holds(
                Guidance.Fact(
                    "in the target that has the name of its repository",
                    test: Predicate { place in place.repository.map { $0.words == targetWords(of: place) } == true }
                )
            )
        }

        fileprivate static func targetWords(of place: Lint.Place) -> [Swift::String]? {
            place.target?.split { $0 == " " || $0 == "-" }.map { $0.lowercased() }
        }
    }
#endif
