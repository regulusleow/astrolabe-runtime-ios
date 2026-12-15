//
//  RuntimeNodeRegistry.swift
//  astrolabe-runtime-ios
//
//  Created by regulusleow on 2026/7/10.
//

import AstrolabeProtocol
import Foundation

@MainActor
package final class RuntimeNodeRegistry: Sendable {
    private final class Entry {
        weak var object: AnyObject?
        let nodeID: RuntimeOpaqueIdentifier

        init(object: AnyObject, nodeID: RuntimeOpaqueIdentifier) {
            self.object = object
            self.nodeID = nodeID
        }
    }

    private var nextRawID: UInt64 = 1
    private var entriesByObjectID = [ObjectIdentifier: Entry]()
    private var entriesByNodeID = [RuntimeOpaqueIdentifier: Entry]()

    package init() {}

    package func nodeID(for object: AnyObject) -> RuntimeOpaqueIdentifier {
        if let nodeID = existingNodeID(for: object) {
            return nodeID
        }

        let nodeID: RuntimeOpaqueIdentifier
        do {
            nodeID = try RuntimeOpaqueIdentifier(rawValue: String(nextRawID))
        } catch {
            preconditionFailure("The Runtime generated an invalid node identifier: \(nextRawID)")
        }
        nextRawID += 1
        let entry = Entry(object: object, nodeID: nodeID)
        entriesByObjectID[ObjectIdentifier(object)] = entry
        entriesByNodeID[nodeID] = entry
        return nodeID
    }

    package func existingNodeID(for object: AnyObject) -> RuntimeOpaqueIdentifier? {
        guard let entry = entriesByObjectID[ObjectIdentifier(object)], entry.object === object else {
            return nil
        }
        return entry.nodeID
    }

    package func object(for nodeID: RuntimeOpaqueIdentifier) -> AnyObject? {
        entriesByNodeID[nodeID]?.object
    }

    package func pruneReleasedObjects() {
        let releasedNodeIDs = entriesByNodeID.compactMap { nodeID, entry in
            entry.object == nil ? nodeID : nil
        }
        for nodeID in releasedNodeIDs {
            entriesByNodeID.removeValue(forKey: nodeID)
        }

        entriesByObjectID = entriesByObjectID.filter { _, entry in
            entry.object != nil
        }
    }
}
