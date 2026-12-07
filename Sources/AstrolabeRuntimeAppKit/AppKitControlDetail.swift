//
//  AppKitControlDetail.swift
//  astrolabe-runtime-ios
//
//  Created by 轩辕十四 on 2026/12/07.
//

#if os(macOS)
import AppKit
import AstrolabeProtocol

@MainActor
enum AppKitControlDetail {
    case slider(NSSlider)
    case popUpButton(NSPopUpButton)

    static let category = "macos.control"

    init?(_ object: AnyObject) {
        switch object {
        case let slider as NSSlider:
            self = .slider(slider)
        case let button as NSPopUpButton where !button.pullsDown:
            self = .popUpButton(button)
        default:
            return nil
        }
    }

    var role: String {
        switch self {
        case .slider: return "control"
        case .popUpButton: return "button"
        }
    }

    var attributes: [(String, RuntimeAttributeValue)] {
        switch self {
        case let .slider(slider):
            return [
                ("value", slider.doubleValue),
                ("minimumValue", slider.minValue),
                ("maximumValue", slider.maxValue)
            ].map { name, value in
                (name, value.isFinite ? .number(value) : .null)
            }
        case let .popUpButton(button):
            let index = button.indexOfSelectedItem
            return [
                ("selectedIndex", index >= 0 ? .integer(Int64(index)) : .null),
                ("selectedTitle", button.titleOfSelectedItem.map(RuntimeAttributeValue.string) ?? .null)
            ]
        }
    }
}
#endif
