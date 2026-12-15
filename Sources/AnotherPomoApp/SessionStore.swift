import Foundation
import SQLite3

enum SessionStatus: Int64 {
    case running, completed, stopped, interrupted, quit
    var label: String {
        switch self {
        case .running: "Running"
        case .completed: "Completed"
        case .stopped: "Stopped"
        case .interrupted: "Interrupted"
        case .quit: "Quit"
        }
    }
}

struct SessionRecord: Identifiable {
    let id: Int64
    let startedAt: Date
    let offset: Int
    let presetName: String
    let plannedSeconds: Int
    let elapsedSeconds: Int
    let status: SessionStatus
    let automatic: Bool
    var completed: Bool { status == .completed }
}

final class SessionStore {
    static let location = URL.applicationSupportDirectory
        .appending(path: "AnotherPomoApp/history.sqlite")

    private let db: OpaquePointer
    private struct Failure: LocalizedError {
        let message: String
        var errorDescription: String? { message }
    }

    static func errorMessage(for error: Error) -> String {
        if let failure = error as? Failure { return failure.message }
        return "Check available disk space and folder permissions. Error \((error as NSError).code)."
    }

    init(url: URL?, readOnly: Bool = false) throws {
        if let url, !readOnly {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
        }
        var handle: OpaquePointer?
        let flags = readOnly ? SQLITE_OPEN_READONLY : SQLITE_OPEN_CREATE | SQLITE_OPEN_READWRITE
        guard sqlite3_open_v2(url?.path ?? ":memory:", &handle, flags, nil) == SQLITE_OK,
              let handle else {
            sqlite3_close(handle)
            throw Failure(message: "Could not open the local session database.")
        }
        db = handle
        sqlite3_busy_timeout(db, 1500)
        guard !readOnly else { return }
        try execute("PRAGMA journal_mode=WAL")
        try execute("""
            BEGIN IMMEDIATE;
            CREATE TABLE IF NOT EXISTS sessions (
              id INTEGER PRIMARY KEY, started REAL NOT NULL, utc_offset INTEGER NOT NULL,
              kind INTEGER NOT NULL, planned INTEGER NOT NULL, elapsed INTEGER,
              status INTEGER NOT NULL DEFAULT 0, automatic INTEGER NOT NULL
            );
            CREATE TABLE IF NOT EXISTS totals (
              id INTEGER PRIMARY KEY, starts INTEGER, completions INTEGER, seconds INTEGER,
              last_start REAL, last_plan INTEGER
            );
            INSERT OR IGNORE INTO totals VALUES(1,0,0,0,NULL,NULL);
            CREATE TRIGGER IF NOT EXISTS on_start AFTER INSERT ON sessions BEGIN
              UPDATE totals SET starts=starts+1,last_start=NEW.started,last_plan=NEW.planned;
            END;
            CREATE TRIGGER IF NOT EXISTS on_finish AFTER UPDATE OF status ON sessions
              WHEN OLD.status=0 AND NEW.status IN (1,2,4) BEGIN
              UPDATE totals SET seconds=seconds+NEW.elapsed,completions=completions+(NEW.status=1);
            END;
            COMMIT;
            """)
    }

    deinit { sqlite3_close(db) }

    private var failure: Failure { Failure(message: String(cString: sqlite3_errmsg(db))) }

    private func execute(_ sql: String) throws {
        guard sqlite3_exec(db, sql, nil, nil, nil) == SQLITE_OK else { throw failure }
    }

    private func query(_ sql: String, row: (OpaquePointer) throws -> Void) throws {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK, let statement else { throw failure }
        defer { sqlite3_finalize(statement) }
        while true {
            switch sqlite3_step(statement) {
            case SQLITE_ROW: try row(statement)
            case SQLITE_DONE: return
            default: throw failure
            }
        }
    }

    func recover() throws {
        // A row left open by an abnormal exit has no reliable end time.
        try execute("UPDATE sessions SET status=3 WHERE status=0")
    }

    func begin(at date: Date, preset: Preset, automatic: Bool) throws -> Int64 {
        let kind = preset.name == "Long Break" ? 2 : (preset.name == "Break" ? 1 : 0)
        let offset = TimeZone.current.secondsFromGMT(for: date)
        try execute("""
            INSERT INTO sessions(started,utc_offset,kind,planned,automatic)
            VALUES(\(date.timeIntervalSince1970),\(offset),\(kind),\(preset.minutes * 60),\(automatic ? 1 : 0))
            """)
        return sqlite3_last_insert_rowid(db)
    }

    func finish(_ id: Int64, elapsed: Int, status: SessionStatus) throws {
        try execute("UPDATE sessions SET elapsed=\(elapsed), status=\(status.rawValue) WHERE id=\(id) AND status=0")
        guard sqlite3_changes(db) == 1 else { throw Failure(message: "Could not update the current session.") }
    }

