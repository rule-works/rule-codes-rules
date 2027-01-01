#if Command
    public import Lint_Place
    internal import Rule

    extension Lint.Definition {
        public static var `view border`: Self {
            Self(
                Rule(
                    "view border",
                    statement: "A view draws no line around its content: the system's containers set things apart.",
                    reason: nil,
                    basis: .judgement("D10"),
                    fix: "a `List`, a `Form` or a `GroupBox` in place of `.border` and `.stroke`.",
                    check: .detector(
                        sees: "`.border` and `.stroke` calls in views",
                        repair: .cheap
                    )
                ),
                applies: .always,
                examples: [
                    .breach(
                        "border and stroke",
                        at: "Controls/ViewBorder.swift",
                        count: 2,
                        """
                        struct Card: View {
                          var body: some View {
                            Text("A").border(.gray)
                            RoundedRectangle(cornerRadius: 8).stroke(.gray)
                          }
                        }
                        """
                    ),
                    .passes(
                        "a grouped list",
                        at: "Controls/ViewBorderNone.swift",
                        "struct Card: View {\n  var body: some View { List { Text(\"A\") }.listStyle(.insetGrouped) }\n}"
                    ),
                ]
            )
        }
    }
#endif
