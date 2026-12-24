import Foundation

// MARK: - Live rates payload (Tilo CDN + ExchangeRate-API fallback)
struct LiveRatesResponse: Codable, Sendable {
    let base: String?
    let timestamp: Int?
    let source: String?
    let rates: [String: Double]
    let result: String?
    let base_code: String?
    let time_last_update_unix: Int?
}

// MARK: - Cached Rates Model (Codable for persistence)
struct CachedRates: Codable, Sendable {
    let rates: [String: Double]
    let timestamp: Date
    let baseCurrency: String

    var age: TimeInterval {
        Date().timeIntervalSince(timestamp)
    }

    var isExpired: Bool {
        age > CacheConfig.currentRatesExpiration
    }

    var isStale: Bool {
        age > CacheConfig.staleThreshold
    }

    var ageDescription: String {
        let minutes = Int(age / 60)
        if minutes < 1 {
            return ""
        } else if minutes < 60 {
            return "Last updated \(minutes) min ago"
        } else {
            let hours = minutes / 60
            return "Last updated \(hours) hr ago"
        }
    }
}

// MARK: - Historical Data Models
struct HistoricalRate: Codable, Sendable, Equatable {
    let date: Date
    let rate: Double
}

enum HistoricalTimeframe: String, CaseIterable, Identifiable, Hashable, Sendable {
    case oneWeek = "1W"
    case oneMonth = "1M"
    case threeMonths = "3M"
    case oneYear = "1Y"

    var id: String { rawValue }

    var days: Int {
        switch self {
        case .oneWeek: return 7
        case .oneMonth: return 30
        case .threeMonths: return 90
        case .oneYear: return 365
        }
    }

    var accessibilityLabel: String {
        switch self {
        case .oneWeek: return "One week"
        case .oneMonth: return "One month"
        case .threeMonths: return "Three months"
        case .oneYear: return "One year"
        }
    }
}

enum HistoricalRatesOutcome: Sendable {
    case rates([HistoricalRate])
    case unsupportedPair
    case unavailable
}

struct CachedHistoricalSeries: Codable, Sendable {
    let data: [HistoricalRate]
    let timestamp: Date
    let fromCurrency: String
    let toCurrency: String
    let timeframe: String

    var isFreshForToday: Bool {
        Calendar.current.isDateInToday(timestamp)
    }
}

struct FrankfurterRangeResponse: Codable, Sendable {
    let amount: Double?
    let base: String
    let start_date: String
    let end_date: String
    let rates: [String: [String: Double]]
}

// MARK: - Cache Configuration
struct CacheConfig {
    static var isMarketHours: Bool {
        let calendar = Calendar.current
        let now = Date()
        let weekday = calendar.component(.weekday, from: now)
        let hour = calendar.component(.hour, from: now)

        if weekday == 1 || weekday == 7 {
            return false
        }

        return hour >= 8 && hour < 20
    }

    static var currentRatesExpiration: TimeInterval {
        if isMarketHours {
            return 1 * 60 * 60
        } else {
            return 2 * 60 * 60
        }
    }

    static let staleThreshold: TimeInterval = 1 * 60 * 60
    static let backgroundRefreshCooldown: TimeInterval = 1 * 60 * 60
    static let historicalExpiration: TimeInterval = 24 * 60 * 60
}

enum FrankfurterSupport {
    /// ECB currencies published by Frankfurter.
    static let currencies: Set<String> = [
        "AUD", "BRL", "CAD", "CHF", "CNY", "CZK", "DKK", "EUR", "GBP",
        "HKD", "HUF", "IDR", "ILS", "INR", "ISK", "JPY", "KRW", "MXN",
        "MYR", "NOK", "NZD", "PHP", "PLN", "RON", "SEK", "SGD", "THB",
        "TRY", "USD", "ZAR"
    ]

