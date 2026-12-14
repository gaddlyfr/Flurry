import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        VStack(alignment: .leading, spacing: Theme.Spacing.l) {
            AppHeader("Flurry", subtitle: "Na ekranie pada to, co za oknem")
                .padding(.bottom, Theme.Spacing.xs)

            VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                PanelHeader("Efekty", symbol: "cloud.snow")
                ControlRow("Gdzie pokazywać",
                           subtitle: model.placement == .aboveWindows ? "Na oknach — po całym ekranie" : "Tylko na pulpicie — pod oknami i ikonami") {
                    PillPicker(selection: $model.placement,
                               options: EffectPlacement.allCases.map { (value: $0, title: Text($0.title)) },
                               fullWidth: false)
                }
                Hairline()
                ToggleRow("Ukrywaj nad aplikacjami na pełnym ekranie", subtitle: "Filmy, gry i prezentacje zostają czyste.",
                          isOn: $model.hideInFullScreen)
                    .disabled(model.placement == .desktopOnly)
                Hairline()
                ToggleRow("Wstrzymuj, gdy Mac pracuje na baterii", isOn: $model.pauseOnBattery)
                Hairline()
                ToggleRow("Efekty pory roku", subtitle: "Jesienne liście przy wietrze, refleksy w słoneczny dzień.",
                          isOn: $model.seasonalEffects)
                Text("Efekty zawsze wstrzymują się w trybie niskiego zużycia energii i gdy ekran śpi. Nie blokują klikania — przechodzą przez nie wszystkie kliknięcia.")
                    .font(.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .card()

            VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                PanelHeader("Ogólne", symbol: "gearshape")
                ToggleRow("Uruchamiaj Flurry po zalogowaniu", subtitle: "Pogoda odświeża się co 15 minut i po wybudzeniu Maca.",
                          isOn: Binding(
                              get: { model.launchAtLogin },
                              set: { model.setLaunchAtLogin($0) }
                          ))
            }
            .card()

            VStack(alignment: .leading, spacing: Theme.Spacing.m) {
                PanelHeader("Aktualizacje", symbol: "arrow.down.circle")
                UpdateSettingsSection(checker: model.updates)
            }
            .card()

            Text("Dane pogodowe: Open-Meteo.com (CC BY 4.0). Bez telemetrii — aplikacja łączy się tylko z Open-Meteo oraz z GitHubem, żeby sprawdzić aktualizacje (można wyłączyć).")
                .font(.caption)
                .foregroundStyle(Theme.Colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Theme.Spacing.xl)
        .frame(width: 520)
        .background(AuroraBackground())
        .tint(Theme.Colors.accent)
    }
}
