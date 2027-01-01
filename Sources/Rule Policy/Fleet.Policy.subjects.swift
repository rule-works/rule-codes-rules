#if Command
    internal import Fleet
    internal import Fleet_Policy
    internal import Guidance
    internal import Lint
    internal import Lint_Place
    internal import Lint_Rule_Definitions
    internal import Rule_Definitions
    internal import Tagged

    extension Fleet.Policy {
        static var subjects: [Subject: Swift.Set<Lint.Rule.ID>] {
            let stated: [Subject: [Lint.Definition]] = [
                .compound: [.`compound identifier`],
                .dependency: [.`unimported product`],
                .emptiness: [.`empty target`],
                .existential: [.`existential parameter`],
                .file: [.`bare file name`, .`extension file naming`, .`file name nested path`, .`test file suffix`],
                .foundation: [.`foundation import`],
                .framework: [.`platform framework import`],
                .lock: [.`legacy lock`],
                .mutex: [.`nonstandard lock`],
                .raw: [.`raw concept`],
                .sleep: [.`task sleep`],
                .type: [.`architecture foundation type`],
                .xctest: [.`xctest import`],
            ]
            return stated.mapValues { rules in Swift.Set(rules.map { Lint.Rule.ID($0.rule.id) }) }
        }
    }
#endif
