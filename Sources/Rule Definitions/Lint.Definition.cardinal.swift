#if Command
    public import Lint_Place

    extension Lint.Definition {
        public static var cardinal: [Self] {
            [
                .`count minus one`,
                .`zero or one literal`,
            ]
        }
    }
#endif
