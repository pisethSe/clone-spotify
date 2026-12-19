import AVKit
import Flutter
import Testing
import UIKit
@testable import Runner

struct RunnerTests {
  @Test @MainActor
  func audioPickerUsesAppleViewForMusic() throws {
    let frame = CGRect(x: 0, y: 0, width: 52, height: 52)
    let factory = AudioRouteFactory()
    let native = factory.create(withFrame: frame, viewIdentifier: 1, arguments: nil)
    let picker = try #require(native.view() as? AVRoutePickerView)
    #expect(picker.frame == frame)
    #expect(!picker.prioritizesVideoDevices)
    #expect(picker.accessibilityIdentifier == "sidewave.airplay")
    #expect(AudioRouteFactory.identifier == "app.sidewave/audio-route")
    #expect(native.view() === picker)
  }
}