    func summary() throws -> (AllTimeStats, LastSession?) {
        var stats = AllTimeStats()
        var last: LastSession?
        try query("SELECT starts,completions,seconds,last_start,last_plan FROM totals WHERE id=1") { row in
            stats = AllTimeStats(startedCount: Int(sqlite3_column_int64(row, 0)),
                                 completedCount: Int(sqlite3_column_int64(row, 1)),
                                 elapsedSeconds: Int(sqlite3_column_int64(row, 2)))
            if sqlite3_column_type(row, 3) != SQLITE_NULL {
                last = LastSession(startedAt: Date(timeIntervalSince1970: sqlite3_column_double(row, 3)),
                                   plannedSeconds: Int(sqlite3_column_int64(row, 4)))
            }
        }
        return (stats, last)
    }

    private func records(recent: Bool, _ visit: (SessionRecord) throws -> Void) throws {
        let order = recent ? "WHERE status<>0 ORDER BY id DESC LIMIT 10" : "ORDER BY id"
        try query("SELECT id,started,utc_offset,kind,planned,elapsed,status,automatic FROM sessions " + order) { row in
            let kind = sqlite3_column_int(row, 3)
            guard let status = SessionStatus(rawValue: sqlite3_column_int64(row, 6)) else { throw failure }
            try visit(SessionRecord(
                id: sqlite3_column_int64(row, 0),
                startedAt: Date(timeIntervalSince1970: sqlite3_column_double(row, 1)),
                offset: Int(sqlite3_column_int(row, 2)),
                presetName: kind == 2 ? "Long Break" : (kind == 1 ? "Break" : "Focus"),
                plannedSeconds: Int(sqlite3_column_int(row, 4)),
                elapsedSeconds: Int(sqlite3_column_int(row, 5)),
                status: status, automatic: sqlite3_column_int(row, 7) != 0))
        }
    }

    func recent() throws -> [SessionRecord] {
        var rows = [SessionRecord]()
        try records(recent: true) { rows.append($0) }
        return rows
    }

    func clearRecent() throws {
        try execute("DELETE FROM sessions WHERE id IN (SELECT id FROM sessions WHERE status<>0 ORDER BY id DESC LIMIT 10)")
    }

    func clearAll() throws {
        do {
            try execute("""
                BEGIN IMMEDIATE;
                DELETE FROM sessions WHERE status<>0;
                UPDATE totals SET starts=(SELECT count(*) FROM sessions),completions=0,seconds=0,
                  last_start=(SELECT started FROM sessions),last_plan=(SELECT planned FROM sessions);
                COMMIT;
                """)
        } catch {
            try? execute("ROLLBACK")
            throw error
        }
    }

    // Stream a consistent SQLite snapshot without retaining the archive in memory.
    func export(to destination: URL, activeSeconds: Int) throws {
        let directory = try FileManager.default.url(for: .itemReplacementDirectory, in: .userDomainMask,
                                                     appropriateFor: destination, create: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let temp = directory.appending(path: "History.csv")
        try Data("Date,Start,End,UTC Offset,Mode,Break Type,Planned Seconds,Actual Seconds,Status,Start Type\r\n".utf8)
            .write(to: temp)
        let file = try FileHandle(forWritingTo: temp)
        try file.seekToEnd()
        var buffer = Data()
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd,HH:mm:ss"
        try records(recent: false) { record in
            let start = record.startedAt.addingTimeInterval(Double(record.offset))
            let offset = abs(record.offset)
            let zone = String(format: "UTC%@%02d:%02d", record.offset < 0 ? "-" : "+", offset / 3600, offset / 60 % 60)
            let focus = record.presetName == "Focus"
            let subtype = focus ? "" : (record.presetName == "Long Break" ? "Long" : "Short")
            let actual = record.status == .running ? activeSeconds : record.elapsedSeconds
            let end = record.status == .running || record.status == .interrupted ? "" :
                formatter.string(from: start.addingTimeInterval(Double(actual))).replacingOccurrences(of: ",", with: " ")
            let fields = [formatter.string(from: start), end, zone, focus ? "Focus" : "Break", subtype,
                          String(record.plannedSeconds), record.status == .interrupted ? "" : String(actual),
                          record.status.label, record.automatic ? "Automatic" : "Manual"]
            buffer.append(contentsOf: (fields.joined(separator: ",") + "\r\n").utf8)
            if buffer.count >= 65536 {
                try file.write(contentsOf: buffer)
                buffer.removeAll(keepingCapacity: true)
            }
        }
        try file.write(contentsOf: buffer)
        try file.close()
        if FileManager.default.fileExists(atPath: destination.path) {
            _ = try FileManager.default.replaceItemAt(destination, withItemAt: temp)
        } else {
            try FileManager.default.moveItem(at: temp, to: destination)
        }
    }
}
