import Foundation
import SwiftUI
@preconcurrency import WatchConnectivity
#if os(watchOS)
import WatchKit
#endif

/// M0 spike: diagnostyka WatchConnectivity. Ten sam plik jest w obu aplikacjach.
@MainActor
final class Spike: NSObject, ObservableObject, WCSessionDelegate {
    static let shared = Spike()

    @Published private(set) var lines: [String] = []
    @Published private(set) var state = "-"

    private let store = UserDefaults.standard
    private let storeKey = "spike.log"

    #if os(iOS)
    nonisolated static let me = "iphone"
    #else
    nonisolated static let me = "watch"
    #endif

    override init() {
        super.init()
        lines = store.stringArray(forKey: storeKey) ?? []
        guard WCSession.isSupported() else {
            log("WCSession nieobslugiwane")
            return
        }
        WCSession.default.delegate = self
        WCSession.default.activate()
        log("start (\(Spike.me))")
    }

    // MARK: log

    func log(_ text: String) {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss.SSS"
        lines.append("\(f.string(from: Date())) \(text)")
        if lines.count > 150 { lines.removeFirst(lines.count - 150) }
        store.set(lines, forKey: storeKey)
        refresh()
    }

    func clear() {
        lines = []
        store.set(lines, forKey: storeKey)
        refresh()
    }

    func refresh() {
        let s = WCSession.default
        let act = Spike.name(of: s.activationState)
        #if os(iOS)
        state = "act=\(act) paired=\(s.isPaired) watchApp=\(s.isWatchAppInstalled) reachable=\(s.isReachable)"
        #else
        state = "act=\(act) companion=\(s.isCompanionAppInstalled) reachable=\(s.isReachable)"
        #endif
    }

    nonisolated static func name(of s: WCSessionActivationState) -> String {
        switch s {
        case .notActivated: return "notActivated"
        case .inactive: return "inactive"
        case .activated: return "activated"
        @unknown default: return "?"
        }
    }

    // MARK: wysylanie (nonisolated, zeby callbacki z tla nie lamaly izolacji)

    /// via: "msg" (sendMessage z potwierdzeniem), "info" (transferUserInfo), "ctx" (updateApplicationContext)
    nonisolated func ping(via: String) {
        let session = WCSession.default
        let id = String(UUID().uuidString.prefix(4))
        let payload: [String: Any] = [
            "kind": "ping", "id": id,
            "sentAt": Date().timeIntervalSince1970,
            "from": Spike.me
        ]
        switch via {
        case "msg":
            guard session.activationState == .activated else {
                Task { @MainActor in self.log("SEND msg \(id): sesja nieaktywna") }
                return
            }
            let reachable = session.isReachable
            Task { @MainActor in self.log("SEND msg \(id) reachable=\(reachable)") }
            let t0 = Date()
            session.sendMessage(payload, replyHandler: { reply in
                let ms = Int(Date().timeIntervalSince(t0) * 1000)
                let ack = reply["ack"] as? String ?? "?"
                Task { @MainActor in self.log("ACK msg \(ack) RTT=\(ms) ms") }
            }, errorHandler: { error in
                let text = error.localizedDescription
                Task { @MainActor in self.log("ERR msg \(id): \(text)") }
            })
        case "info":
            session.transferUserInfo(payload)
            Task { @MainActor in self.log("SEND userInfo \(id) (kolejka)") }
        default:
            do {
                try session.updateApplicationContext(payload)
                Task { @MainActor in self.log("SEND ctx \(id)") }
            } catch {
                let text = error.localizedDescription
                Task { @MainActor in self.log("ERR ctx: \(text)") }
            }
        }
    }

    // MARK: odbior

    func received(_ via: String, id: String, from: String, latencyMs: Int) {
        log("RECV \(via) \(id) od \(from) ~\(latencyMs) ms")
        #if os(watchOS)
        WKInterfaceDevice.current().play(.success)
        #endif
    }

    // MARK: WCSessionDelegate

    nonisolated func session(_ session: WCSession,
                             activationDidCompleteWith activationState: WCSessionActivationState,
                             error: Error?) {
        let text = "aktywacja: \(Spike.name(of: activationState)) err=\(error?.localizedDescription ?? "-")"
        Task { @MainActor in self.log(text) }
    }

    #if os(iOS)
    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}
    nonisolated func sessionDidDeactivate(_ session: WCSession) { session.activate() }
    nonisolated func sessionWatchStateDidChange(_ session: WCSession) {
        Task { @MainActor in self.log("watch state zmieniony") }
    }
    #endif

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        let r = session.isReachable
        Task { @MainActor in self.log("reachable=\(r)") }
    }

    nonisolated func session(_ session: WCSession,
                             didReceiveMessage message: [String: Any],
                             replyHandler: @escaping ([String: Any]) -> Void) {
        let id = message["id"] as? String ?? "?"
        let from = message["from"] as? String ?? "?"
        let sentAt = message["sentAt"] as? Double ?? 0
        let ms = Int((Date().timeIntervalSince1970 - sentAt) * 1000)
        replyHandler(["ack": id])
        Task { @MainActor in self.received("msg", id: id, from: from, latencyMs: ms) }
    }

    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        let id = userInfo["id"] as? String ?? "?"
        let from = userInfo["from"] as? String ?? "?"
        let sentAt = userInfo["sentAt"] as? Double ?? 0
        let ms = Int((Date().timeIntervalSince1970 - sentAt) * 1000)
        Task { @MainActor in self.received("userInfo", id: id, from: from, latencyMs: ms) }
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        let id = applicationContext["id"] as? String ?? "?"
        let from = applicationContext["from"] as? String ?? "?"
        let sentAt = applicationContext["sentAt"] as? Double ?? 0
        let ms = Int((Date().timeIntervalSince1970 - sentAt) * 1000)
        Task { @MainActor in self.received("ctx", id: id, from: from, latencyMs: ms) }
    }
}
