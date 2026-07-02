//
//  Item.swift
//  mrcon
//
//  Created by Rob Schmidt on 7/1/26.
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
