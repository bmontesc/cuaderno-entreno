import Foundation

#if HEALTH_YES
import HealthKit

/// Apple Salud: lee los entrenos que guarda el reloj (COROS escribe en Salud)
/// y guarda los entrenos de fuerza terminados en el cuaderno.
struct HealthSync {
    static let isCompiled = true
    private let store = HKHealthStore()

    static var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    /// Pide permiso. iOS enseña los textos de Info.plist, en español.
    func requestAccess() async throws {
        let read: Set<HKObjectType> = [
            HKObjectType.workoutType(), HKQuantityType(.heartRate),
            HKQuantityType(.distanceWalkingRunning), HKQuantityType(.distanceCycling),
        ]
        try await store.requestAuthorization(toShare: [HKObjectType.workoutType()], read: read)
    }

    /// Carreras, bici y fuerza desde `since`, sin contar las que guarda esta app.
    func activities(since: Date) async throws -> [Activity] {
        let types: [HKWorkoutActivityType] = [.running, .cycling, .traditionalStrengthTraining, .functionalStrengthTraining]
        let predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
            HKQuery.predicateForSamples(withStart: since, end: nil),
            NSCompoundPredicate(orPredicateWithSubpredicates: types.map(HKQuery.predicateForWorkouts(with:))),
        ])
        let query = HKSampleQueryDescriptor(predicates: [.workout(predicate)],
                                            sortDescriptors: [SortDescriptor(\.startDate, order: .reverse)])
        let own = HKSource.default().bundleIdentifier
        var out: [Activity] = []
        for w in try await query.result(for: store) where w.sourceRevision.source.bundleIdentifier != own {
            let sport: Activity.Sport = w.workoutActivityType == .running ? .run : w.workoutActivityType == .cycling ? .bike : .strength
            let distance = HKQuantityType(sport == .bike ? .distanceCycling : .distanceWalkingRunning)
            let meters = w.statistics(for: distance)?.sumQuantity()?.doubleValue(for: .meter())
            let hr = try await heartRate(w)
            out.append(HealthMapping.activity(id: w.uuid.uuidString, sport: sport, start: w.startDate,
                                              seconds: w.duration, meters: meters, avgHR: hr.avg, maxHR: hr.max,
                                              source: w.sourceRevision.source.name))
        }
        return out
    }

    private func heartRate(_ w: HKWorkout) async throws -> (avg: Double?, max: Double?) {
        let bpm = HKUnit.count().unitDivided(by: .minute())
        if let s = w.statistics(for: HKQuantityType(.heartRate)), let avg = s.averageQuantity() {
            return (avg.doubleValue(for: bpm), s.maximumQuantity()?.doubleValue(for: bpm))
        }
        let samples = HKSamplePredicate.quantitySample(
            type: HKQuantityType(.heartRate), predicate: HKQuery.predicateForSamples(withStart: w.startDate, end: w.endDate))
        let stats = try await HKStatisticsQueryDescriptor(predicate: samples, options: [.discreteAverage, .discreteMax])
            .result(for: store)
        return (stats?.averageQuantity()?.doubleValue(for: bpm), stats?.maximumQuantity()?.doubleValue(for: bpm))
    }

    /// Guarda un entreno de fuerza, de la hora de empezar a la de terminar.
    func saveStrength(start: Date, end: Date) async throws {
        let config = HKWorkoutConfiguration()
        config.activityType = .traditionalStrengthTraining
        config.locationType = .indoor
        let builder = HKWorkoutBuilder(healthStore: store, configuration: config, device: .local())
        try await builder.beginCollection(at: start)
        try await builder.endCollection(at: end)
        _ = try await builder.finishWorkout()
    }
}
#else
/// Compilada sin Apple Salud (HEALTHKIT = NO en project.yml).
struct HealthSync {
    static let isCompiled = false
    static var isAvailable: Bool { false }
    func requestAccess() async throws {}
    func activities(since: Date) async throws -> [Activity] { [] }
    func saveStrength(start: Date, end: Date) async throws {}
}
#endif
