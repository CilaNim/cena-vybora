// The Cost — iOS 17+ Native SwiftUI Entry Point (v1.2.0)

import SwiftUI
import UIKit

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        supportedInterfaceOrientationsFor window: UIWindow?
    ) -> UIInterfaceOrientationMask {
        .portrait
    }
}

@main
struct TheCostApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var engine = GameEngine()

    var body: some Scene {
        WindowGroup {
            ContentView(engine: engine)
                .preferredColorScheme(engine.state.inPrison ? .dark : .light)
                .statusBarHidden(false)
        }
    }
}
