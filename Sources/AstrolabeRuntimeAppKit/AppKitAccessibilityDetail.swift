//
//  AppKitAccessibilityDetail.swift
//  astrolabe-runtime-ios
//
//  Created by regulusleow on 2026/12/10.
//

#if os(macOS)
import AppKit
import AstrolabeProtocol

@MainActor
enum AppKitAccessibilityDetail {
    static let category = "macos.accessibility"

    static func snapshot(of view: NSView, permitsText: Bool) -> RuntimeAccessibility {
        let element = view.isAccessibilityElement()
        // Accessibility text on an input control may expose the value being edited.
        return RuntimeAccessibility(
            element: element,
            identifier: permitsText ? nonempty(view.accessibilityIdentifier()) : nil,
            label: permitsText ? nonempty(view.accessibilityLabel()) : nil,
            value: nil,
            hint: nil,
            traits: []
        )
    }

    static func attributes(for view: NSView, permitsText: Bool) -> [(String, RuntimeAttributeValue)] {
        let accessibility = snapshot(of: view, permitsText: permitsText)
        let fields: [(String, String?)] = [
            ("identifier", accessibility.identifier),
            ("label", accessibility.label),
            ("role", role(of: view))
        ]
        return [("isElement", .boolean(accessibility.element))]
            + fields.compactMap { name, value in value.map { (name, .string($0)) } }
    }

    private static func role(of view: NSView) -> String? {
        let role = view.accessibilityRole()
        if let role, role != .unknown {
            return nonempty(role.rawValue)
        }
        // Some AppKit controls report their native role through their cell.
        let cellRole = (view as? NSControl)?.cell?.accessibilityRole()
        return nonempty((cellRole ?? role)?.rawValue)
    }

    private static func nonempty(_ string: String?) -> String? {
        guard let string, !string.isEmpty else { return nil }
        return string
    }
}
#endif