    static func supports(from: String, to: String) -> Bool {
        let fromCode = from.uppercased()
        let toCode = to.uppercased()
        guard fromCode != toCode else { return false }
        return currencies.contains(fromCode) && currencies.contains(toCode)
    }
}

// MARK: - Exchange Rate Service
@MainActor
class ExchangeRateService: ObservableObject {
    @Published var isLoading: Bool = false
    @Published var lastUpdated: Date?
    @Published var errorMessage: String?
    @Published var cacheAge: String = ""
    @Published var isOffline: Bool = false
    @Published var isMockMode: Bool = false

    private let tiloRatesURL = URL(string: "https://tilotravel.app/api/rates")!
    private let fallbackRatesURL = URL(string: "https://open.er-api.com/v6/latest/USD")!
    private let baseCurrency = "USD"

    private let cachedRatesKey = "cachedExchangeRates"
    private let cachedHistoricalKey = "cachedHistoricalSeries"

    private var cachedRates: CachedRates? {
        didSet {
            if let rates = cachedRates {
                saveCachedRatesToDisk(rates)
                cacheAge = rates.ageDescription
            }
        }
    }

    private var cachedHistoricalData: [String: CachedHistoricalSeries] = [:] {
        didSet {
            saveCachedHistoricalToDisk(cachedHistoricalData)
        }
    }

    private var lastBackgroundRefresh: Date?

    private let mockRates: [String: Double] = [
        "USD": 1.0,
        "KWD": 0.31, "BHD": 0.38, "OMR": 0.38, "JOD": 0.71, "GBP": 0.79,
        "KYD": 0.83, "GIP": 0.79, "FKP": 0.79,
        "EUR": 0.92, "CHF": 0.91, "CAD": 1.36, "AUD": 1.52, "NZD": 1.65,
        "SGD": 1.35, "AED": 3.67, "SAR": 3.75, "QAR": 3.64, "ILS": 3.72,
        "BND": 1.35, "BSD": 1.0, "PAB": 1.0, "FJD": 2.27, "BWP": 13.5,
        "AZN": 1.70, "RON": 4.56, "GEL": 2.70, "PEN": 3.75,
        "BOB": 6.91, "GTQ": 7.75, "UAH": 41.2, "RSD": 107.5, "JMD": 154.5,
        "BBD": 2.0, "TTD": 6.78, "MUR": 45.8, "MVR": 15.4,
        "BMD": 1.0, "BZD": 2.0, "AWG": 1.79, "XCD": 2.70, "SHP": 0.79,
        "GGP": 0.79, "IMP": 0.79, "JEP": 0.79, "BAM": 1.80, "BYN": 3.25,
        "CNY": 7.23, "HKD": 7.82, "TWD": 31.5, "SEK": 10.35, "NOK": 10.62,
        "DKK": 6.87, "PLN": 4.02, "CZK": 23.1, "MXN": 17.2, "ZAR": 18.5,
        "BRL": 5.02, "INR": 83.2, "THB": 34.5, "MYR": 4.47, "PHP": 56.3,
        "TRY": 32.5, "EGP": 48.8, "RUB": 92.5, "MDL": 17.8, "MKD": 56.4,
        "DOP": 59.8, "HNL": 24.7, "NIO": 36.8, "MAD": 9.87, "TND": 3.11,
        "KES": 129.5, "UGX": 3685.0, "TZS": 2505.0, "GHS": 15.2, "NAD": 18.5,
        "DZD": 135.0, "CRC": 520.0, "MOP": 8.05, "CVE": 101.5, "GYD": 209.0,
        "SRD": 35.5, "LSL": 18.5, "SZL": 18.5, "ANG": 1.79, "SCR": 13.2,
        "GMD": 67.5, "MWK": 1735.0, "MZN": 63.8, "HTG": 131.5, "LYD": 4.85,
        "IQD": 1310.0, "SVC": 8.75, "XAF": 605.0, "XOF": 605.0, "XPF": 110.0,
        "AOA": 920.0, "ERN": 15.0, "ETB": 125.0, "CDF": 2820.0, "SDG": 601.0,
        "TOP": 2.35, "WST": 2.72,
        "JPY": 149.5, "KRW": 1325.0, "HUF": 360.5, "ISK": 137.2, "CLP": 920.0,
        "ARS": 850.0, "COP": 3925.0, "PKR": 278.5, "LKR": 305.0, "BDT": 110.5,
        "MMK": 2098.0, "NGN": 1580.0, "AMD": 386.0, "KZT": 452.0, "KGS": 87.5,
        "ALL": 92.3, "RWF": 1298.0, "BIF": 2865.0, "DJF": 178.0, "GNF": 8590.0,
        "KMF": 452.0, "MGA": 4520.0, "PYG": 7350.0, "KHR": 4095.0, "MNT": 3420.0,
        "NPR": 133.0, "BTN": 83.5, "AFN": 70.5, "MRU": 39.8, "LRD": 193.0,
        "UYU": 39.2, "CUP": 24.0, "CUC": 1.0, "SOS": 571.0, "TJS": 10.9,
        "TMT": 3.5, "YER": 250.0, "ZMW": 27.2, "PGK": 3.95, "SBD": 8.45,
        "VUV": 118.5, "KPW": 900.0, "SLE": 22750.0, "CLF": 0.034,
        "VND": 24500.0, "IDR": 15780.0, "IRR": 42050.0, "LAK": 21850.0, "UZS": 12750.0,
        "SLL": 19750.0, "LBP": 89500.0, "SYP": 13000.0, "STN": 22.5, "VES": 36.5,
        "ZWG": 13.8, "XCG": 1.79
    ]

