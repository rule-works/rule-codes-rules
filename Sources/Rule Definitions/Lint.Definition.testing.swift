#if Command
    public import Lint_Place

    extension Lint.Definition {
        public static var testing: [Self] {
            [
                .`unchecked test`,
                .`untimed test`,
                .`test file suffix`,
                .`test function naming`,
                .`performance suite serialized`,
                .`test display name string`,
                .`suite per file`,
                .`test file source`,
                .`testable import`,
                .`unfailing test`,
                .`unimplemented by hand`,
                .`test run trait`,
                .`real clock`,
                .`recorded reference`,
                .`partial rendering`,
                .`benchmark timed required`,
            ]
        }
    }
#endif
