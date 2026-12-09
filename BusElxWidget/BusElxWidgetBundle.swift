import SwiftUI
import WidgetKit

@main
struct BusElxWidgetBundle: WidgetBundle {
    var body: some Widget {
        NextBusWidget()
        BusLiveActivity()
    }
}
