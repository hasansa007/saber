import Flutter
import UIKit

/// Forwards Apple Pencil double-taps and squeezes to Dart, since Flutter doesn't.
///
/// The Dart side is in `lib/data/apple_pencil.dart`.
final class PencilInteractionPlugin: NSObject, FlutterPlugin {
  private let channel: FlutterMethodChannel
  private let registrar: FlutterPluginRegistrar
  private var interaction: UIPencilInteraction?

  /// A `UICanvasFeedbackGenerator`, which can't be named here before iOS 17.5.
  private var feedbackGenerator: UIFeedbackGenerator?

  private init(channel: FlutterMethodChannel, registrar: FlutterPluginRegistrar) {
    self.channel = channel
    self.registrar = registrar
  }

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "saber/pencil",
      binaryMessenger: registrar.messenger()
    )
    let instance = PencilInteractionPlugin(channel: channel, registrar: registrar)
    registrar.addMethodCallDelegate(instance, channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "attach":
      attach()
      result(interaction != nil)
    case "detach":
      detach()
      result(nil)
    case "haptic":
      playHaptic(call.arguments as? [String: Any] ?? [:])
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  /// The view controller doesn't exist yet when plugins are registered,
  /// so this must wait until Dart asks for it.
  private func attach() {
    guard interaction == nil, let view = registrar.viewController?.view else { return }
    let interaction = UIPencilInteraction()
    interaction.delegate = self
    view.addInteraction(interaction)
    self.interaction = interaction
    if #available(iOS 17.5, *) {
      feedbackGenerator = UICanvasFeedbackGenerator(view: view)
    }
  }

  private func detach() {
    guard let interaction else { return }
    interaction.view?.removeInteraction(interaction)
    self.interaction = nil
    feedbackGenerator = nil
  }

  private func playHaptic(_ arguments: [String: Any]) {
    guard #available(iOS 17.5, *),
      let generator = feedbackGenerator as? UICanvasFeedbackGenerator,
      let x = arguments["x"] as? Double,
      let y = arguments["y"] as? Double
    else { return }
    let location = CGPoint(x: x, y: y)
    switch arguments["type"] as? String {
    case "alignment": generator.alignmentOccurred(at: location)
    case "pathCompleted": generator.pathCompleted(at: location)
    default: break
    }
  }

  private func send(_ method: String, action: UIPencilPreferredAction, location: CGPoint?) {
    var arguments: [String: Any] = ["isIgnored": action == .ignore]
    if let location {
      arguments["x"] = Double(location.x)
      arguments["y"] = Double(location.y)
    }
    channel.invokeMethod(method, arguments: arguments)
  }
}

extension PencilInteractionPlugin: UIPencilInteractionDelegate {
  /// Only called before iOS 17.5.
  func pencilInteractionDidTap(_ interaction: UIPencilInteraction) {
    send("tap", action: UIPencilInteraction.preferredTapAction, location: nil)
  }

  @available(iOS 17.5, *)
  func pencilInteraction(
    _ interaction: UIPencilInteraction,
    didReceiveTap tap: UIPencilInteraction.Tap
  ) {
    send(
      "tap",
      action: UIPencilInteraction.preferredTapAction,
      location: tap.hoverPose?.location
    )
  }

  @available(iOS 17.5, *)
  func pencilInteraction(
    _ interaction: UIPencilInteraction,
    didReceiveSqueeze squeeze: UIPencilInteraction.Squeeze
  ) {
    guard squeeze.phase == .ended else { return }
    send(
      "squeeze",
      action: UIPencilInteraction.preferredSqueezeAction,
      location: squeeze.hoverPose?.location
    )
  }
}
