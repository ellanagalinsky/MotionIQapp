import Foundation
#if canImport(UIKit)
import UIKit
#endif

/// A signed-in person's programmes on this device.
///
/// The server row (`user_programs.payload`) is the copy every device reads.
/// This is the copy that survives a gym with no signal: every change is
/// written here first, the programmes whose changes have not reached the
/// server yet are remembered as unsent, and so are deletes that are still
/// owed. On the next launch the two copies are reconciled
/// (`ProgramSync.reconcile`) and what is owed is sent.
///
/// One file per programme, so finishing a workout rewrites one programme and
/// not all of them. Guests have no store: their programmes live in memory,
/// as the app tells them.
struct ProgramStore {

    /// What is owed to the server, and the order the programmes are shown in.
    struct State: Codable, Equatable {
        var order: [UUID] = []
        var unsent: Set<UUID> = []
        var deletes: Set<UUID> = []
    }

    let directory: URL

    /// - Parameter root: the folder that holds every account's store. The
    ///   app's Application Support folder unless a test passes its own.
    init(userID: String, root: URL? = nil) {
        let base = root ?? FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("MotionIQ/Programs", isDirectory: true)
        directory = base.appendingPathComponent(userID.lowercased(), isDirectory: true)
    }

    // The same date format as the server payload, so a programme reads back
    // identical from either copy.
    static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    private var stateURL: URL { directory.appendingPathComponent("state.json") }

    private func url(for id: UUID) -> URL {
        directory.appendingPathComponent("\(id.uuidString.lowercased()).json")
    }

    /// The programmes on this device, in the order they were shown, and what
    /// is still owed to the server. A file that no longer reads is skipped.
    func load() -> (programs: [Program], state: State) {
        let state = (try? Data(contentsOf: stateURL))
            .flatMap { try? Self.decoder.decode(State.self, from: $0) } ?? State()
        let programs = state.order.compactMap { id in
            (try? Data(contentsOf: url(for: id))).flatMap { try? Self.decoder.decode(Program.self, from: $0) }
        }
        return (programs, state)
    }

    func save(_ program: Program) {
        guard let data = try? Self.encoder.encode(program) else { return }
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try? data.write(to: url(for: program.id), options: .atomic)
    }

    func remove(_ id: UUID) {
        try? FileManager.default.removeItem(at: url(for: id))
    }

    func save(_ state: State) {
        guard let data = try? Self.encoder.encode(state) else { return }
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try? data.write(to: stateURL, options: .atomic)
    }

    /// Removes this account's programmes from the device.
    func removeAll() {
        try? FileManager.default.removeItem(at: directory)
    }
}

/// How the device's copy and the server's copy of a person's programmes are
/// brought together.
enum ProgramSync {

    struct Plan: Equatable {
        /// What the app should show, newest first.
        var programs: [Program]
        /// Programmes whose device copy has to be sent.
        var send: Set<UUID>
        /// Deletes still owed to the server.
        var delete: Set<UUID>
    }

    /// - A programme with unsent changes keeps the device's copy, whatever
    ///   the server has: the device's is the newer one.
    /// - Every other programme takes the server's copy.
    /// - A programme only on the device is new if it is unsent, and was
    ///   deleted somewhere else if it is not.
    /// - A programme deleted on the device stays deleted until the server
    ///   has been told.
    static func reconcile(local: [Program], unsent: Set<UUID>, deletes: Set<UUID>, remote: [Program]) -> Plan {
        let localByID = Dictionary(local.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var seen: Set<UUID> = []
        var merged: [Program] = []
        for program in remote where !deletes.contains(program.id) && seen.insert(program.id).inserted {
            if unsent.contains(program.id), let mine = localByID[program.id] {
                merged.append(mine)
            } else {
                merged.append(program)
            }
        }
        // New on this device and not sent yet: newest first, ahead of the rest
        let created = local.filter { unsent.contains($0.id) && !deletes.contains($0.id) && !seen.contains($0.id) }
        let programs = created + merged
        let ids = Set(programs.map(\.id))
        return Plan(programs: programs, send: unsent.intersection(ids), delete: deletes)
    }
}

/// Where the server's copies of a person's programmes are read and written.
/// The app talks to Supabase; the tests put a stand-in here.
struct ProgramBackend {
    var fetch: (_ userID: String) async throws -> [Program]
    var save: (_ program: Program, _ userID: String) async throws -> Void
    var delete: (_ id: UUID, _ userID: String) async throws -> Void

    static let supabase = ProgramBackend(
        fetch: { try await SupabaseService.fetchUserPrograms(userID: $0) },
        save: { try await SupabaseService.saveUserProgram($0, userID: $1) },
        delete: { try await SupabaseService.deleteUserProgram(id: $0, userID: $1) }
    )
}

/// What an account is still owed when the person signs out. The app's
/// state is cleared at once; this carries the programmes out separately so
/// they can be sent while the session is still valid.
struct ProgramHandover {
    let userID: String
    /// Every programme, in the order shown.
    let programs: [Program]
    /// The ones the server does not have yet.
    let owed: [Program]
    let deletes: Set<UUID>
    var backend = ProgramBackend.supabase
    var root: URL?

    /// Sends what is owed. When all of it arrives, nothing of the account
    /// stays on the device. When some of it does not (no connection), the
    /// device keeps its copy and the next sign-in to this account sends it.
    func settle() async {
        let store = ProgramStore(userID: userID, root: root)
        var unsent: Set<UUID> = []
        var undeleted: Set<UUID> = []
        for program in owed {
            do { try await backend.save(program, userID) }
            catch { unsent.insert(program.id) }
        }
        for id in deletes {
            do { try await backend.delete(id, userID) }
            catch { undeleted.insert(id) }
        }
        if unsent.isEmpty && undeleted.isEmpty {
            store.removeAll()
        } else {
            for program in programs { store.save(program) }
            store.save(ProgramStore.State(order: programs.map(\.id), unsent: unsent, deletes: undeleted))
        }
    }
}

#if canImport(UIKit)
/// A few seconds of running time after the app is left, for a save that is
/// already on its way.
final class BackgroundTask {
    private var id = UIBackgroundTaskIdentifier.invalid

    init(named name: String) {
        id = UIApplication.shared.beginBackgroundTask(withName: name) { [weak self] in
            self?.end()
        }
    }

    func end() {
        guard id != .invalid else { return }
        UIApplication.shared.endBackgroundTask(id)
        id = .invalid
    }
}
#endif
