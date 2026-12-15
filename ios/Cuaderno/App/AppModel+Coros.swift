import Foundation

/// COROS: guardar la cuenta en el llavero, descargar actividades y pasarlas al cuaderno.
extension AppModel {
    static let corosFirstDays = 60
    static let detailsPerSync = 8

    /// Descarga lo nuevo. Sin `force`, como mucho cada 30 minutos.
    func syncCoros(force: Bool = false) async {
        guard let repo, let creds = Keychain().load(), !corosSyncing else { return }
        if !force, let last = corosLastSync, Date().timeIntervalSince(last) < 1800 { return }
        corosSyncing = true
        defer { corosSyncing = false }
        do {
            let n = try await downloadCoros(creds, repo)
            corosLastSync = Date()
            let time = Date().formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))
            corosMessage = "COROS al día (\(time))." + (n > 0 ? " \(n) entrenos apuntados desde el reloj." : "")
        } catch {
            corosMessage = "COROS: \(error.localizedDescription)"
        }
    }

    /// Lista, detalles y registros. Devuelve cuántos entrenos se han rellenado.
    private func downloadCoros(_ c: Keychain.Credentials, _ repo: Repository) async throws -> Int {
        let client = CorosClient(region: c.region, session: corosSession)
        let auth = try await client.login(email: c.email, password: c.password)
        let latest = data.activities.first?.date
        let from = latest.flatMap { Format.day(Format.addDays($0, -2)) }
            ?? Calendar.current.date(byAdding: .day, value: -Self.corosFirstDays, to: Date())!
        let fresh = try await client.activities(auth, from: from, to: Date())
        var byId = Dictionary(data.activities.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        for a in fresh { byId[a.id] = a }
        let all = byId.values.sorted { $0.start > $1.start }
        try write(ActivityFile(activities: all, updatedAt: Format.timestamp()), to: "coros/activities.json")
        let missing = all.filter { ($0.sport == .run || $0.sport == .bike) && repo.read(Self.detailPath($0.id)) == nil }
        for a in missing.prefix(Self.detailsPerSync) {
            try write(try await client.detail(auth, a), to: Self.detailPath(a.id))
        }
        data.activities = all
        let changed = WatchSync.apply(all, to: data, source: "coros")
        for s in changed { try write(s, to: DataWriter.sessionPath(s)) }
        reload()
        return changed.count
    }

    static func detailPath(_ id: String) -> String { "coros/activities/\(id).json" }

    func detail(_ a: Activity) -> ActivityDetail? {
        repo?.read(Self.detailPath(a.id)).flatMap { try? JSONDecoder().decode(ActivityDetail.self, from: $0) }
    }

    /// Prueba el login antes de guardar nada en el llavero.
    func saveCoros(email: String, password: String, region: CorosClient.Region) async {
        do {
            _ = try await CorosClient(region: region, session: corosSession).login(email: email, password: password)
            try Keychain().save(.init(email: email, password: password, region: region))
            corosEmail = email
            await syncCoros(force: true)
        } catch {
            corosMessage = "COROS: \(error.localizedDescription)"
        }
    }

    func forgetCoros() {
        Keychain().delete()
        corosEmail = nil
        corosMessage = "Cuenta de COROS borrada de este iPhone."
    }
}
