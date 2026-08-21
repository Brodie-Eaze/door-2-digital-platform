// StorePrune.swift — keeps the local SwiftData store bounded.
// Deletes SYNCED knocks older than the retention window (plus their local
// photo/signature files). Unsynced knocks are NEVER deleted — they are the
// only copy of the rep's field data. PendingSync rows are never touched.

import Foundation
import SwiftData

enum StorePrune {
    static let retentionDays = 30

    /// Runs after every queue drain. Cheap when there's nothing to prune.
    @discardableResult
    @MainActor
    static func pruneSyncedKnocks(context: ModelContext,
                                  olderThanDays days: Int = retentionDays,
                                  now: Date = Date()) -> Int {
        guard let cutoff = Calendar.current.date(byAdding: .day, value: -days, to: now) else { return 0 }
        let synced = Knock.SyncStatus.synced.rawValue
        let descriptor = FetchDescriptor<Knock>(
            predicate: #Predicate { $0.syncStatusRaw == synced && $0.capturedAt < cutoff }
        )
        guard let stale = try? context.fetch(descriptor), !stale.isEmpty else { return 0 }
        for knock in stale {
            for path in [knock.photoLocalPath, knock.signatureLocalPath].compactMap({ $0 }) {
                try? FileManager.default.removeItem(atPath: path)
            }
            context.delete(knock)
        }
        try? context.save()
        return stale.count
    }
}
