#if Command
    import Lint_Place
    import Rule_Definitions
    import Testing

    @Suite struct `Lint.Definition Tests` {
        typealias Definition = Lint.Definition

        static func shown(_ rule: Definition, _ name: Swift::String) -> Definition.Example.Outcome? { rule.examples.first { $0.name == name }?.outcome }

        @Test(arguments: [
            (Definition.`agpl license`, Definition.`agpl license in private repository`), (.`commercial license`, .`commercial license in private repository`),
            (.`foreign package`, .`foreign package outside the organization`),
        ])
        func `a rule for what is published is outside every other repository`(published: Definition, other: Definition) {
            #expect(other.rule.id == published.rule.id)
            #expect(other.rule.statement == published.rule.statement)
            #expect(other.examples.map(\.outcome) == [.outside])
            #expect(published.examples.contains { $0.outcome == .breach(1) })
        }

        @Test func `beside the sweep only a leaf needs a readme`() {
            let (own, swept) = (Definition.`package readme`, Definition.`package readme beside the sweep`)
            #expect(own.rule.id == swept.rule.id)
            #expect(own.rule.statement == swept.rule.statement)
            #expect(Self.shown(own, "missing in the root and a leaf") == .breach(2))
            #expect(Self.shown(swept, "none in the root, which the sweep writes") == .passes)
            #expect(Self.shown(swept, "missing in a leaf") == .breach(1))
        }

        @Test func `the settings of a fork stand apart from those of its original, and those of any other package are the last`() {
            let (own, fork) = (Definition.`canonical settings tail`, Definition.`canonical settings tail in fork`)
            #expect(own.rule.id == fork.rule.id)
            #expect(own.examples.map(\.name) != fork.examples.map(\.name))
            #expect(Self.shown(own, "canonical") == .passes)
            #expect(Self.shown(own, "in fork own loop") == nil)
            #expect(Self.shown(fork, "in fork own loop") == .passes)
            #expect(Self.shown(fork, "in fork upstream loop over libraries") == .breach(1))
            #expect(fork.examples.first?.source.contains(".macro, .test]") == true)
            #expect(own.examples.first?.source.contains(".macro]") == true)
        }

        @Test func `a comment is told apart in a fork, and file names are not judged by the rule on directories`() {
            #expect(Definition.`comment in source in fork`.rule.id == Definition.`comment in source`.rule.id)
            #expect(Definition.`comment in source in fork`.examples != Definition.`comment in source`.examples)
            let (files, folders) = (Definition.`path name grammar`, Definition.`path name grammar of directories`)
            #expect(files.examples.map(\.name) == folders.examples.map(\.name))
            let judged = zip(files.examples, folders.examples).filter { $0.outcome != $1.outcome }
            #expect(!judged.isEmpty)
            #expect(judged.allSatisfy { $0.outcome == .breach(1) && $1.outcome == .passes })
        }

        @Test func `a standards package may write its document's words, and is named for a document`() {
            #expect(Self.shown(.`fleet word`, "replaced words") == .breach(5))
            #expect(Self.shown(.`fleet word of a standards package`, "replaced words") == .breach(3))
            #expect(Self.shown(.`fleet word`, "a standard's own value names") == nil)
            #expect(Self.shown(.`fleet word of a standards package`, "a standard's own value names") == .passes)
            let names: [Definition] = [.`repository name`, .`repository name of a standards package`, .`repository name of a product`]
            #expect(names.map { Self.shown($0, "plural") } == [.breach(1), .passes, .passes])
            #expect(names.map { Self.shown($0, "plural and a language") } == [.breach(2), .breach(2), .breach(1)])
            #expect(names.map { Self.shown($0, "a company's name alone") } == [.breach(1), .breach(1), .breach(1)])
            #expect(names.map { Self.shown($0, "a publisher's namespace") } == [.passes, .passes, .passes])
            #expect(Self.shown(.`repository name of a standards package`, "a standards body") == .passes)
            #expect(Self.shown(.`repository name of a product`, "a standards body") == nil)
        }

        @Test func `the owner of a path is written as Swift can read it`() {
            func example(_ owner: Swift::String, layered: Swift::Bool = true, zebra: Swift::Bool = false) -> Definition {
                .`claimed path owner`(package: "swift-kit", owner: owner, target: "Kit", layered: layered, zebra: zebra)
            }
            for (owner, written) in [
                ("Kit", "Kit"), ("_Kit1", "_Kit1"), ("3D Kit", "`3D Kit`"), ("Kit-A", "`Kit-A`"), ("Self", "`Self`"), ("Any", "`Any`"), ("", "``"),
            ] {
                #expect(example(owner).examples.first { $0.name == "owns its path" }?.source == "public enum \(written) {}\npublic enum Zebra {}", "\(owner)")
            }
            #expect(Self.shown(example("Kit"), "none at the claimed path") == .breach(1))
            #expect(Self.shown(example("Kit", zebra: true), "none at the claimed path") == .passes)
            #expect(example("Kit", layered: false).examples.map(\.outcome) == [.outside])
        }

        @Test func `a fork declares the default traits of its original and no other`() {
            func sources(_ upstream: Swift::Set<Swift::String>) -> [Swift::String] { Definition.`default trait`(upstream: upstream).examples.map(\.source) }
            #expect(
                sources([]) == [
                    #"let package = Package(name: "Fixture", traits: [.default(enabledTraits: [])])"#,
                    #"let package = Package(name: "Fixture", traits: [.trait(name: "Beyond Upstream"), .default(enabledTraits: ["Beyond Upstream"])])"#,
                ]
            )
            #expect(
                sources(["B", "A"]) == [
                    #"let package = Package(name: "Fixture", traits: [.trait(name: "A"), .trait(name: "B"), .default(enabledTraits: ["A", "B"])])"#,
                    #"let package = Package(name: "Fixture", traits: [.trait(name: "A"), .trait(name: "B"), .trait(name: "Beyond Upstream"), .default(enabledTraits: ["A", "B", "Beyond Upstream"])])"#,
                ]
            )
        }

        @Test func `a package that owns the formatter may put a type beneath it`() {
            func inverted(_ ownsFormatter: Swift::Bool) -> Definition.Example.Outcome? {
                Self.shown(.`capability before noun`(package: "swift-kit", ownsFormatter: ownsFormatter), "inverted extension")
            }
            #expect(inverted(false) == .breach(1))
            #expect(inverted(true) == .passes)
        }

        @Test func `the types of Foundation are told apart where a framework needs them`() {
            func names(_ interfaces: Swift::Set<Swift::String>, _ delegates: Swift::Bool) -> [Swift::String] {
                Definition.`architecture foundation type`(interfaces: interfaces, delegates: delegates).examples.map(\.name).suffix(4).filter { $0.contains("interface") || $0.contains("delegate") }
            }
            let interface = ["interface class in an interface file", "qualified use in an interface file"]
            #expect(names([], false) == ["private NSObject delegate"])
            #expect(names([], true) == ["private NSObject delegate", "foundation inside a required delegate"])
            #expect(names(["AppKit", "UIKit"], false) == interface + ["private NSObject delegate"])
            #expect(names(["UIKit", "AppKit"], true) == interface + ["private NSObject delegate", "foundation inside a required delegate"])
            let rule = Definition.`architecture foundation type`(interfaces: ["UIKit", "AppKit"], delegates: true)
            #expect(rule.examples.first { $0.name == interface.first }?.source.hasPrefix("import AppKit\n") == true)
            #expect(Self.shown(rule, "private NSObject delegate") == .passes)
            #expect(Self.shown(.`architecture foundation type`, "private NSObject delegate") == .breach(1))
        }

        @Test func `only a fork may silence the rule on XCTest in SwiftLint`() {
            #expect(Self.shown(.`xctest import`, "SwiftLint disable") == .breach(1))
            #expect(Self.shown(.`xctest import in fork`, "SwiftLint disable") == nil)
            #expect(Self.shown(.`xctest import in fork`, "XCTest") == .breach(1))
        }

        @Test func `a platform package may name a platform`() {
            #expect(Definition.`platform namespace`(platform: true).examples.map(\.outcome) == [.outside, .outside])
            #expect(Self.shown(.`platform namespace`, "in a call") == .breach(1))
        }
    }
#endif
