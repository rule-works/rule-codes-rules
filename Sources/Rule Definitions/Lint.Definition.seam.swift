#if Command
    public import Lint_Place

    extension Lint.Definition {
        public static var seam: [Self] {
            [
                .`core seam`,
                .`sql seam`,
                .`presentation seam`,
                .`server seam`,
                .`store connection seam`,
                .`target role`,
                .`host boundary`,
                .`product edge`,
                .`intents store`,
                .`leaf root`,
                .`dependencies import`,
                .`host repository`,
                .`instance dependency`,
            ]
        }
    }
#endif
