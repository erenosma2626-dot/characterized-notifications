import CNCore
import CSQLite
import Foundation

public enum DatabaseError: Error, Equatable { case noAccess, unreadable(String) }

/// macOS bildirim veritabanını okur. Özgün dosyaya dokunmaz: üçlü geçici klasöre kopyalanır, kopya açılır (FR-2).
public struct NotificationDatabase: Sendable {
    public static let appleEpoch: TimeInterval = 978_307_200
    public static var systemPath: String {
        NSHomeDirectory() + "/Library/Group Containers/group.com.apple.usernoted/db2/db"
    }
    public let path: String
    public init(path: String = NotificationDatabase.systemPath) { self.path = path }

    public func lastId() throws -> Int64 {
        try withCopy { db in try query(db, "SELECT COALESCE(MAX(rec_id), 0) FROM record", bind: []) { sqlite3_column_int64($0, 0) }.first ?? 0 }
    }

    public func count() throws -> Int64 {
        try withCopy { db in try query(db, "SELECT COUNT(*) FROM record", bind: []) { sqlite3_column_int64($0, 0) }.first ?? 0 }
    }

    /// `after`dan sonra gelen kayıtlar, eskiden yeniye. Çözülemeyen kayıtlar da `lastId`'yi ilerletir.
    public func read(after: Int64, limit: Int = 50) throws -> (notifications: [CNNotification], lastId: Int64) {
        try withCopy { db in
            let sql = "SELECT r.rec_id, a.identifier, r.data, r.delivered_date FROM record r JOIN app a ON r.app_id = a.app_id WHERE r.rec_id > ? ORDER BY r.rec_id LIMIT ?"
            var last = after
            let rows = try query(db, sql, bind: [after, Int64(limit)]) { st -> CNNotification? in
                let id = sqlite3_column_int64(st, 0)
                last = max(last, id)
                guard let app = sqlite3_column_text(st, 1).map({ String(cString: $0) }), let blob = sqlite3_column_blob(st, 2) else { return nil }
                let data = Data(bytes: blob, count: Int(sqlite3_column_bytes(st, 2)))
                return Self.decode(data, recId: id, appId: app, delivered: sqlite3_column_double(st, 3))
            }
            return (rows.compactMap { $0 }.sorted(by: CNNotification.earlier), last)
        }
    }

    static func decode(_ data: Data, recId: Int64, appId: String, delivered: Double) -> CNNotification? {
        guard let root = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let req = root["req"] as? [String: Any] else { return nil }
        let (sender, group, unknown) = TitleParser.parse(title: req["titl"] as? String, subtitle: req["subt"] as? String)
        let time = (root["date"] as? Double) ?? delivered
        return CNNotification(recId: recId, appId: appId.lowercased(), sender: sender, group: group, isUnknownContact: unknown,
                              body: (req["body"] as? String) ?? "", deliveredAt: Date(timeIntervalSince1970: time + Self.appleEpoch))
    }

    private func withCopy<T>(_ body: (OpaquePointer) throws -> T) throws -> T {
        let fm = FileManager.default
        guard fm.isReadableFile(atPath: path) else { throw DatabaseError.noAccess }
        let dir = fm.temporaryDirectory.appendingPathComponent("cn-\(UUID().uuidString)")
        try fm.createDirectory(at: dir, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        defer { try? fm.removeItem(at: dir) }
        for suffix in ["", "-wal", "-shm"] where fm.fileExists(atPath: path + suffix) {
            do { try fm.copyItem(atPath: path + suffix, toPath: dir.appendingPathComponent("db" + suffix).path) }
            catch { if suffix.isEmpty { throw DatabaseError.noAccess } }
        }
        var db: OpaquePointer?
        // Kopya yazılabilir açılır: SQLite -wal içeriğini ancak böyle güvenle birleştirebilir
        guard sqlite3_open_v2(dir.appendingPathComponent("db").path, &db, SQLITE_OPEN_READWRITE, nil) == SQLITE_OK, let db else {
            sqlite3_close(db)
            throw DatabaseError.unreadable("açılamadı")
        }
        defer { sqlite3_close(db) }
        return try body(db)
    }

    private func query<T>(_ db: OpaquePointer, _ sql: String, bind: [Int64], _ row: (OpaquePointer) -> T) throws -> [T] {
        var st: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &st, nil) == SQLITE_OK, let st else { throw DatabaseError.unreadable(String(cString: sqlite3_errmsg(db))) }
        defer { sqlite3_finalize(st) }
        for (i, v) in bind.enumerated() { sqlite3_bind_int64(st, Int32(i + 1), v) }
        var out: [T] = []
        while true {
            let rc = sqlite3_step(st)
            if rc == SQLITE_ROW { out.append(row(st)) } else if rc == SQLITE_DONE { return out } else { throw DatabaseError.unreadable(String(cString: sqlite3_errmsg(db))) }
        }
    }
}

/// Veritabanı değiştikçe yeni bildirimleri verir. Dosya imzasına (boyut + değişim zamanı) bakmak kopyalamaktan çok daha ucuzdur;
/// kopya yalnızca gerçekten bir şey değiştiyse alınır.
public actor NotificationWatcher {
    public enum Event: Sendable { case access(Bool), notifications([CNNotification]), failure(String) }
    private let database: NotificationDatabase
    private let interval: Duration
    private var lastId: Int64?
    private var signature = ""
    private var hadAccess: Bool?
    private var failures = 0

    public init(database: NotificationDatabase = .init(), interval: Duration = .milliseconds(400), startAfter: Int64? = nil) {
        self.database = database
        self.interval = interval
        self.lastId = startAfter
    }

    public func run(_ handler: @Sendable (Event) async -> Void) async {
        while !Task.isCancelled {
            for event in poll() { await handler(event) }
            try? await Task.sleep(for: hadAccess == false ? .seconds(1) : interval)
        }
    }

    public func poll() -> [Event] {
        var events: [Event] = []
        func access(_ ok: Bool) { if hadAccess != ok { hadAccess = ok; events.append(.access(ok)) } }
        let now = currentSignature()
        if now == signature, hadAccess == true { return [] }
        do {
            // İlk açılışta geçmiş okunmaz: sadece nereden başlanacağı öğrenilir (FR-6)
            guard let from = lastId else {
                lastId = try database.lastId()
                access(true)
                signature = now
                return events
            }
            let (found, last) = try database.read(after: from)
            access(true)
            failures = 0
            signature = now
            // Veritabanı sıfırlandıysa (kimlikler geri gittiyse) baştan konumlan
            if found.isEmpty, last == from, try database.lastId() < from { lastId = try database.lastId() } else { lastId = last }
            if found.count >= 50 { signature = "" }
            if !found.isEmpty { events.append(.notifications(found)) }
        } catch DatabaseError.noAccess {
            access(false)
        } catch {
            failures += 1
            if failures == 3 { events.append(.failure("\(error)")) }
        }
        return events
    }

    private func currentSignature() -> String {
        ["", "-wal"].map { suffix in
            let a = try? FileManager.default.attributesOfItem(atPath: database.path + suffix)
            return "\(a?[.size] ?? 0)/\((a?[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0)"
        }.joined(separator: "|")
    }
}
