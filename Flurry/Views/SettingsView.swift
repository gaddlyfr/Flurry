import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        VStack(alignment: .leading, spacing: Theme.Spacing.l) {
            HStack(spacing: Theme.Spacing.s) {
                Image(systemName: "snowflake")
                    .font(.largeTitle.weight(.semibold))
                    .foregroundStyle(Theme.accentGradient)
                VStack(alignment: .leading) {
                    Text("Flurry").font(.largeTitle.weight(.bold)).foregroundStyle(Theme.Colors.textPrimary)
                    Text("Na ekranie pada to, co za oknem").foregroundStyle(Theme.Colors.textSecondary)
                }
            }

            VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                Label("Efekty", systemImage: "cloud.snow").font(.headline)
                Picker("Gdzie pokazywać", selection: $model.placement) {
                    Text("Na oknach — po całym ekranie").tag(EffectPlacement.aboveWindows)
                    Text("Tylko na pulpicie — pod oknami i ikonami").tag(EffectPlacement.desktopOnly)
                }
                .pickerStyle(.radioGroup)
                Toggle("Ukrywaj nad aplikacjami na pełnym ekranie (filmy, gry)", isOn: $model.hideInFullScreen)
                    .disabled(model.placement == .desktopOnly)
                Toggle("Wstrzymuj, gdy Mac pracuje na baterii", isOn: $model.pauseOnBattery)
                Toggle("Efekty pory roku (jesienne liście przy wietrze, refleksy w słoneczny dzień)", isOn: $model.seasonalEffects)
                Text("Efekty zawsze wstrzymują się w trybie niskiego zużycia energii i gdy ekran śpi. Nie blokują klikania — przechodzą przez nie wszystkie kliknięcia.")
                    .font(.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .card()

            VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                Label("Ogólne", systemImage: "gearshape").font(.headline)
                Toggle("Uruchamiaj Flurry po zalogowaniu", isOn: Binding(
                    get: { model.launchAtLogin },
                    set: { model.setLaunchAtLogin($0) }
                ))
                Text("Pogoda odświeża się co 15 minut i po wybudzeniu Maca.")
                    .font(.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }
            .card()

            VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                Label("Aktualizacje", systemImage: "arrow.down.circle").font(.headline)
                UpdateSettingsSection(checker: model.updates)
            }
            .card()

            Text("Dane pogodowe: Open-Meteo.com (CC BY 4.0). Bez telemetrii — aplikacja łączy się tylko z Open-Meteo oraz z GitHubem, żeby sprawdzić aktualizacje (można wyłączyć).")
                .font(.caption)
                .foregroundStyle(Theme.Colors.textSecondary)
        }
        .padding(Theme.Spacing.xl)
        .frame(width: 500)
        .background(Theme.Colors.background)
        .tint(Theme.Colors.accent)
    }
}
