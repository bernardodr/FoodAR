import Foundation
import MultipeerConnectivity

/// What a diner is looking at, shared with the rest of the table.
struct TablePresence: Codable, Equatable {
    /// The sender's ARSession identifier: matches the `sessionIdentifier` of the dish anchor it shares.
    let sessionID: UUID
    let name: String
    /// nil while the diner has nothing placed.
    let dishID: String?
}

/// Local, serverless "table" between nearby phones (MultipeerConnectivity over Wi-Fi/Bluetooth).
/// Carries ARKit collaboration data (so the phones agree on where the table is) and small presence
/// messages (who is looking at which dish). Experimental (multiplayer branch).
@MainActor
final class TableSession: NSObject {
    static let serviceType = "foodar-table"

    let displayName: String
    var onPeersChanged: (([MCPeerID]) -> Void)?
    var onPresence: ((TablePresence, MCPeerID) -> Void)?
    var onCollaborationData: ((Data) -> Void)?

    private let peerID: MCPeerID
    private let instanceID = UUID().uuidString
    private let session: MCSession
    private let advertiser: MCNearbyServiceAdvertiser
    private let browser: MCNearbyServiceBrowser
    private var isRunning = false

    private enum Kind: UInt8 {
        case collaboration = 1
        case presence = 2
    }

    override init() {
        displayName = Self.loadDisplayName()
        peerID = MCPeerID(displayName: displayName)
        session = MCSession(peer: peerID, securityIdentity: nil, encryptionPreference: .required)
        advertiser = MCNearbyServiceAdvertiser(peer: peerID, discoveryInfo: ["id": instanceID],
                                               serviceType: Self.serviceType)
        browser = MCNearbyServiceBrowser(peer: peerID, serviceType: Self.serviceType)
        super.init()
        session.delegate = self
        advertiser.delegate = self
        browser.delegate = self
    }

    var connectedPeers: [MCPeerID] { session.connectedPeers }

    func start() {
        guard !isRunning else { return }
        isRunning = true
        advertiser.startAdvertisingPeer()
        browser.startBrowsingForPeers()
    }

    func stop() {
        guard isRunning else { return }
        isRunning = false
        advertiser.stopAdvertisingPeer()
        browser.stopBrowsingForPeers()
        session.disconnect()
    }

    func send(presence: TablePresence) {
        guard let body = try? JSONEncoder().encode(presence) else { return }
        send(kind: .presence, body: body, reliable: true)
    }

    func send(collaborationData body: Data, reliable: Bool) {
        send(kind: .collaboration, body: body, reliable: reliable)
    }

    private func send(kind: Kind, body: Data, reliable: Bool) {
        let peers = session.connectedPeers
        guard !peers.isEmpty else { return }
        var payload = Data([kind.rawValue])
        payload.append(body)
        try? session.send(payload, toPeers: peers, with: reliable ? .reliable : .unreliable)
    }

    private func receive(_ data: Data, from peer: MCPeerID) {
        guard let first = data.first, let kind = Kind(rawValue: first) else { return }
        let body = data.dropFirst()
        switch kind {
        case .collaboration:
            onCollaborationData?(Data(body))
        case .presence:
            if let presence = try? JSONDecoder().decode(TablePresence.self, from: Data(body)) {
                onPresence?(presence, peer)
            }
        }
    }

    /// A friendly, stable nickname for this phone's name tag.
    private static func loadDisplayName() -> String {
        let key = "FoodAR.tableName"
        if let saved = UserDefaults.standard.string(forKey: key) { return saved }
        let names = ["Bun Lover", "Pancake Pal", "Bagel Boss", "Fika Fan", "Crumb Captain",
                     "Kanel King", "Syrup Star", "Walnut Wizard"]
        let name = names.randomElement() ?? "Guest"
        UserDefaults.standard.set(name, forKey: key)
        return name
    }
}

extension TableSession: MCSessionDelegate {
    nonisolated func session(_ session: MCSession, peer peerID: MCPeerID, didChange state: MCSessionState) {
        Task { @MainActor in
            self.onPeersChanged?(self.session.connectedPeers)
        }
    }

    nonisolated func session(_ session: MCSession, didReceive data: Data, fromPeer peerID: MCPeerID) {
        Task { @MainActor in
            self.receive(data, from: peerID)
        }
    }

    nonisolated func session(_ session: MCSession, didReceive stream: InputStream, withName streamName: String,
                             fromPeer peerID: MCPeerID) {}
    nonisolated func session(_ session: MCSession, didStartReceivingResourceWithName resourceName: String,
                             fromPeer peerID: MCPeerID, with progress: Progress) {}
    nonisolated func session(_ session: MCSession, didFinishReceivingResourceWithName resourceName: String,
                             fromPeer peerID: MCPeerID, at localURL: URL?, withError error: Error?) {}
}

extension TableSession: MCNearbyServiceAdvertiserDelegate {
    nonisolated func advertiser(_ advertiser: MCNearbyServiceAdvertiser,
                                didReceiveInvitationFromPeer peerID: MCPeerID, withContext context: Data?,
                                invitationHandler: @escaping (Bool, MCSession?) -> Void) {
        Task { @MainActor in
            // Demo: everyone nearby running FoodAR joins the same table.
            invitationHandler(true, self.session)
        }
    }
}

extension TableSession: MCNearbyServiceBrowserDelegate {
    nonisolated func browser(_ browser: MCNearbyServiceBrowser, foundPeer peerID: MCPeerID,
                             withDiscoveryInfo info: [String: String]?) {
        let theirID = info?["id"] ?? ""
        Task { @MainActor in
            // Only one side invites (deterministic), so the two phones don't race each other.
            guard self.instanceID < theirID, !self.session.connectedPeers.contains(peerID) else { return }
            browser.invitePeer(peerID, to: self.session, withContext: nil, timeout: 15)
        }
    }

    nonisolated func browser(_ browser: MCNearbyServiceBrowser, lostPeer peerID: MCPeerID) {}
}
