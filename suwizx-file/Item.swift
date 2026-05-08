//
//  Item.swift
//  suwizx-file
//
//  Created by Suwijak Promsatid on 8/5/2569 BE.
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