    static let shared = ExchangeRateService()

    private init() {
        loadCachedRatesFromDisk()
        loadCachedHistoricalFromDisk()

        if let rates = cachedRates {
            lastUpdated = rates.timestamp
            cacheAge = rates.ageDescription
            debugLog("📦 Loaded cached rates from disk (age: \(rates.ageDescription))")
        }
    }

    // MARK: - Persistence

    private func saveCachedRatesToDisk(_ rates: CachedRates) {
        if let data = try? JSONEncoder().encode(rates) {
            UserDefaults.shared.set(data, forKey: cachedRatesKey)
            debugLog("💾 Saved rates to disk")
        }
    }

    private func loadCachedRatesFromDisk() {
        if let data = UserDefaults.shared.data(forKey: cachedRatesKey),
           let rates = try? JSONDecoder().decode(CachedRates.self, from: data) {
            cachedRates = rates
        }
    }

    private func saveCachedHistoricalToDisk(_ historical: [String: CachedHistoricalSeries]) {
        if let data = try? JSONEncoder().encode(historical) {
            UserDefaults.shared.set(data, forKey: cachedHistoricalKey)
            debugLog("💾 Saved historical data to disk")
        }
    }

    private func loadCachedHistoricalFromDisk() {
        if let data = UserDefaults.shared.data(forKey: cachedHistoricalKey),
           let historical = try? JSONDecoder().decode([String: CachedHistoricalSeries].self, from: data) {
            cachedHistoricalData = historical
            debugLog("📦 Loaded \(historical.count) historical cache entries from disk")
        }
    }

    // MARK: - Development Methods

    func toggleMockMode() {
        isMockMode.toggle()
        debugLog("🔄 Mock mode: \(isMockMode ? "ON" : "OFF")")
    }

    func setMockMode(_ enabled: Bool) {
        isMockMode = enabled
        debugLog("🔄 Mock mode: \(enabled ? "ON" : "OFF")")
    }

    var modeDescription: String {
        return isMockMode ? "🧪 Mock Mode (No API calls)" : "🌐 Live Mode (Real API)"
    }

