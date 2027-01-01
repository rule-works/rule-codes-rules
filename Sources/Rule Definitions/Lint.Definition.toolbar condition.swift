#if Command
    public import Lint_Place
    internal import Rule

    extension Lint.Definition {
        public static var `toolbar condition`: Self {
            Self(
                Rule(
                    "toolbar condition",
                    statement: "A toolbar builder includes or omits an item on a flag of the state's mode, such as selecting or searching, never on an "
                        + "optional it unwraps or compares with `nil`.",
                    reason: nil,
                    basis: .judgement("T2"),
                    fix: "for a mode, use a flag of the state, such as `isSelecting`; for a selection, always declare the item and disable it while nothing is "
                        + "picked.",
                    check: .detector(
                        sees: "conditions in a view's `.toolbar` closure that unwrap an optional or compare with `nil`",
                        repair: .cheap
                    )
                ),
                applies: .always,
                examples: [
                    .breach(
                        "optional and nil",
                        at: "Controls/ToolbarCondition.swift",
                        count: 2,
                        """
                        struct Detail: View {
                          var body: some View {
                            List { }.toolbar {
                              if let note = store.note { ToolbarItem { Button("Share") { } } }
                              if store.draft != nil { ToolbarItem { Button("Send") { } } }
                            }
                          }
                        }
                        """
                    ),
                    .passes(
                        "a flag of a mode, and an item that a selection disables",
                        at: "Controls/ToolbarConditionFlag.swift",
                        """
                        struct Detail: View {
                          var body: some View {
                            List { }.toolbar {
                              if store.isSelecting { ToolbarItem { Button("Done") { } } }
                              ToolbarItem { Button("Share") { }.disabled(store.note == nil) }
                            }
                          }
                        }
                        """
                    ),
                ]
            )
        }
    }
#endif
