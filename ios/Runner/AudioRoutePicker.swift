import AVKit
import Flutter
import UIKit

/// Keep discovery and selection entirely inside Apple's system picker.
final class AudioRouteFactory: NSObject, FlutterPlatformViewFactory {
  static let identifier = "app.sidewave/audio-route"

  func create(
    withFrame frame: CGRect,
    viewIdentifier viewId: Int64,
    arguments args: Any?
  ) -> FlutterPlatformView {
    AudioRoutePicker(frame: frame)
  }
}

final class AudioRoutePicker: NSObject, FlutterPlatformView {
  private let picker: AVRoutePickerView

  init(frame: CGRect) {
    picker = AVRoutePickerView(frame: frame)
    super.init()
    picker.prioritizesVideoDevices = false
    picker.tintColor = .white
    picker.activeTintColor = UIColor(red: 30.0/255, green: 215.0/255, blue: 96.0/255, alpha: 1)
    picker.backgroundColor = .clear
    picker.accessibilityIdentifier = "sidewave.airplay"
  }

  func view() -> UIView { picker }
}
