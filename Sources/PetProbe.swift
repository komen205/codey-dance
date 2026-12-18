import AppKit
import SQLite3

struct Anchor: Decodable, Equatable {
    let x: CGFloat
    let y: CGFloat

    var point: CGPoint { CGPoint(x: x, y: y) }

}

/// Read only the visibility flag and position of the floating pet. No chat
/// titles, messages, screen pixels or other settings are needed.
enum PetSettings {
    case unavailable
    case hidden
    case visible(Anchor)

    static func read() -> Self {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let url = home.appendingPathComponent(".codex/.codex-global-state.sqlite")
        guard FileManager.default.fileExists(atPath: url.path) else { return .unavailable }
        var database: OpaquePointer?
        let result = sqlite3_open_v2(url.path, &database, SQLITE_OPEN_READONLY, nil)
        defer { sqlite3_close(database) }
        guard result == SQLITE_OK else { return .unavailable }
        sqlite3_busy_timeout(database, 40)
        let query = """
            SELECT key, value FROM settings
            WHERE scope = 'global'
              AND key IN ('electron-avatar-overlay-open','electron-avatar-overlay-bounds')
            """
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        guard sqlite3_prepare_v2(database, query, -1, &statement, nil) == SQLITE_OK else {
            return .unavailable
        }
        var visible: Bool?
        var anchor: Anchor?
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let name = sqlite3_column_text(statement, 0),
                  let data = sqlite3_column_text(statement, 1) else { continue }
            let value = String(cString: data)
            if String(cString: name) == "electron-avatar-overlay-open" {
                visible = Bool(value)
            } else {
                anchor = try? JSONDecoder().decode(Anchor.self, from: Data(value.utf8))
            }
        }
        if visible == false { return .hidden }
        guard visible == true, let anchor else { return .unavailable }
        return .visible(anchor)
    }
}

struct PanelInfo {
    let pid: pid_t
    let id: CGWindowID
    let layer: Int
    let frame: CGRect

    static func candidate(_ panels: [PanelInfo], for anchor: Anchor) -> PanelInfo? {
        // ChatGPT's transparent floating window is much larger than its
        // visible mascot. Exclude normal windows, menus and unrelated panels.
        let matching = panels.filter { panel in
            panel.layer == Int(CGWindowLevelForKey(.floatingWindow))
                && panel.frame.width >= 70 && panel.frame.height >= 70
                && panel.frame.insetBy(dx: -35, dy: -35).contains(anchor.point)
        }
        return matching.count == 1 ? matching.first : nil
    }

    static func current(for anchor: Anchor) -> PanelInfo? {
        let apps = NSRunningApplication.runningApplications(withBundleIdentifier: "com.openai.codex")
        let pids = Set(apps.map(\.processIdentifier))
        guard !pids.isEmpty else { return nil }
        let options: CGWindowListOption = [.excludeDesktopElements, .optionOnScreenOnly]
        guard let rows = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]]
        else { return nil }
        let panels = rows.compactMap { row -> PanelInfo? in
            guard let pid = row[kCGWindowOwnerPID as String] as? pid_t, pids.contains(pid),
                  let id = row[kCGWindowNumber as String] as? CGWindowID,
                  let layer = row[kCGWindowLayer as String] as? Int,
                  let raw = row[kCGWindowBounds as String] as? [String: Any],
                  let frame = CGRect(dictionaryRepresentation: raw as CFDictionary)
            else { return nil }
            return PanelInfo(pid: pid, id: id, layer: layer, frame: frame)
        }
        return candidate(panels, for: anchor)
    }
}
