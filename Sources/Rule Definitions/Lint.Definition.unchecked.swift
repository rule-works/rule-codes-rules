#if Command
    public import Lint_Place

    extension Lint.Definition {
        public static var unchecked: [Self] {
            [
                .`unchecked call site`
            ]
        }
    }
#endif
