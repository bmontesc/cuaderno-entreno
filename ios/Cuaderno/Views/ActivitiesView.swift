import Charts
import MapKit
import SwiftUI

/// Actividades descargadas de COROS, con el detalle de cada una.
struct ActivitiesView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        NavigationStack {
            Screen {
                HStack {
                    Text("Actividades").font(Theme.display(30))
                    Spacer()
                    if model.corosEmail != nil {
                        Button { Task { await model.syncCoros(force: true) } } label: {
                            Image(systemName: "arrow.clockwise").frame(width: 44, height: 44)
                        }
                        .disabled(model.corosSyncing)
                        .accessibilityLabel("Descargar de COROS")
                    }
                }
                if !model.corosMessage.isEmpty { Text(model.corosMessage).font(.footnote).foregroundStyle(Theme.muted) }
                if model.data.activities.isEmpty {
                    Text(model.corosEmail == nil
                         ? "Conecta tu cuenta de COROS en Ajustes para ver aquí tus carreras y salidas en bici."
                         : "Aún no hay actividades descargadas.")
                        .foregroundStyle(Theme.muted)
                }
                ForEach(model.data.activities) { a in
                    NavigationLink { ActivityDetailView(activity: a) } label: { ActivityRow(activity: a) }
                        .buttonStyle(.plain)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
        }
    }
}

private struct ActivityRow: View {
    var activity: Activity

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: activity.symbol).font(.title2).frame(width: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(activity.title).bold()
                Text(Format.date(activity.date)).font(.footnote).foregroundStyle(Theme.muted)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(ActivityText.main(activity)).font(Theme.display(19)).monospacedDigit()
                Text(ActivityText.secondary(activity)).font(.footnote).foregroundStyle(Theme.muted).monospacedDigit()
            }
            Image(systemName: "chevron.right").foregroundStyle(Theme.muted)
        }
        .card()
    }
}

enum ActivityText {
    static func main(_ a: Activity) -> String {
        a.distanceKm.map { "\(Format.decimal($0)) km" } ?? Format.duration(a.seconds)
    }

    static func secondary(_ a: Activity) -> String {
        var parts = [Format.duration(a.seconds)]
        if a.sport == .run, let p = a.pace { parts.append("\(Format.duration(Int(p)))/km") }
        if let hr = a.avgHR { parts.append("\(hr) ppm") }
        return parts.joined(separator: " · ")
    }
}

/// Mapa del recorrido, parciales con FC por km y tiempo en zonas.
struct ActivityDetailView: View {
    @Environment(AppModel.self) private var model
    var activity: Activity

    var body: some View {
        let detail = model.detail(activity)
        Screen {
            VStack(alignment: .leading, spacing: 4) {
                Eyebrow(text: Format.date(activity.date))
                Text(activity.title).font(Theme.display(30))
                Text("\(ActivityText.main(activity)) · \(ActivityText.secondary(activity))").monospacedDigit()
            }
            if let track = detail?.track, track.count >= 2 { RouteMap(track: track) }
            if let splits = detail?.splits, !splits.isEmpty { SplitsTable(splits: splits) }
            if let zones = detail?.zones, !zones.isEmpty { ZonesChart(zones: zones) }
            if detail == nil {
                Text("Sin detalle descargado (solo se baja el de carreras y bici).").font(.subheadline).foregroundStyle(Theme.muted)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct RouteMap: View {
    var track: [[Double]]

    var body: some View {
        let coords = track.map { CLLocationCoordinate2D(latitude: $0[0], longitude: $0[1]) }
        Map(initialPosition: .automatic) {
            MapPolyline(coordinates: coords).stroke(Theme.accent, lineWidth: 4)
            Annotation("Salida", coordinate: coords[0]) { Circle().fill(Theme.done).frame(width: 12, height: 12) }
        }
        .frame(height: 260)
        .clipShape(.rect(cornerRadius: 12))
        .accessibilityLabel("Mapa del recorrido")
    }
}

private struct SplitsTable: View {
    var splits: [ActivityDetail.Split]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Parciales").font(Theme.display(22))
            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
                GridRow {
                    Text("KM").gridColumnAlignment(.leading)
                    Text("RITMO").gridColumnAlignment(.trailing)
                    Text("FC").gridColumnAlignment(.trailing)
                }
                .font(.caption).foregroundStyle(Theme.muted)
                ForEach(splits) { s in
                    GridRow {
                        Text(s.meters >= 990 ? "\(s.index)" : "\(s.index) (\(Int(s.meters)) m)")
                        Text(s.pace.map { Format.duration(Int($0)) } ?? "—")
                        Text(s.avgHR.map { "\($0)" } ?? "—")
                    }
                    .monospacedDigit()
                }
            }
            let hr = splits.compactMap { s in s.avgHR.map { (s.index, $0) } }
            if hr.count > 1 {
                Chart(hr, id: \.0) { p in
                    LineMark(x: .value("Km", p.0), y: .value("FC", p.1))
                }
                .chartYScale(domain: .automatic(includesZero: false))
                .frame(height: 120)
            }
        }
        .card()
    }
}

private struct ZonesChart: View {
    var zones: [ActivityDetail.ZoneTime]

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Tiempo en zonas").font(Theme.display(22))
            Chart(zones) { z in
                BarMark(x: .value("Minutos", z.seconds / 60), y: .value("Zona", "Z\(z.zone)"))
                    .foregroundStyle(Theme.accent)
                    .annotation(position: .trailing) { Text(Format.duration(Int(z.seconds))).font(.caption2) }
            }
            .frame(height: 170)
        }
        .card()
    }
}
