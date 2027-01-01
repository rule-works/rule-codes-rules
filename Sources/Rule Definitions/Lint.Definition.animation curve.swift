#if Command
    public import Lint_Place
    internal import Rule

    extension Lint.Definition {
        public static var `animation curve`: Self {
            Self(
                Rule(
                    "animation curve",
                    statement: "An app animates with the system's default animation: `withAnimation`, `Binding.animation` and "
                        + "`Observing(…).animation` take no curve.",
                    reason: nil,
                    basis: .judgement("A4"),
                    fix: "drop the argument.",
                    check: .detector(
                        sees: "an argument other than the default animation given to `withAnimation` or `.animation` in views",
                        repair: .cheap
                    )
                ),
                applies: .always,
                examples: [
                    .breach(
                        "chosen curves",
                        at: "Controls/AnimationCurve.swift",
                        count: 2,
                        """
                        struct Detail: View {
                          var body: some View {
                            Toggle("On", isOn: $store.isOn.animation(.spring))
                              .onTapGesture { withAnimation(.easeInOut) { store.send(.tapped) } }
                          }
                        }
                        """
                    ),
                    .passes(
                        "the default",
                        at: "Controls/AnimationCurveDefault.swift",
                        """
                        struct Detail: View {
                          var body: some View {
                            Toggle("On", isOn: $store.isOn.animation())
                              .onTapGesture { withAnimation { store.send(.tapped) } }
                          }
                        }
                        """
                    ),
                ]
            )
        }
    }
#endif
