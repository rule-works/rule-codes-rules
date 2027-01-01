#if Command
    public import Lint_Place

    extension Lint.Definition {
        public static var adapter: [Self] {
            [
                .`framework import`,
                .`owned api`,
            ]
        }
    }
#endif
