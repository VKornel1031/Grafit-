import SwiftUI
import UIKit
import UserNotifications

/// App entry (MainActivity + GrafitApplication).
@main
struct GrafitApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @StateObject private var model = AppModel()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            GrafitRoot()
                .environmentObject(model)
                .onAppear { delegate.model = model; if let tool = delegate.pendingTool { model.pendingTool = tool; delegate.pendingTool = nil } }
                .onOpenURL { url in
                    // grafit://tool/<name> deep links, used by the widgets.
                    if url.scheme == "grafit", url.host == "refresh" { model.resumeLocalData(); WidgetBridge.write(); return }
                    if url.scheme == "grafit", url.host == "tool" { model.pendingTool = url.pathComponents.dropFirst().first ?? "planner" }
                }
        }
        .onChange(of: scenePhase) { phase in
            switch phase {
            case .active:
                model.resumeLocalData()
                LessonLive.update()
            case .background:
                SchoolNotifications.schedule()
                WidgetBridge.write()
            default: break
            }
        }
    }
}

@MainActor
final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    weak var model: AppModel?
    var pendingTool: String?

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        SchoolNotifications.register()   // must happen before launch finishes
        SchoolNotifications.schedule()
        return true
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .list, .sound])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let tool = response.notification.request.content.userInfo["tool"] as? String
        Task { @MainActor in
            if let tool {
                if let model = self.model { model.pendingTool = tool } else { self.pendingTool = tool }
            }
            completionHandler()
        }
    }
}
