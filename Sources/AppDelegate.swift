import UIKit

@UIApplicationMain
final class AppDelegate: UIResponder, UIApplicationDelegate {

    var window: UIWindow?

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        window = UIWindow(frame: UIScreen.main.bounds)
        let navigation = UINavigationController(rootViewController: ConnectViewController())
        navigation.navigationBar.barStyle = .black
        navigation.navigationBar.isTranslucent = false
        window?.rootViewController = navigation
        window?.backgroundColor = Theme.bg
        window?.makeKeyAndVisible()
        return true
    }
}
