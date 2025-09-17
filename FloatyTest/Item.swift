//
//  Item.swift
//  FloatyTest
//
//  Created by unnamddd_admin on 18.09.25.
//

import Foundation
import SwiftData

@Model
final class Item {
    var timestamp: Date
    
    init(timestamp: Date) {
        self.timestamp = timestamp
    }
}
