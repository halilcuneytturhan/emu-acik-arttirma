import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
  }
}

/// Oyun ekranı: iPhone'un kenar hareketleri (alttaki ana ekran çizgisi,
/// üstten Denetim Merkezi) dokunuşları geciktirmesin ya da iptal etmesin.
/// Yoksa sol altta joystick'i tutarken ikinci parmakla PAS/ŞUT'a basınca
/// sistem joystick parmağını iptal edebiliyor ve joystick merkeze dönüyor.
class GameViewController: FlutterViewController {
  override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { .all }
  override var prefersHomeIndicatorAutoHidden: Bool { true }
}
