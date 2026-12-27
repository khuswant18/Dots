// Dots adaptation of Bluetooth Island, 2026-12-26. AGPL-3.0.
import ActivityKit
import SwiftUI
import WidgetKit

private let sea = Color(red:0.38,green:1,blue:0.81)
struct PairView: View {
    var body: some View {
        Image("ActiveBlack").renderingMode(.original).resizable().scaledToFit().accessibilityLabel("Airdopes")
            .background(RadialGradient(colors:[sea.opacity(0.32),.clear],center:.center,startRadius:0,endRadius:56))
    }
}
struct Ring: View {
    let date: Date
    var body: some View {
        ZStack {
            ProgressView(timerInterval:date...date.addingTimeInterval(8),countsDown:false) { EmptyView() } currentValueLabel: { EmptyView() }
                .progressViewStyle(.circular).tint(sea)
            Image(systemName:"checkmark").font(.system(size:10,weight:.bold)).foregroundStyle(sea)
        }.frame(width:23,height:23)
    }
}
struct Connection: View {
    let state: BluetoothActivityAttributes.ContentState
    var body: some View {
        HStack(spacing:12) {
            PairView().frame(width:91,height:74)
            VStack(alignment:.leading,spacing:4) {
                Text("● ● ●   DOTS").font(.system(size:9,weight:.bold)).tracking(1.5).foregroundStyle(sea)
                Text(state.deviceName).font(.system(.headline,design:.rounded)).lineLimit(1).minimumScaleFactor(0.7).foregroundStyle(.white)
                Text("Connected").font(.subheadline).foregroundStyle(sea)
            }
            Spacer(minLength:0)
            Ring(date:state.connectionTime)
        }.padding(.horizontal,12)
    }
}
@main struct BluetoothIslandWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for:BluetoothActivityAttributes.self) { context in
            Connection(state:context.state).padding(.vertical,14)
                .activityBackgroundTint(Color(red:0.035,green:0.07,blue:0.08)).activitySystemActionForegroundColor(sea)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.bottom) { Connection(state:context.state).padding(.vertical,5) }
            } compactLeading: {
                PairView().frame(width:34,height:25)
            } compactTrailing: {
                Ring(date:context.state.connectionTime)
            } minimal: {
                Ring(date:context.state.connectionTime)
            }.keylineTint(sea.opacity(0.6))
        }
    }
}
