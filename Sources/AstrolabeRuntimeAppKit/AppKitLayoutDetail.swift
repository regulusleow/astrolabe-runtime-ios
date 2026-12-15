//
//  AppKitLayoutDetail.swift
//  astrolabe-runtime-ios
//
//  Created by regulusleow on 2026/12/10.
//

#if os(macOS)
import AppKit
import AstrolabeProtocol

@MainActor
struct AppKitLayoutDetail {
    static let category = "macos.autoLayout"

    /// Shared layout relations between registered view anchors.
    let relations: [RuntimeLayoutRelation]
    /// Native constraints, including layout guides that cannot be represented as node relations.
    let constraints: [RuntimeJSONValue]

    init(
        for view: NSView,
        within root: NSView,
        nodeID: (NSView) -> RuntimeOpaqueIdentifier?
    ) throws {
        let installed = Self.installedConstraints(for: view, within: root)
        relations = try installed.compactMap { try Self.relation(from: $0, nodeID: nodeID) }
        constraints = installed.map { Self.constraintValue($0, nodeID: nodeID) }
    }

    private static func installedConstraints(for view: NSView, within root: NSView) -> [NSLayoutConstraint] {
        var constraints: [NSLayoutConstraint] = []
        var seen: Set<ObjectIdentifier> = []
        var owner: NSView? = view

        func referencesView(_ item: Any?) -> Bool {
            (item as? NSView) === view || (item as? NSLayoutGuide)?.owningView === view
        }

        // AppKit installs constraints that span views on their common ancestor.
        while let current = owner {
            for constraint in current.constraints where
                referencesView(constraint.firstItem) || referencesView(constraint.secondItem) {
                if seen.insert(ObjectIdentifier(constraint)).inserted {
                    constraints.append(constraint)
                }
            }
            if current === root { break }
            owner = current.superview
        }
        return constraints
    }

    private static func relation(
        from constraint: NSLayoutConstraint,
        nodeID: (NSView) -> RuntimeOpaqueIdentifier?
    ) throws -> RuntimeLayoutRelation? {
        let priority = Double(constraint.priority.rawValue)
        guard let sourceView = constraint.firstItem as? NSView,
              let sourceID = nodeID(sourceView),
              let sourceName = anchorName(constraint.firstAttribute),
              sourceName != "notAnAttribute",
              let kind = relationKind(constraint.relation),
              priority.isFinite, constraint.multiplier.isFinite, constraint.constant.isFinite else {
            return nil
        }

        let target: RuntimeLayoutAnchor?
        if let secondItem = constraint.secondItem {
            guard let targetView = secondItem as? NSView,
                  let targetID = nodeID(targetView),
                  let targetName = anchorName(constraint.secondAttribute),
                  targetName != "notAnAttribute" else {
                return nil
            }
            target = RuntimeLayoutAnchor(nodeID: targetID, anchor: targetName)
        } else {
            guard constraint.secondAttribute == .notAnAttribute,
                  constraint.firstAttribute == .width || constraint.firstAttribute == .height else { return nil }
            target = nil
        }

        return try RuntimeLayoutRelation(
            identifier: constraint.identifier.flatMap { $0.isEmpty ? nil : $0 },
            source: RuntimeLayoutAnchor(nodeID: sourceID, anchor: sourceName),
            relation: kind,
            target: target,
            multiplier: Double(constraint.multiplier),
            offset: RuntimeMeasurement(value: Double(constraint.constant), unit: .logical),
            strength: min(max(priority / 1_000, 0), 1),
            active: constraint.isActive,
            extensions: RuntimeExtensionMap(values: ["macos.appkit.priority": .number(priority)])
        )
    }

    private static func constraintValue(
        _ constraint: NSLayoutConstraint,
        nodeID: (NSView) -> RuntimeOpaqueIdentifier?
    ) -> RuntimeJSONValue {
        .object([
            "identifier": constraint.identifier.map(RuntimeJSONValue.string) ?? .null,
            "firstItem": itemValue(constraint.firstItem, nodeID: nodeID),
            "firstAttribute": attributeValue(constraint.firstAttribute),
            "relation": .string(relationKind(constraint.relation)?.rawValue ?? "unknown:\(constraint.relation.rawValue)"),
            "secondItem": itemValue(constraint.secondItem, nodeID: nodeID),
            "secondAttribute": attributeValue(constraint.secondAttribute),
            "multiplier": numberValue(Double(constraint.multiplier)),
            "constant": numberValue(Double(constraint.constant)),
            "priority": numberValue(Double(constraint.priority.rawValue)),
            "active": .boolean(constraint.isActive)
        ])
    }

    private static func itemValue(
        _ item: Any?,
        nodeID: (NSView) -> RuntimeOpaqueIdentifier?
    ) -> RuntimeJSONValue {
        if let view = item as? NSView {
            let publicIdentifier = AppKitTextPrivacy.permitsTextRead(from: view) ? view.identifier?.rawValue : nil
            let name = publicIdentifier ?? NSStringFromClass(type(of: view))
            if let id = nodeID(view) {
                return .object(["kind": .string("node"), "name": .string(name), "nodeID": .string(id.rawValue)])
            }
            return .object(["kind": .string("view"), "name": .string(name)])
        }
        if let guide = item as? NSLayoutGuide {
            let ownerID = guide.owningView.flatMap(nodeID)
            return .object([
                "kind": .string("layoutGuide"),
                "name": .string(guide.identifier.rawValue),
                "ownerNodeID": ownerID.map { .string($0.rawValue) } ?? .null
            ])
        }
        guard let object = item as? NSObject else { return .null }
        return .object(["kind": .string("object"), "name": .string(NSStringFromClass(type(of: object)))])
    }

    private static func attributeValue(_ attribute: NSLayoutConstraint.Attribute) -> RuntimeJSONValue {
        .string(anchorName(attribute) ?? "unknown:\(attribute.rawValue)")
    }

    private static func numberValue(_ value: Double) -> RuntimeJSONValue {
        value.isFinite ? .number(value) : .null
    }

    private static func anchorName(_ attribute: NSLayoutConstraint.Attribute) -> String? {
        switch attribute {
        case .notAnAttribute: return "notAnAttribute"
        case .left: return "left"
        case .right: return "right"
        case .top: return "top"
        case .bottom: return "bottom"
        case .leading: return "leading"
        case .trailing: return "trailing"
        case .width: return "width"
        case .height: return "height"
        case .centerX: return "centerX"
        case .centerY: return "centerY"
        case .firstBaseline: return "firstBaseline"
        case .lastBaseline: return "lastBaseline"
        @unknown default: return nil
        }
    }

    private static func relationKind(_ relation: NSLayoutConstraint.Relation) -> RuntimeLayoutRelationKind? {
        switch relation {
        case .lessThanOrEqual: return .lessThanOrEqual
        case .equal: return .equal
        case .greaterThanOrEqual: return .greaterThanOrEqual
        @unknown default: return nil
        }
    }
}
#endif
