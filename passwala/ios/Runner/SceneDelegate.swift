import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  override func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    if let url = connectionOptions.urlContexts.first?.url { LinkBridge.open(url) }
    super.scene(scene, willConnectTo: session, options: connectionOptions)
  }

  override func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
    if let url = URLContexts.first?.url { LinkBridge.open(url) }
    super.scene(scene, openURLContexts: URLContexts)
  }
}

/// Hands passwala://event/<id> links to Flutter, like MainActivity.kt does on
/// Android: the link that opened the app (getInitialLink) and links that
/// arrive while it is open (onLink).
enum LinkBridge {
  private static var channel: FlutterMethodChannel?
  private static var waiting: String?
  private static var dartReady = false

  static func start(_ messenger: FlutterBinaryMessenger) {
    let c = FlutterMethodChannel(name: "passwala/links", binaryMessenger: messenger)
    c.setMethodCallHandler { call, result in
      guard call.method == "getInitialLink" else {
        result(FlutterMethodNotImplemented)
        return
      }
      dartReady = true
      result(waiting)
      waiting = nil
    }
    channel = c
  }

  static func open(_ url: URL) {
    guard url.scheme == "passwala" else { return }
    if dartReady {
      channel?.invokeMethod("onLink", arguments: url.absoluteString)
    } else {
      waiting = url.absoluteString
    }
  }
}
