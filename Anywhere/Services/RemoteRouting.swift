import CryptoKit
import Foundation
import AnywhereData

@MainActor
struct RemoteRouting {
    private struct Target: Encodable {
        let id: UUID
        let name: String

        init(_ item: PickerItem) {
            id = item.id
            name = item.name
        }
    }

    private struct Section: Encodable {
        let kind: String
        let name: String?
        let items: [Target]

        init(_ kind: String, name: String? = nil, items: [PickerItem]) {
            self.kind = kind
            self.name = name
            self.items = items.map(Target.init)
        }
    }

    private struct Rule: Encodable {
        let id: String
        let name: String
        let policy: String
        let custom: Bool
    }

    private struct Snapshot: Encodable {
        let rules: [Rule]
        let sections: [Section]
    }

    private let store: RoutingRuleSetStore
    private let catalog: AssignmentCatalog

    init(container: AppContainer) {
        store = container.routingRuleSetStore
        catalog = AssignmentCatalog(
            configurationStore: container.configurationStore,
            chainStore: container.chainStore,
            groupStore: container.groupStore,
            subscriptionStore: container.subscriptionStore
        )
    }

    private var sections: [Section] {
        var sections = [
            Section("servers", items: catalog.ungroupedProxyItems),
            Section("chains", items: catalog.chainItems)
        ]
        for group in catalog.groupMenus {
            sections.append(Section("group", name: group.name, items: group.items))
        }
        for subscription in catalog.subscriptionMenus {
            sections.append(Section("subscription", name: subscription.name, items: subscription.items))
        }
        return sections.filter { !$0.items.isEmpty }
    }

    private func revision(_ rule: RoutingRuleSet) -> String {
        let fields = [rule.id, rule.name, rule.assignedConfigurationId ?? ""]
        let data = Data(fields.map { "\($0.utf8.count):\($0)" }.joined().utf8)
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    private func summary(_ rule: RoutingRuleSet) -> Rule {
        let assignment = rule.assignedConfigurationId ?? "default"
        let policy = UUID(uuidString: assignment)?.uuidString ?? assignment.lowercased()
        return Rule(id: revision(rule), name: rule.name, policy: policy, custom: rule.isCustom)
    }

    func snapshot() throws -> Data {
        let rules = store.builtInServiceRuleSets.map { summary($0) }
        return try JSONEncoder().encode(Snapshot(rules: rules, sections: sections))
    }

    func assign(id: String, policy: String, using operations: RoutingRuleSetOperations) throws -> Data? {
        guard id.utf8.count == 64,
              let rule = store.builtInServiceRuleSets.first(where: { revision($0) == id }) else { return nil }
        let assignment: String?
        switch policy {
        case "default": assignment = nil
        case "proxy", "direct", "reject": assignment = policy.uppercased()
        default:
            guard let target = UUID(uuidString: policy), catalog.contains(target) else { return nil }
            assignment = target.uuidString
        }
        if rule.assignedConfigurationId != assignment {
            operations.updateAssignment(rule, configurationId: assignment)
        }
        guard let saved = store.ruleSets.first(where: { $0.id == rule.id }),
              saved.assignedConfigurationId == assignment else { return nil }
        return try JSONEncoder().encode(summary(saved))
    }
}
