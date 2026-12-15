//
//  AppKitSelectionState.swift
//  astrolabe-runtime-ios
//
//  Created by regulusleow on 2026/12/07.
//

#if os(macOS)
import AppKit

enum AppKitSelectionState: String {
    case off
    case on
    case mixed

    init?(_ value: NSControl.StateValue) {
        switch value {
        case .off: self = .off
        case .on: self = .on
        case .mixed: self = .mixed
        default: return nil
        }
    }

    var selected: Bool? {
        switch self {
        case .off: return false
        case .on: return true
        case .mixed: return nil
        }
    }
}
#endif
