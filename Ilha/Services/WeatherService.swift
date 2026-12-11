import Foundation
import CoreLocation

struct WeatherNow: Equatable {
    var temperature: Double
    var code: Int
    var isDay: Bool
    var high: Double
    var low: Double
    var city: String
}

/// Clima via Open-Meteo (grátis, sem chave). Usa a localização do Mac ou uma cidade digitada nos ajustes.
@MainActor
final class WeatherService: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published private(set) var current: WeatherNow?
    @Published private(set) var status = "Carregando clima…"

    private let manager = CLLocationManager()
    private var refreshTimer: Timer?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
    }

    func start() {
        refresh()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 30 * 60, repeats: true) { _ in
            Task { @MainActor in self.refresh() }
        }
    }

    func refresh() {
        guard Prefs.bool(Prefs.weatherEnabled) else {
            current = nil
            status = "Clima desativado"
            return
        }
        let city = (UserDefaults.standard.string(forKey: Prefs.weatherCity) ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if !city.isEmpty {
            Task { await self.fetchCity(city) }
            return
        }
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .denied, .restricted:
            status = "Sem localização: digite sua cidade nos ajustes"
        default:
            manager.requestLocation()
        }
    }

    // MARK: - CLLocationManagerDelegate

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            switch status {
            case .notDetermined:
                break
            case .denied, .restricted:
                self.status = "Sem localização: digite sua cidade nos ajustes"
            default:
                self.manager.requestLocation()
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        let latitude = location.coordinate.latitude
        let longitude = location.coordinate.longitude
        Task { @MainActor in
            let city = await self.cityName(latitude: latitude, longitude: longitude)
            await self.fetch(latitude: latitude, longitude: longitude, city: city)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            if self.current == nil {
                self.status = "Não achei sua localização: digite a cidade nos ajustes"
            }
        }
    }

    // MARK: - Rede

    private func cityName(latitude: Double, longitude: Double) async -> String {
        let location = CLLocation(latitude: latitude, longitude: longitude)
        let placemarks = try? await CLGeocoder().reverseGeocodeLocation(location)
        return placemarks?.first?.locality ?? "Aqui"
    }

    private func fetchCity(_ name: String) async {
        var components = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")!
        components.queryItems = [
            URLQueryItem(name: "name", value: name),
            URLQueryItem(name: "count", value: "1"),
            URLQueryItem(name: "language", value: "pt"),
            URLQueryItem(name: "format", value: "json")
        ]
        guard let url = components.url else { return }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            let response = try JSONDecoder().decode(GeocodingResponse.self, from: data)
            guard let place = response.results?.first else {
                status = "Cidade não encontrada"
                return
            }
            await fetch(latitude: place.latitude, longitude: place.longitude, city: place.name)
        } catch {
            status = "Clima indisponível agora"
        }
    }

    private func fetch(latitude: Double, longitude: Double, city: String) async {
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        var items = [
            URLQueryItem(name: "latitude", value: String(latitude)),
            URLQueryItem(name: "longitude", value: String(longitude)),
            URLQueryItem(name: "current", value: "temperature_2m,weather_code,is_day"),
            URLQueryItem(name: "daily", value: "temperature_2m_max,temperature_2m_min"),
            URLQueryItem(name: "timezone", value: "auto"),
            URLQueryItem(name: "forecast_days", value: "1")
        ]
        if Prefs.bool(Prefs.useFahrenheit) {
            items.append(URLQueryItem(name: "temperature_unit", value: "fahrenheit"))
        }
        components.queryItems = items
        guard let url = components.url else { return }

        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            let response = try JSONDecoder().decode(ForecastResponse.self, from: data)
            current = WeatherNow(
                temperature: response.current.temperature_2m,
                code: response.current.weather_code,
                isDay: response.current.is_day == 1,
                high: response.daily.temperature_2m_max.first ?? response.current.temperature_2m,
                low: response.daily.temperature_2m_min.first ?? response.current.temperature_2m,
                city: city
            )
            status = "\(city): \(Self.describe(response.current.weather_code)), \(Int(response.current.temperature_2m.rounded()))°"
        } catch {
            status = "Clima indisponível agora"
        }
    }

    // MARK: - Códigos WMO

    nonisolated static func symbol(for code: Int, isDay: Bool) -> String {
        switch code {
        case 0: return isDay ? "sun.max.fill" : "moon.stars.fill"
        case 1, 2: return isDay ? "cloud.sun.fill" : "cloud.moon.fill"
        case 3: return "cloud.fill"
        case 45, 48: return "cloud.fog.fill"
        case 51...57: return "cloud.drizzle.fill"
        case 61, 63, 66, 80, 81: return "cloud.rain.fill"
        case 65, 67, 82: return "cloud.heavyrain.fill"
        case 71...77, 85, 86: return "cloud.snow.fill"
        case 95...99: return "cloud.bolt.rain.fill"
        default: return "cloud.fill"
        }
    }

    nonisolated static func describe(_ code: Int) -> String {
        switch code {
        case 0: return "céu limpo"
        case 1: return "poucas nuvens"
        case 2: return "parcialmente nublado"
        case 3: return "nublado"
        case 45, 48: return "neblina"
        case 51...57: return "garoa"
        case 61, 63, 66, 80, 81: return "chuva"
        case 65, 67, 82: return "chuva forte"
        case 71...77, 85, 86: return "neve"
        case 95...99: return "tempestade"
        default: return "—"
        }
    }
}

private struct ForecastResponse: Decodable {
    struct Current: Decodable {
        let temperature_2m: Double
        let weather_code: Int
        let is_day: Int
    }

    struct Daily: Decodable {
        let temperature_2m_max: [Double]
        let temperature_2m_min: [Double]
    }

    let current: Current
    let daily: Daily
}

private struct GeocodingResponse: Decodable {
    struct Place: Decodable {
        let name: String
        let latitude: Double
        let longitude: Double
    }

    let results: [Place]?
}
