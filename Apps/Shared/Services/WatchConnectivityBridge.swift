import Foundation
import OverloadCore

#if canImport(WatchConnectivity)
import WatchConnectivity

/// Lightweight WatchConnectivity bridge syncing `PlayerState` between Apple Watch and iPhone companion.
@MainActor
public final class WatchConnectivityBridge {
    private static let stateKey = "overload.playerState.v1"
    private static let timestampKey = "overload.playerState.updatedAt.v1"

    private let delegateProxy: SessionDelegateProxy
    public var onReceiveRemoteState: (@MainActor (PlayerState, Date) -> Void)?

    public init() {
        self.delegateProxy = SessionDelegateProxy()
        self.delegateProxy.onContextPayload = { [weak self] data, timestamp in
            guard let self,
                  let decoded = try? JSONDecoder().decode(PlayerState.self, from: data)
            else { return }
            self.onReceiveRemoteState?(decoded, timestamp)
        }
    }

    public func activate() {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        session.delegate = delegateProxy
        session.activate()
    }

    public func pushState(_ state: PlayerState, updatedAt: Date = .now) {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated else { return }
        guard let data = try? JSONEncoder().encode(state) else { return }
        let payload: [String: Any] = [
            Self.stateKey: data,
            Self.timestampKey: updatedAt.timeIntervalSince1970,
        ]
        try? session.updateApplicationContext(payload)
    }
}

private final class SessionDelegateProxy: NSObject, WCSessionDelegate, @unchecked Sendable {
    var onContextPayload: (@MainActor (Data, Date) -> Void)?

    nonisolated func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: (any Error)?
    ) {
        guard activationState == .activated else { return }
        deliver(context: session.receivedApplicationContext)
    }

    nonisolated func session(
        _ session: WCSession,
        didReceiveApplicationContext applicationContext: [String: Any]
    ) {
        deliver(context: applicationContext)
    }

    #if os(iOS)
    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}

    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        session.activate()
    }
    #endif

    private nonisolated func deliver(context: [String: Any]) {
        guard let data = context["overload.playerState.v1"] as? Data else { return }
        let ts = context["overload.playerState.updatedAt.v1"] as? TimeInterval ?? Date.now.timeIntervalSince1970
        let date = Date(timeIntervalSince1970: ts)
        Task { @MainActor [weak self] in
            self?.onContextPayload?(data, date)
        }
    }
}
#else
@MainActor
public final class WatchConnectivityBridge {
    public var onReceiveRemoteState: (@MainActor (PlayerState, Date) -> Void)?
    public init() {}
    public func activate() {}
    public func pushState(_ state: PlayerState, updatedAt: Date = .now) {}
}
#endif
