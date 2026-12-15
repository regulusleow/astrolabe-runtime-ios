//
//  AstrolabeRuntime.swift
//  astrolabe-runtime-ios
//
//  Created by regulusleow on 2026/7/10.
//

import AstrolabeProtocol

package enum AstrolabeRuntimeSDK {
    /// Release version advertised by the embedded runtime.
    package static let runtimeVersion = "2.4.0"

    package static var protocolVersion: RuntimeProtocolVersion {
        .v2
    }
}
