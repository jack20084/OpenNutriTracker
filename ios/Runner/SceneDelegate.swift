import Flutter
import UIKit

/// UIScene lifecycle delegate introduced as part of the iOS UIScene
/// migration (Apple is making scene support mandatory in upcoming iOS
/// releases). The app is intentionally single-window —
/// `UIApplicationSupportsMultipleScenes` is `false` in Info.plist — so
/// user-visible behaviour is identical to the pre-migration
/// AppDelegate-only world.
///
/// The window itself is still loaded from `Main.storyboard` (referenced via
/// `UISceneStoryboardFile` in Info.plist), whose initial view controller is
/// `FlutterViewController`.
///
/// It subclasses `FlutterSceneDelegate` so that plugins which listen to
/// scene events receive them. With scenes, iOS delivers opened URLs to the
/// scene, not to the app delegate: home_widget reads the meals widget's
/// "+" links (`opennutritracker://add-meal?...`) from
/// `scene(_:willConnectTo:options:)` on a cold start and from
/// `scene(_:openURLContexts:)` while the app runs. Plugins that only know
/// the app delegate keep receiving their events through `AppDelegate`.
class SceneDelegate: FlutterSceneDelegate {}
