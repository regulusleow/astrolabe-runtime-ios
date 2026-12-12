//
//  AppKitToolbarDetail.swift
//  astrolabe-runtime-ios
//
//  Created by 轩辕十四 on 2026/12/12.
//

#if os(macOS)
import AppKit
import AstrolabeProtocol

@MainActor
enum AppKitToolbarDetail {
    /// 所属窗口节点上的工具栏详情分类。
    static let category = "macos.toolbar"

    static func attributes(for toolbar: NSToolbar) -> [(String, RuntimeAttributeValue)] {
        let visible = toolbar.isVisible
        let items = toolbar.items
        return [
            ("identifier", .string(toolbar.identifier)),
            ("visible", .boolean(visible)),
            ("itemCount", .integer(Int64(items.count))),
            ("items", .array(items.enumerated().map { index, item in
                .object([
                    "index": .integer(Int64(index)),
                    "identifier": .string(item.itemIdentifier.rawValue),
                    "label": .string(item.label),
                    "enabled": .boolean(item.isEnabled),
                    // 原生可见性区分工具栏内的项目与溢出项目，不触发校验或动作。
                    "visible": .boolean(visible && item.isVisible)
                ])
            }))
        ]
    }
}
#endif
