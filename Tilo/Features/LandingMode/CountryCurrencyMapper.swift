//
//  CountryCurrencyMapper.swift
//  Tilo
//
//  ISO 3166-1 alpha-2 country → ISO 4217 currency for Landing Mode.
//  Location is strictly opt-in and never requested until the traveller
//  turns Auto-detect on arrival on.
//

import CoreLocation
import Foundation
import MapKit

enum CountryCurrencyMapper {
    /// Top travel destinations. Eurozone members share EUR.
    static let currencyByCountry: [String: String] = [
        // Asia-Pacific
        "JP": "JPY",
        "KR": "KRW",
        "CN": "CNY",
        "HK": "HKD",
        "TW": "TWD",
        "SG": "SGD",
        "MY": "MYR",
        "TH": "THB",
        "ID": "IDR",
        "PH": "PHP",
        "VN": "VND",
        "IN": "INR",
        "KH": "KHR",
        "LA": "LAK",
        "MM": "MMK",
        "AU": "AUD",
        "NZ": "NZD",
        "FJ": "FJD",

        // Europe
        "GB": "GBP",
        "IE": "EUR",
        "FR": "EUR",
        "DE": "EUR",
        "IT": "EUR",
        "ES": "EUR",
        "PT": "EUR",
        "NL": "EUR",
        "BE": "EUR",
        "AT": "EUR",
        "GR": "EUR",
        "FI": "EUR",
        "LU": "EUR",
        "MT": "EUR",
        "CY": "EUR",
        "SK": "EUR",
        "SI": "EUR",
        "EE": "EUR",
        "LV": "EUR",
        "LT": "EUR",
        "HR": "EUR",
        "CH": "CHF",
        "SE": "SEK",
        "NO": "NOK",
        "DK": "DKK",
        "IS": "ISK",
        "PL": "PLN",
        "CZ": "CZK",
        "HU": "HUF",
        "RO": "RON",
        "BG": "BGN",
        "TR": "TRY",

        // Americas
        "US": "USD",
        "CA": "CAD",
        "MX": "MXN",
        "BR": "BRL",
        "AR": "ARS",
        "CL": "CLP",
        "CO": "COP",
        "PE": "PEN",

        // Middle East & Africa
        "AE": "AED",
        "SA": "SAR",
        "QA": "QAR",
        "IL": "ILS",
        "JO": "JOD",
        "KW": "KWD",
        "BH": "BHD",
        "OM": "OMR",
        "EG": "EGP",
        "MA": "MAD",
        "ZA": "ZAR",
        "KE": "KES",
        "TZ": "TZS",
        "NG": "NGN",
        "MU": "MUR"
    ]

    static let countryNameByCode: [String: String] = [
        "JP": "Japan",
        "KR": "South Korea",
        "CN": "China",
        "HK": "Hong Kong",
        "TW": "Taiwan",
        "SG": "Singapore",
        "MY": "Malaysia",
        "TH": "Thailand",
        "ID": "Indonesia",
        "PH": "Philippines",
        "VN": "Vietnam",
        "IN": "India",
        "KH": "Cambodia",
        "LA": "Laos",
        "MM": "Myanmar",
        "AU": "Australia",
        "NZ": "New Zealand",
        "FJ": "Fiji",
        "GB": "United Kingdom",
        "IE": "Ireland",
        "FR": "France",
        "DE": "Germany",
        "IT": "Italy",
        "ES": "Spain",
        "PT": "Portugal",
        "NL": "Netherlands",
        "BE": "Belgium",
        "AT": "Austria",
        "GR": "Greece",
        "FI": "Finland",
        "LU": "Luxembourg",
        "MT": "Malta",
        "CY": "Cyprus",
        "SK": "Slovakia",
        "SI": "Slovenia",
        "EE": "Estonia",
        "LV": "Latvia",
        "LT": "Lithuania",
        "HR": "Croatia",
        "CH": "Switzerland",
        "SE": "Sweden",
        "NO": "Norway",
        "DK": "Denmark",
        "IS": "Iceland",
        "PL": "Poland",
        "CZ": "Czechia",
        "HU": "Hungary",
        "RO": "Romania",
        "BG": "Bulgaria",
        "TR": "Türkiye",
        "US": "United States",
        "CA": "Canada",
        "MX": "Mexico",
        "BR": "Brazil",
        "AR": "Argentina",
        "CL": "Chile",
        "CO": "Colombia",
        "PE": "Peru",
        "AE": "United Arab Emirates",
        "SA": "Saudi Arabia",
        "QA": "Qatar",
        "IL": "Israel",
        "JO": "Jordan",
        "KW": "Kuwait",
        "BH": "Bahrain",
        "OM": "Oman",
        "EG": "Egypt",
        "MA": "Morocco",
        "ZA": "South Africa",
        "KE": "Kenya",
        "TZ": "Tanzania",
        "NG": "Nigeria",
        "MU": "Mauritius"
    ]

