//
//  RoutingDraft.swift
//  Anywhere
//
//  Created by NodePassProject on 11/14/26.
//

import Foundation
import AnywhereCore
import AnywhereData

struct RoutingRuleDraft: Identifiable, Equatable {
    let id = UUID()
    var type: RoutingRuleType
    var value: String
}

struct RoutingRuleSetDraft: Identifiable, Equatable {
    var ruleSet: CustomRoutingRuleSet
    var ruleDrafts: [RoutingRuleDraft]

    var id: UUID { ruleSet.id }
    var isSubscribed: Bool { ruleSet.subscriptionURL != nil }

    init(_ ruleSet: CustomRoutingRuleSet) {
        self.ruleSet = ruleSet
        ruleDrafts = Self.drafts(for: ruleSet.rules)
    }

    var rules: [RoutingRule] {
        Self.rules(for: ruleDrafts)
    }

    func name(fallback: String) -> String {
        let name = ruleSet.name.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? fallback : name
    }

    static func drafts(for rules: [RoutingRule]) -> [RoutingRuleDraft] {
        rules.map { RoutingRuleDraft(type: $0.type, value: $0.value) }
    }

    static func rules(for drafts: [RoutingRuleDraft]) -> [RoutingRule] {
        drafts.compactMap { draft in
            let value = draft.value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !value.isEmpty else { return nil }
            return RoutingRule(type: draft.type, value: draft.type.normalized(value))
        }
    }
}

struct RoutingDraft: Equatable {
    static let adBlockRuleSetId = "ADBlock"

    var isGlobalMode = false
    var bypassCountryCode = ""
    var assignments: [String: String] = [:]
    var ruleSets: [RoutingRuleSetDraft] = []

    init() {}

    init(store: RoutingRuleSetStore) {
        isGlobalMode = AWCore.getProxyMode() == .global
        bypassCountryCode = store.bypassCountryCode
        assignments = Dictionary(uniqueKeysWithValues: store.ruleSets.compactMap { ruleSet in
            ruleSet.assignedConfigurationId.map { (ruleSet.id, $0) }
        })
        ruleSets = store.customRuleSets.map(RoutingRuleSetDraft.init)
    }

    var hasAssignments: Bool {
        assignments.keys.contains { $0 != Self.adBlockRuleSetId }
    }

    mutating func resetAssignments() {
        assignments = assignments.filter { $0.key == Self.adBlockRuleSetId }
    }

    func store(changesFrom initial: RoutingDraft, in store: RoutingRuleSetStore, using operations: RoutingRuleSetOperations) {
        if isGlobalMode != initial.isGlobalMode {
            AWCore.setProxyMode(isGlobalMode ? .global : .rule)
            AWNotificationCenter.post(.tunnelSettings)
        }
        if bypassCountryCode != initial.bypassCountryCode {
            operations.setBypassCountryCode(bypassCountryCode)
        }

        let ids = Set(ruleSets.map(\.id))
        for removed in initial.ruleSets where !ids.contains(removed.id) {
            operations.removeCustomRuleSet(removed.id)
        }
        for draft in ruleSets {
            guard let original = initial.ruleSets.first(where: { $0.id == draft.id }) else {
                var ruleSet = draft.ruleSet
                ruleSet.name = draft.name(fallback: String(localized: "Rule Set"))
                ruleSet.rules = draft.rules
                operations.addCustomRuleSet(ruleSet, initialAssignment: assignments[draft.id.uuidString])
                continue
            }
            guard draft != original else { continue }
            let name = draft.name(fallback: original.ruleSet.name)
            let rules = draft.rules
            let nameChanged = name != original.ruleSet.name
            let rulesChanged = rules != original.ruleSet.rules
            let iconsChanged = draft.ruleSet.iconLight != original.ruleSet.iconLight
                || draft.ruleSet.iconDark != original.ruleSet.iconDark
            guard nameChanged || rulesChanged || iconsChanged else { continue }
            operations.updateCustomRuleSet(
                draft.id,
                name: nameChanged ? name : nil,
                rules: rulesChanged ? rules : nil,
                icons: iconsChanged ? (draft.ruleSet.iconLight, draft.ruleSet.iconDark) : nil
            )
        }

        let stored = store.customRuleSets
        let order = ruleSets.map(\.id).filter { id in stored.contains { $0.id == id } }
        if order != stored.map(\.id).filter(ids.contains) {
            operations.reorderCustomRuleSets(
                order.compactMap { id in stored.first { $0.id == id } } + stored.filter { !ids.contains($0.id) }
            )
        }

        for ruleSet in store.ruleSets where assignments[ruleSet.id] != initial.assignments[ruleSet.id] {
            operations.updateAssignment(ruleSet, configurationId: assignments[ruleSet.id])
        }
    }
}

enum RoutingRuleSetLoader {
    static func fetch(_ url: URL) async throws -> RoutingRuleSetParser.ParseResult {
        let (data, response) = try await URLSession.shared.data(from: url)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw CustomRoutingRuleSetRefreshError.invalidStatusCode(http.statusCode)
        }
        return try parse(data)
    }

    static func parse(_ data: Data) throws -> RoutingRuleSetParser.ParseResult {
        guard let body = String(data: data, encoding: .utf8) else {
            throw CustomRoutingRuleSetRefreshError.undecodableBody
        }
        let parsed = RoutingRuleSetParser.parse(body)
        guard parsed.rules.count <= CustomRoutingRuleSet.maxRuleCount else {
            throw CustomRoutingRuleSetRefreshError.tooManyRules
        }
        return parsed
    }
}
