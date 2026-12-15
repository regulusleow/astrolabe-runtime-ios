//
//  AppKitControlDetail.swift
//  astrolabe-runtime-ios
//
//  Created by regulusleow on 2026/12/07.
//

#if os(macOS)
import AppKit
import AstrolabeProtocol

@MainActor
enum AppKitControlDetail {
    enum ToggleKind: String {
        case switchControl = "switch"
        case checkbox
        case radioButton
    }

    case slider(NSSlider)
    case popUpButton(NSPopUpButton)
    case toggle(ToggleKind, AppKitSelectionState?)
    case segmentedControl(NSSegmentedControl)

    static let category = "macos.control"

    init?(_ object: AnyObject) {
        switch object {
        case let slider as NSSlider:
            self = .slider(slider)
        case let button as NSPopUpButton where !button.pullsDown:
            self = .popUpButton(button)
        case let control as NSSwitch:
            self = .toggle(.switchControl, AppKitSelectionState(control.state))
        case let control as NSSegmentedControl:
            self = .segmentedControl(control)
        case let button as NSButton:
            // The NSButton cell identifies native checkbox and radio button roles.
            switch button.cell?.accessibilityRole() {
            case .some(.checkBox): self = .toggle(.checkbox, AppKitSelectionState(button.state))
            case .some(.radioButton): self = .toggle(.radioButton, AppKitSelectionState(button.state))
            default: return nil
            }
        default:
            return nil
        }
    }

    var role: String {
        switch self {
        case .slider, .segmentedControl: return "control"
        case .popUpButton: return "button"
        case let .toggle(kind, _): return kind == .switchControl ? "control" : "button"
        }
    }

    var selected: Bool? {
        guard case let .toggle(_, state) = self else { return nil }
        return state?.selected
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
        case let .toggle(kind, state):
            return [
                ("kind", .string(kind.rawValue)),
                ("state", state.map { .string($0.rawValue) } ?? .null)
            ]
        case let .segmentedControl(control):
            var segments: [RuntimeJSONValue] = []
            var selectedIndexes: [RuntimeJSONValue] = []
            for index in 0..<control.segmentCount {
                let indexValue = RuntimeJSONValue.integer(Int64(index))
                let selected = control.isSelected(forSegment: index)
                if selected {
                    selectedIndexes.append(indexValue)
                }
                segments.append(.object([
                    "index": indexValue,
                    "label": control.label(forSegment: index).map(RuntimeJSONValue.string) ?? .null,
                    "enabled": .boolean(control.isEnabled(forSegment: index)),
                    "selected": .boolean(selected)
                ]))
            }
            return [
                ("kind", .string("segmentedControl")),
                ("selectedIndexes", .array(selectedIndexes)),
                ("segments", .array(segments))
            ]
        }
    }
}
#endif
