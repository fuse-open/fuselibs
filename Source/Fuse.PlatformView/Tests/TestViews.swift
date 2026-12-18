import SwiftUI

struct EchoView: View {
    @EnvironmentObject var data: PlatformViewData

    var body: some View {
        Text(data.getString)
            .frame(width: 120, height: 40)
            .onAppear {
                data.onCommand = { command, arguments in
                    switch command {
                    case "echo":
                        data.callback("echoed", arguments)
                    case "setNative":
                        data.getString = "fromNative"
                        data.getBool = true
                        data.getInteger = 42
                    case "report":
                        data.callback("reported", "\(data.getString)|\(data.getBool)|\(data.getInteger)")
                    default:
                        break
                    }
                }
            }
    }
}

struct OtherView: View {
    @EnvironmentObject var data: PlatformViewData

    var body: some View {
        Text("other")
    }
}

final class TestPlatformViews: NSObject, PlatformViewSetup {
    static func install() {
        PlatformViewRegistry.register("EchoView", EchoView())
        PlatformViewRegistry.register("OtherView", OtherView())
    }
}
