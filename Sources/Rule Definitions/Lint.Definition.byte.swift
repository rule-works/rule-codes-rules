#if Command
    public import Lint_Place

    extension Lint.Definition {
        public static var byte: [Self] {
            [
                .`binary serializable rawvalue uint8`,
                .`byte conforms to arithmetic protocol`,
                .`raw octet`,
                .`uint8 ascii extension`,
                .`uint8 conforms to byte protocol`,
                .`uint8 forwarder missing disfavored`,
            ]
        }
    }
#endif