    func clearCache() {
        cachedRates = nil
        cachedHistoricalData.removeAll()
        UserDefaults.shared.removeObject(forKey: cachedRatesKey)
        UserDefaults.shared.removeObject(forKey: cachedHistoricalKey)
        UserDefaults.shared.removeObject(forKey: "cachedHistoricalRates")
        cacheAge = ""
        debugLog("🗑️ All cache cleared (memory + disk) - next requests will use API")
    }

    // MARK: - Public Methods

    func fetchRates() async throws -> [String: Double] {
        if isMockMode {
            debugLog("🧪 Mock mode: Using mock exchange rates")
            lastUpdated = Date()
            errorMessage = nil
            isOffline = false
            return mockRates
        }

        if let cached = cachedRates {
            let ageMinutes = Int(cached.age / 60)

            if !cached.isExpired {
                debugLog("✅ Using cached rates (age: \(ageMinutes) minutes, market hours: \(CacheConfig.isMarketHours))")
                lastUpdated = cached.timestamp
                cacheAge = cached.ageDescription
                isOffline = false

                if cached.isStale && canBackgroundRefresh() {
                    debugLog("🔄 Cache is stale, triggering background refresh...")
                    Task {
                        await refreshRatesInBackground()
                    }
                }

                return cached.rates
            }

            debugLog("⏰ Cache expired (age: \(ageMinutes) minutes), fetching fresh data...")
        }

        return try await fetchFreshRates()
    }

    func forceRefresh() async throws -> [String: Double] {
        debugLog("🔄 Force refresh requested")
        return try await fetchFreshRates()
    }

    private func canBackgroundRefresh() -> Bool {
        guard let lastRefresh = lastBackgroundRefresh else {
            return true
        }

        let timeSinceLastRefresh = Date().timeIntervalSince(lastRefresh)
        let canRefresh = timeSinceLastRefresh > CacheConfig.backgroundRefreshCooldown

        if !canRefresh {
            let minutesRemaining = Int((CacheConfig.backgroundRefreshCooldown - timeSinceLastRefresh) / 60)
            debugLog("⏳ Background refresh on cooldown (\(minutesRemaining) min remaining)")
        }

        return canRefresh
    }

    private func refreshRatesInBackground() async {
        lastBackgroundRefresh = Date()

        do {
            let snapshot = try await fetchFromAPI()

            cachedRates = CachedRates(
                rates: snapshot.rates,
                timestamp: snapshot.timestamp,
                baseCurrency: baseCurrency
            )

            lastUpdated = snapshot.timestamp
            isOffline = false
            debugLog("✅ Background refresh completed")
        } catch {
            debugLog("⚠️ Background refresh failed: \(error.localizedDescription)")
        }
    }

    private func fetchFreshRates() async throws -> [String: Double] {
        debugLog("🌐 Fetching fresh rates from API...")
        isLoading = true
        errorMessage = nil

        do {
            let snapshot = try await fetchFromAPI()

            cachedRates = CachedRates(
                rates: snapshot.rates,
                timestamp: snapshot.timestamp,
                baseCurrency: baseCurrency
            )

            lastUpdated = snapshot.timestamp
            isLoading = false
            isOffline = false

            debugLog("✅ Successfully fetched \(snapshot.rates.count) currency rates")
            return snapshot.rates
        } catch {
            isLoading = false
            isOffline = true
            errorMessage = error.localizedDescription

            if let cached = cachedRates {
                debugLog("⚠️ API failed, using cached rates (age: \(cached.ageDescription)) - OFFLINE MODE")
                return cached.rates
            }

            debugLog("⚠️ No cache available, using mock rates as fallback")
            return mockRates
        }
    }

    func convert(amount: Double, from: String, to: String) async -> Double? {
        do {
            let rates = try await fetchRates()
            return convert(amount: amount, from: from, to: to, rates: rates)
        } catch {
            debugLog("❌ Conversion error: \(error.localizedDescription)")
            return nil
        }
    }

