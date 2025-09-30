//
//  DebugHelpers.swift
//  RescueMap
//
//  Created by WeiFangChou on 2025/9/30.
//

import Foundation

func debugdebugPrint(_ items: Any...) {
    #if DEBUG
    for item in items {
        Swift.debugPrint(item)
    }
    #endif
}
