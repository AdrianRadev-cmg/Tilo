//
//  TiloWidgetBundle.swift
//  TiloWidget
//
//  Created by Adrian Radev on 01/12/2025.
//

import WidgetKit
import SwiftUI

@main
struct TiloWidgetBundle: WidgetBundle {
    var body: some Widget {
        TiloWidget()
        TiloLiveActivity()
        TiloStandByWidget()
        if #available(iOS 18.0, *) {
            QuickScanControlWidget()
            QuickConvertControlWidget()
        }
    }
}