    /// USD-based rates already fetched for Pair, if the cache is populated.
    func cachedUSDRates() -> [String: Double]? {
        cachedRates?.rates
    }

    func getRate(from: String, to: String) async -> Double? {
        debugLog("🔍 Getting rate: \(from) → \(to)")
        do {
            let rates = try await fetchRates()
            if let rate = crossRate(from: from, to: to, rates: rates) {
                debugLog("🔍 \(from) → \(to): \(rate)")
                return rate
            }

            debugLog("❌ Missing rates - \(from): \(rates[from] ?? 0), \(to): \(rates[to] ?? 0)")
            return nil
        } catch {
            debugLog("❌ Get rate error: \(error.localizedDescription)")
            debugLog("⚠️ API failed, falling back to mock rate")
            return crossRate(from: from, to: to, rates: mockRates)
        }
    }

    /// Fetch historical ECB rates for a pair and timeframe.
    /// Never fabricates a series: unsupported pairs and failed fetches stay empty.
    func fetchHistoricalRates(
        from: String,
        to: String,
        timeframe: HistoricalTimeframe
    ) async -> HistoricalRatesOutcome {
        debugLog("📊 fetchHistoricalRates called: \(from) → \(to), \(timeframe.rawValue), mockMode: \(isMockMode)")

        guard FrankfurterSupport.supports(from: from, to: to) else {
            debugLog("📊 Rate history isn't available for \(from)→\(to)")
            return .unsupportedPair
        }

        if isMockMode {
            return .unavailable
        }

        let cacheKey = historicalCacheKey(from: from, to: to, timeframe: timeframe)

        if let cached = cachedHistoricalData[cacheKey], cached.isFreshForToday, !cached.data.isEmpty {
            debugLog("✅ Using cached historical series (\(cached.data.count) points)")
            return .rates(cached.data)
        }

        do {
            let data = try await fetchHistoricalFromFrankfurter(from: from, to: to, days: timeframe.days)
            guard data.count >= 2 else {
                if let cached = cachedHistoricalData[cacheKey], !cached.data.isEmpty {
                    return .rates(cached.data)
                }
                return .unavailable
            }

            cachedHistoricalData[cacheKey] = CachedHistoricalSeries(
                data: data,
                timestamp: Date(),
                fromCurrency: from,
                toCurrency: to,
                timeframe: timeframe.rawValue
            )

            debugLog("✅ Historical load complete: \(data.count) points cached")
            return .rates(data)
        } catch {
            debugLog("❌ Historical fetch error: \(error.localizedDescription)")
            if let cached = cachedHistoricalData[cacheKey], !cached.data.isEmpty {
                debugLog("⚠️ Returning stale historical cache")
                return .rates(cached.data)
            }
            return .unavailable
        }
    }

    // MARK: - Conversion helpers

    private func convert(amount: Double, from: String, to: String, rates: [String: Double]) -> Double? {
        guard let rate = crossRate(from: from, to: to, rates: rates) else { return nil }
        return amount * rate
    }

    /// Cross-rate via USD: `rates[to] / rates[from]`.
    private func crossRate(from: String, to: String, rates: [String: Double]) -> Double? {
        if from == to { return 1.0 }

        if from == baseCurrency {
            return rates[to]
        }

        if to == baseCurrency {
            guard let fromRate = rates[from], fromRate != 0 else { return nil }
            return 1.0 / fromRate
        }

        guard let fromRate = rates[from], let toRate = rates[to], fromRate != 0 else {
            return nil
        }

        return toRate / fromRate
    }

    private func historicalCacheKey(from: String, to: String, timeframe: HistoricalTimeframe) -> String {
        "\(from.uppercased())_\(to.uppercased())_\(timeframe.rawValue)"
    }

    // MARK: - Networking

    private struct RatesSnapshot {
        let rates: [String: Double]
        let timestamp: Date
    }

