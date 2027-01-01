#if Command
    public import Lint_Place

    extension Lint.Definition {
        public static var framework: [Self] {
            [
                .`suite categories`,
                .`xcuitest reference`,
                .`xctest case`,
                .`xctest import`,
            ]
        }
    }
#endif