    static var mappedCountryCount: Int {
        currencyByCountry.count
    }

    static func currencyCode(forCountry countryCode: String) -> String? {
        currencyByCountry[countryCode.uppercased()]
    }

    static func countryName(forCountry countryCode: String) -> String? {
        countryNameByCode[countryCode.uppercased()]
    }

    static func destinationLabel(forCountry countryCode: String, currencyCode: String) -> String {
        if let name = countryName(forCountry: countryCode) {
            return name
        }
        return currencyCode.uppercased()
    }
}

/// When-in-use arrival detector. Does nothing until `start()` is called.
@MainActor
final class LandingArrivalDetector: NSObject, CLLocationManagerDelegate {
    var onCountryDetected: ((String) -> Void)?
    var onAuthorizationChange: (() -> Void)?

    private let manager = CLLocationManager()
    /// `CLGeocoder` is deprecated in iOS 26 in favour of `MKReverseGeocodingRequest`.
    /// Keep the Core Location path for any pre-iOS 26 fallback.
    private let geocoder = CLGeocoder()
    private var isRunning = false

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
        manager.distanceFilter = 5_000
    }

    var authorizationStatus: CLAuthorizationStatus {
        manager.authorizationStatus
    }

    /// Requests when-in-use permission only when the traveller opts in.
    func start() {
        isRunning = true
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            manager.requestLocation()
        case .denied, .restricted:
            // The sheet reads authorization and offers Open Settings.
            break
        @unknown default:
            break
        }
    }

    func stop() {
        isRunning = false
        manager.stopUpdatingLocation()
    }

    func refreshIfAuthorised() {
        guard isRunning else { return }
        switch manager.authorizationStatus {
        case .authorizedWhenInUse, .authorizedAlways:
            manager.requestLocation()
        default:
            break
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            guard self.isRunning else { return }
            self.onAuthorizationChange?()
            switch manager.authorizationStatus {
            case .authorizedWhenInUse, .authorizedAlways:
                manager.requestLocation()
            default:
                break
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        Task { @MainActor in
            await self.resolveCountry(from: location)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Arrival detection is optional. A failed lookup leaves Landing Mode unchanged.
    }

    private func resolveCountry(from location: CLLocation) async {
        if #available(iOS 26.0, *) {
            await resolveCountryWithMapKit(from: location)
        } else {
            await resolveCountryWithCoreLocation(from: location)
        }
    }

    @available(iOS 26.0, *)
    private func resolveCountryWithMapKit(from location: CLLocation) async {
        do {
            guard let request = MKReverseGeocodingRequest(location: location) else {
                await resolveCountryWithCoreLocation(from: location)
                return
            }
            let mapItems = try await request.mapItems
            if let country = mapItems.first?.placemark.isoCountryCode, !country.isEmpty {
                onCountryDetected?(country.uppercased())
                return
            }
        } catch {
            // Fall through to Core Location if MapKit cannot resolve the country.
        }
        await resolveCountryWithCoreLocation(from: location)
    }

    private func resolveCountryWithCoreLocation(from location: CLLocation) async {
        do {
            let placemarks = try await geocoder.reverseGeocodeLocation(location)
            guard let country = placemarks.first?.isoCountryCode, !country.isEmpty else { return }
            onCountryDetected?(country.uppercased())
        } catch {
            // Keep the current pair if geocoding is unavailable.
        }
    }
}
