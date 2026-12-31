#if Command
    import Lint
    import Lint_Place
    import Rule_Linter_Rule_Product
    import Testing

    extension `Lint.Rule Tests` {
        @Suite
        struct `notification center Tests` {
            @Test
            func `an adapter's observer of an own name and a distributed center are flagged, its system observer is not`() {
                let findings = Lint.Rule.`notification center`.findings(
                    """
                    let token = NotificationCenter.default.addObserver(forName: .surveyChanged, object: nil, queue: .main) { _ in }
                    let power = NotificationCenter.default.addObserver(
                        forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: nil) { _ in }
                    let center = DistributedNotificationCenter.default()
                    """,
                    at: "Sources/Census Power/Power.swift"
                )
                #expect(findings.count == 2)
            }

            @Test
            func `a feature observing a system notification is flagged`() {
                let findings = Lint.Rule.`notification center`.findings(
                    "let token = NotificationCenter.default.addObserver(forName: .NSProcessInfoPowerStateDidChange, "
                        + "object: nil, queue: nil) { _ in }",
                    at: "Sources/Census Feature/Survey.swift"
                )
                #expect(findings.count == 1)
            }

            @Test
            func `a notification that is posted, observed or named is flagged`() {
                let observation = Lint.Rule.`notification center`.observation(
                    """
                    NotificationCenter.default.post(name: x, object: nil)
                    center.post(name: x)
                    center.post(x)
                    post(name: x)
                    center.addObserver(forName: x, object: nil)
                    center.addObserver(self, selector: s, name: .x)
                    center.addObserver(x)
                    center.notifications(named: x)
                    center.notifications(x)
                    NotificationCenter.default.publisher(for: x)
                    NotificationCenter.default.remove(x)
                    NotificationCenter.default.addObserver(x)
                    let a = Notification.Name("x")
                    extension Notification.Name { static let b = Self("b"), c = Self.init("c"), d: Self = .init("d"), e = f("e") }
                    extension Other { static let b = Self("b") }
                    let g = DistributedNotificationCenter.default()
                    struct H { static let i = Self("i") }
                    """,
                    at: "Sources/Census/A.swift"
                )
                #expect(observation.applicability == .applicable)
                #expect(
                    observation.findings.differing(from: [
                        (1, "`Census` uses `NotificationCenter` to post"),
                        (2, "`Census` uses `NotificationCenter` to post"),
                        (5, "`Census` uses `NotificationCenter` to observe"),
                        (6, "`Census` uses `NotificationCenter` to observe"),
                        (8, "`Census` uses `NotificationCenter` to observe"),
                        (10, "`Census` uses `NotificationCenter` to observe"),
                        (12, "`Census` uses `NotificationCenter` to observe"),
                        (13, "`Census` uses a notification name of its own"),
                        (14, "`Census` uses a notification name of its own"),
                        (14, "`Census` uses a notification name of its own"),
                        (14, "`Census` uses a notification name of its own"),
                        (16, "`Census` uses `DistributedNotificationCenter`"),
                    ]) == []
                )
            }

            @Test
            func `an adapter may observe a notification of the system and no other`() {
                let observation = Lint.Rule.`notification center`.observation(
                    """
                    center.notifications(named: NSWindow.x)
                    center.notifications(named: .NSx)
                    center.notifications(named: Notification.Name.UIx)
                    center.notifications(named: .own)
                    center.addObserver(self, selector: s, name: UIApplication.x)
                    center.addObserver(self, selector: s, name: own)
                    center.addObserver(self, selector: s)
                    NotificationCenter.default.publisher(for: AVx.y)
                    center.post(name: NSx.y)
                    """,
                    at: "Sources/Census AppKit/A.swift"
                )
                #expect(observation.applicability == .applicable)
                #expect(
                    observation.findings.differing(from: [
                        (4, "`Census AppKit` uses `NotificationCenter` to observe"),
                        (6, "`Census AppKit` uses `NotificationCenter` to observe"),
                        (7, "`Census AppKit` uses `NotificationCenter` to observe"),
                        (9, "`Census AppKit` uses `NotificationCenter` to post"),
                    ]) == []
                )
            }

            @Test
            func `a notification in a test is not measured`() {
                let observation = Lint.Rule.`notification center`.observation(
                    """
                    NotificationCenter.default.post(name: x)
                    """,
                    at: "Tests/Census Tests/A.swift"
                )
                #expect(observation.applicability == .inapplicable)
            }
        }
    }
#endif
