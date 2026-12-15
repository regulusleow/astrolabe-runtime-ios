//
//  AppKitViewStyleDetail.swift
//  astrolabe-runtime-ios
//
//  Created by regulusleow on 2026/12/10.
//

#if os(macOS)
import AppKit
import AstrolabeProtocol
import QuartzCore

@MainActor
struct AppKitViewStyleDetail {
    static let category = "macos.view"

    /// Existing layer associated with the view.
    private let layer: CALayer?
    /// Whether the view or layer clips content to its bounds.
    let clipsContent: Bool

    init(_ view: NSView) {
        let layer = view.layer
        self.layer = layer
        clipsContent = view is NSClipView || view.clipsToBounds || layer?.masksToBounds == true
    }

    var backgroundColor: RuntimeColor? {
        AppKitRuntimeColorMapper.color(from: layer?.backgroundColor)
    }

    var attributes: [(String, RuntimeAttributeValue)] {
        var attributes: [(String, RuntimeAttributeValue)] = [("clipsContent", .boolean(clipsContent))]
        guard let layer else { return attributes }

        let fields: [(String, RuntimeAttributeValue?)] = [
            ("backgroundColor", backgroundColor.map(RuntimeAttributeValue.color)),
            ("borderColor", AppKitRuntimeColorMapper.color(from: layer.borderColor).map(RuntimeAttributeValue.color)),
            ("borderWidth", layer.borderWidth.isFinite ? .number(layer.borderWidth) : nil),
            ("cornerRadius", layer.cornerRadius.isFinite ? .number(layer.cornerRadius) : nil),
            ("masksToBounds", .boolean(layer.masksToBounds))
        ]
        attributes += fields.compactMap { name, value in value.map { (name, $0) } }
        return attributes
    }
}
#endif
