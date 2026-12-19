import Flutter
import StoreKit
import UIKit

/// Keep transactions unfinished until the signed-in account's API accepts the signed data.
@MainActor
final class SidewaveStore {
  private let channel: FlutterMethodChannel
  private var updates: Task<Void, Never>?
  private var pending: [String: StoreKit.Transaction] = [:]
  private let allowed: Set<String> = [
    "app.sidewave.plus.individual.monthly",
    "app.sidewave.plus.duo.monthly"
  ]

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "app.sidewave/store", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      Task { @MainActor in
        guard let self = self else { return }
        do {
          let args = call.arguments as? [String: String] ?? [:]
          let value = try await self.handle(call.method, args)
          result(value)
        } catch {
          result(FlutterError(code: "store", message: "The App Store could not complete this request.", details: nil))
        }
      }
    }
    updates = Task { [weak self] in
      for await value in StoreKit.Transaction.updates {
        guard !Task.isCancelled, let self = self else { break }
        if let packet = self.packet(value) {
          self.channel.invokeMethod("transaction", arguments: packet)
        }
      }
    }
  }

  deinit { updates?.cancel() }

  private func packet(_ result: VerificationResult<StoreKit.Transaction>) -> [String: String]? {
    guard case .verified(let transaction) = result, allowed.contains(transaction.productID),
          let token = transaction.appAccountToken else { return nil }
    let id = String(transaction.id)
    pending[id] = transaction
    return ["id": id, "token": token.uuidString.lowercased(), "jws": result.jwsRepresentation]
  }

  private enum StoreError: Error { case unavailable, invalid }
  private func handle(_ method: String, _ args: [String: String]) async throws -> Any? {
    switch method {
    case "products":
      let items = try await Product.products(for: Array(allowed))
      return Dictionary(uniqueKeysWithValues: items.compactMap { item -> (String,String)? in
        guard item.type == .autoRenewable, let period = item.subscription?.subscriptionPeriod,
              period.unit == .month, period.value == 1 else { return nil }
        return (item.id, item.displayPrice)
      })
    case "purchase":
      guard let id = args["product"], allowed.contains(id),
            let raw = args["token"], let token = UUID(uuidString: raw),
            let item = try await Product.products(for: [id]).first, item.type == .autoRenewable,
            let period = item.subscription?.subscriptionPeriod, period.unit == .month,
            period.value == 1, item.displayPrice == args["price"] else { throw StoreError.invalid }
      #if !DEBUG
      guard args["mode"] == "Production" else { throw StoreError.unavailable }
      #endif
      switch try await item.purchase(options: [.appAccountToken(token)]) {
      case .success(let value):
        guard let receipt = packet(value) else { throw StoreError.invalid }
        return receipt
      case .pending: return ["status": "pending"]
      case .userCancelled: return ["status": "cancelled"]
      @unknown default: throw StoreError.unavailable
      }
    case "pending", "restore":
      if method == "restore" { try await AppStore.sync() }
      var receipts: [[String:String]] = []
      var identifiers = Set<String>()
      for await value in StoreKit.Transaction.unfinished {
        if let entry = packet(value), let key = entry["id"], identifiers.insert(key).inserted {
          receipts.append(entry)
        }
      }
      for await value in StoreKit.Transaction.currentEntitlements {
        if let entry = packet(value), let key = entry["id"], identifiers.insert(key).inserted {
          receipts.append(entry)
        }
      }
      return receipts
    case "finish":
      guard let id = args["id"], let item = pending[id],
            item.appAccountToken?.uuidString.lowercased() == args["token"] else { return nil }
      await item.finish()
      pending.removeValue(forKey: id)
      return nil
    case "manage":
      guard let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene })
        .first(where: { $0.activationState == .foregroundActive }) else { throw StoreError.unavailable }
      try await AppStore.showManageSubscriptions(in: scene)
      return nil
    default: throw StoreError.invalid
    }
  }
}
