import SwiftUI

struct MenuView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openSettings) private var openSettings
    @State private var choosingCity = false

    var body: some View {
        @Bindable var model = model
        VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            HStack(spacing: Theme.Spacing.s) {
                Image(systemName: "snowflake")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(Theme.accentGradient)
                Text("Flurry")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Theme.Colors.textPrimary)
                Spacer()
            }

            UpdateBanner(checker: model.updates)

            if model.city == nil || choosingCity {
                CitySearchView { city in
                    model.select(city)
                    choosingCity = false
                }
            } else {
                weatherCard
                effectsCard(model: model)
            }

            if let error = model.errorMessage {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(Theme.Colors.warning)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: Theme.Spacing.m) {
                if model.city != nil {
                    Button(choosingCity ? "Anuluj" : "Zmień miasto") { choosingCity.toggle() }
                }
                Spacer()
                Button {
                    openSettings()
                    NSApp.activate(ignoringOtherApps: true)
                } label: { Image(systemName: "gearshape") }
                    .help(Text("Ustawienia"))
                    .accessibilityLabel(Text("Ustawienia"))
                    .keyboardShortcut(",")
                Button {
                    model.shutdown()
                    NSApp.terminate(nil)
                } label: { Image(systemName: "power") }
                    .help(Text("Zakończ"))
                    .accessibilityLabel(Text("Zakończ"))
                    .keyboardShortcut("q")
            }
            .buttonStyle(.borderless)
            .foregroundStyle(Theme.Colors.textSecondary)
        }
        .padding(Theme.Spacing.l)
        .frame(width: 340)
        .background(Theme.Colors.background)
        .tint(Theme.Colors.accent)
    }

    @ViewBuilder
    private var weatherCard: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(model.city?.name ?? "")
                        .font(.headline)
                        .foregroundStyle(Theme.Colors.textPrimary)
                    if let weather = model.weather {
                        Text(weather.condition.title)
                            .foregroundStyle(Theme.Colors.textSecondary)
                    }
                }
                Spacer()
                if let weather = model.weather {
                    HStack(spacing: Theme.Spacing.s) {
                        Image(systemName: weather.condition.symbol(isDay: weather.isDay))
                            .symbolRenderingMode(.multicolor)
                            .font(.title)
                        Text("\(Int(weather.temperature.rounded()))°")
                            .font(.system(size: 36, weight: .bold).monospacedDigit())
                            .foregroundStyle(Theme.Colors.textPrimary)
                    }
                } else if model.isRefreshing {
                    ProgressView().controlSize(.small)
                }
            }
            if let weather = model.weather {
                HStack(spacing: Theme.Spacing.m) {
                    Label("\(Int(weather.windSpeed.rounded())) km/h", systemImage: "wind")
                    if weather.precipitation > 0 {
                        Label(String(format: "%.1f mm/h", weather.precipitation), systemImage: "drop.fill")
                    }
                    Spacer()
                    Text(weather.fetchedAt, format: .relative(presentation: .named))
                }
                .font(.caption)
                .foregroundStyle(Theme.Colors.textSecondary)

                if let hourly = weather.hourly, !hourly.isEmpty {
                    Divider().overlay(Theme.Colors.border)
                    Label(ForecastSummary.message(current: weather, now: Date()), systemImage: "clock.arrow.circlepath")
                        .font(.callout)
                        .foregroundStyle(Theme.Colors.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    HourlyStrip(hours: Array(hourly.filter { $0.date.addingTimeInterval(3600) > Date() }.prefix(6)))
                }
            }
        }
        .card()
    }

    private func effectsCard(model: AppModel) -> some View {
        @Bindable var model = model
        return VStack(alignment: .leading, spacing: Theme.Spacing.m) {
            Toggle(isOn: $model.effectsEnabled) {
                Label("Pogoda na ekranie", systemImage: "sparkles")
            }
            .toggleStyle(.switch)

            if model.effectsEnabled {
                Text(statusText)
                    .font(.caption)
                    .foregroundStyle(Theme.Colors.textSecondary)

                // Podgląd: Auto (pogoda) albo wymuszony efekt.
                HStack(spacing: Theme.Spacing.xs) {
                    previewButton(nil, symbol: "location.fill", title: "Auto")
                    ForEach(AppModel.Preview.allCases) { preview in
                        previewButton(preview, symbol: preview.symbol, title: preview.title)
                    }
                }

                Picker("Gdzie", selection: $model.placement) {
                    ForEach(EffectPlacement.allCases) { placement in
                        Text(placement.title).tag(placement)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .accessibilityLabel(Text("Gdzie pokazywać efekty"))

                VStack(alignment: .leading, spacing: 2) {
                    Text("Intensywność").font(.caption).foregroundStyle(Theme.Colors.textSecondary)
                    Slider(value: $model.strength, in: 0.3...2)
                        .accessibilityLabel(Text("Intensywność"))
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Widoczność").font(.caption).foregroundStyle(Theme.Colors.textSecondary)
                    Slider(value: $model.opacity, in: 0.2...1)
                        .accessibilityLabel(Text("Widoczność"))
                }
            }
        }
        .card()
    }

    private var statusText: String {
        if model.isPaused { return String(localized: "Wstrzymane (oszczędzanie energii lub uśpiony ekran).") }
        if let preview = model.preview { return String(localized: "Podgląd: \(preview.title). Kliknij Auto, żeby wrócić do prawdziwej pogody.") }
        switch model.weatherEffect {
        case .none: return String(localized: "Teraz bez opadów — efekt pojawi się, gdy zacznie padać.")
        default: return String(localized: "Na ekranie: \(model.weatherEffect.title.lowercased()), jak za oknem.")
        }
    }

    private func previewButton(_ preview: AppModel.Preview?, symbol: String, title: String) -> some View {
        let selected = model.preview == preview
        return Button {
            withAnimation(Theme.spring) { model.preview = preview }
        } label: {
            Image(systemName: symbol)
                .frame(maxWidth: .infinity, minHeight: 30)
                .foregroundStyle(selected ? .white : Theme.Colors.textSecondary)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(selected ? AnyShapeStyle(Theme.accentGradient) : AnyShapeStyle(Theme.Colors.elevated))
                )
        }
        .buttonStyle(.plain)
        .help(Text(title))
        .accessibilityLabel(Text(title))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Wyszukiwarka miasta (Open-Meteo).
struct CitySearchView: View {
    @Environment(AppModel.self) private var model
    let onSelect: (City) -> Void

    @State private var query = ""
    @State private var results: [City] = []
    @State private var isSearching = false
    @State private var searchError: String?
    @State private var searchTask: Task<Void, Never>?

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.s) {
            Text("Gdzie jesteś?")
                .font(.headline)
                .foregroundStyle(Theme.Colors.textPrimary)
            Text("Wpisz miasto — na jego podstawie sprawdzamy pogodę. Do serwisu Open-Meteo trafia tylko nazwa miasta i jego współrzędne.")
                .font(.caption)
                .foregroundStyle(Theme.Colors.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                TextField("np. Kraków", text: $query)
                    .textFieldStyle(.roundedBorder)
                    .onChange(of: query) { _, newValue in search(newValue) }
                if isSearching { ProgressView().controlSize(.small) }
            }
            if let searchError {
                Text(searchError).font(.caption).foregroundStyle(Theme.Colors.warning)
            }
            ForEach(results) { city in
                Button {
                    onSelect(city)
                } label: {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(city.name).foregroundStyle(Theme.Colors.textPrimary)
                        if !city.subtitle.isEmpty {
                            Text(city.subtitle).font(.caption).foregroundStyle(Theme.Colors.textSecondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 4)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .card()
    }

    /// Wyszukiwanie z opóźnieniem 0,35 s, żeby nie pytać serwisu przy każdej literze.
    private func search(_ text: String) {
        searchTask?.cancel()
        let client = model.client
        searchTask = Task {
            try? await Task.sleep(for: .milliseconds(350))
            guard !Task.isCancelled else { return }
            isSearching = true
            defer { isSearching = false }
            do {
                let found = try await client.searchCities(text)
                guard !Task.isCancelled else { return }
                results = found
                searchError = found.isEmpty && text.count >= 2 ? String(localized: "Nie znaleziono takiego miasta.") : nil
            } catch {
                searchError = error.localizedDescription
            }
        }
    }
}

/// Pasek prognozy godzinowej: godzina, ikona, temperatura, szansa opadu.
struct HourlyStrip: View {
    let hours: [HourlyForecast]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(hours) { hour in
                VStack(spacing: 3) {
                    Text(hour.date.formatted(.dateTime.hour(.twoDigits(amPM: .omitted))))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(Theme.Colors.textSecondary)
                    Image(systemName: hour.condition.symbol(isDay: true))
                        .symbolRenderingMode(.multicolor)
                        .frame(height: 18)
                    Text("\(Int(hour.temperature.rounded()))°")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(Theme.Colors.textPrimary)
                    Text(hour.precipitationProbability > 0 ? "\(hour.precipitationProbability)%" : " ")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(Theme.Colors.accentLight)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement(children: .combine)
            }
        }
    }
}