    private func fetchFromAPI() async throws -> RatesSnapshot {
        do {
            return try await fetchRates(from: tiloRatesURL, sourceHint: "tilotravel.app")
        } catch {
            debugLog("⚠️ Tilo rates endpoint failed (\(error.localizedDescription)), falling back to ExchangeRate-API")
            return try await fetchRates(from: fallbackRatesURL, sourceHint: "exchangerate-api")
        }
    }

    private func fetchRates(from url: URL, sourceHint: String) async throws -> RatesSnapshot {
        var request = URLRequest(url: url)
        request.timeoutInterval = 12
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw ExchangeRateError.invalidResponse
        }

        guard httpResponse.statusCode == 200 else {
            throw ExchangeRateError.httpError(statusCode: httpResponse.statusCode)
        }

        let apiResponse = try JSONDecoder().decode(LiveRatesResponse.self, from: data)

        if let result = apiResponse.result, result != "success" {
            throw ExchangeRateError.decodingError
        }

        var rates = apiResponse.rates
        rates["USD"] = rates["USD"] ?? 1.0

        guard rates.count >= 2 else {
            throw ExchangeRateError.decodingError
        }

        let unix = apiResponse.timestamp ?? apiResponse.time_last_update_unix
        let timestamp = unix.map { Date(timeIntervalSince1970: TimeInterval($0)) } ?? Date()

        debugLog("🌍 Loaded \(rates.count) rates from \(sourceHint)")
        return RatesSnapshot(rates: rates, timestamp: timestamp)
    }

    private func fetchHistoricalFromFrankfurter(from: String, to: String, days: Int) async throws -> [HistoricalRate] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt

        let today = calendar.startOfDay(for: Date())
        guard let yesterday = calendar.date(byAdding: .day, value: -1, to: today),
              let startDate = calendar.date(byAdding: .day, value: -(days - 1), to: yesterday) else {
            throw ExchangeRateError.invalidURL
        }

        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "yyyy-MM-dd"

        let startString = formatter.string(from: startDate)
        let endString = formatter.string(from: yesterday)
        let urlString = "https://api.frankfurter.dev/v1/\(startString)..\(endString)?base=\(from.uppercased())&symbols=\(to.uppercased())"

        guard let url = URL(string: urlString) else {
            throw ExchangeRateError.invalidURL
        }

        debugLog("📅 Fetching Frankfurter range: \(urlString)")

        var request = URLRequest(url: url)
        request.timeoutInterval = 12
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw ExchangeRateError.invalidResponse
        }

        if httpResponse.statusCode == 404 || httpResponse.statusCode == 422 {
            throw ExchangeRateError.unsupportedPair
        }

        guard httpResponse.statusCode == 200 else {
            throw ExchangeRateError.httpError(statusCode: httpResponse.statusCode)
        }

        let apiResponse = try JSONDecoder().decode(FrankfurterRangeResponse.self, from: data)
        let todayString = formatter.string(from: today)

        var historicalData: [HistoricalRate] = []
        for (dateString, symbols) in apiResponse.rates {
            // Drop today's incomplete ECB point if the API includes it.
            if dateString == todayString { continue }
            guard let rate = symbols[to.uppercased()],
                  let date = formatter.date(from: dateString) else { continue }
            historicalData.append(HistoricalRate(date: date, rate: rate))
        }

        return historicalData.sorted { $0.date < $1.date }
    }
}

// MARK: - Error Types
enum ExchangeRateError: LocalizedError {
    case invalidURL
    case invalidResponse
    case httpError(statusCode: Int)
    case decodingError
    case unsupportedPair

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid API URL"
        case .invalidResponse:
            return "Invalid response from server"
        case .httpError(let statusCode):
            return "HTTP error: \(statusCode)"
        case .decodingError:
            return "Failed to decode API response"
        case .unsupportedPair:
            return "Rate history isn't available for this pair yet."
        }
    }
}
