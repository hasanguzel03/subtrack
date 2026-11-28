import Foundation

// MARK: - Parsed Result

struct ParsedSubscription: Sendable, Equatable {
    var name: String?
    var iconName: String?
    var colorHex: String?
    var price: Double?
    var currencySymbol: String?
    var billingCycle: String = BillingCycle.monthly.rawValue
    var nextBillingDate: Date?
    var isFreeTrial: Bool = false
    var reminderDays: Int?
}

// MARK: - DictationSubscriptionParser

struct DictationSubscriptionParser: Sendable {
    static let shared = DictationSubscriptionParser()

    private let injectedReferenceDate: Date?
    private let calendar: Calendar

    init(referenceDate: Date? = nil, calendar: Calendar = .current) {
        self.injectedReferenceDate = referenceDate
        self.calendar = calendar
    }

    /// Parses natural spoken dictation text into subscription fields using subtraction-based extraction.
    func parse(_ text: String) -> ParsedSubscription {
        let now = injectedReferenceDate ?? Date()
        var workingText = preprocessQuotesAndDecimals(text)
        var result = ParsedSubscription()

        // 1. Capture and remove reminder expressions (e.g. "2 gün önceden", "1 hafta önce", "aynı gün")
        let reminderResult = extractReminderDays(from: workingText)
        result.reminderDays = reminderResult.days
        workingText = reminderResult.remainingText

        // 2. Capture and remove billing cycle, free-trial phrases, and currency-tagged price
        let cycleResult = extractBillingCycle(from: workingText)
        if let detectedCycle = cycleResult.cycle {
            result.billingCycle = detectedCycle
        }
        workingText = cycleResult.remainingText

        let trialResult = extractFreeTrial(from: workingText)
        result.isFreeTrial = trialResult.isFreeTrial
        workingText = trialResult.remainingText

        let currencyPriceResult = extractCurrencyTaggedPrice(from: workingText)
        result.price = currencyPriceResult.price
        result.currencySymbol = currencyPriceResult.currencySymbol
        workingText = currencyPriceResult.remainingText

        // 3. Capture and remove date expressions (supports TR/EN months with suffixes, "ayın 15'i", "yarın", "bugün")
        let dateResult = extractDate(from: workingText, referenceDate: now)
        result.nextBillingDate = dateResult.date
        if dateResult.impliesMonthly && cycleResult.cycle == nil {
            result.billingCycle = BillingCycle.monthly.rawValue
        }
        workingText = dateResult.remainingText

        // 2b. Fallback bare numeric price ONLY after date & reminder tokens have been subtracted
        if result.price == nil {
            let fallbackPriceResult = extractFallbackBarePrice(from: workingText)
            result.price = fallbackPriceResult.price
            workingText = fallbackPriceResult.remainingText
        }

        // 4. Clean Turkish suffixes & filler words from remaining text, then resolve brand icon & color
        let nameMatch = extractNameAndBrand(from: workingText)
        result.name = nameMatch.name
        result.iconName = nameMatch.iconName
        result.colorHex = nameMatch.colorHex

        return result
    }

    func parseText(_ text: String) -> ParsedSubscription {
        parse(text)
    }

    /// Exposed directly for unit testing yearless Turkish & English date resolution (eliminates 1975/2000 fallback).
    func resolveDate(from text: String) -> Date? {
        let now = injectedReferenceDate ?? Date()
        return extractDate(from: preprocessQuotesAndDecimals(text), referenceDate: now).date
    }

    // MARK: - Preprocessing

    private func preprocessQuotesAndDecimals(_ text: String) -> String {
        var cleaned = text
            .replacingOccurrences(of: "’", with: "'")
            .replacingOccurrences(of: "‘", with: "'")

        // Normalize spoken decimals ("10 nokta 99" / "10 virgül 99" / "10 point 99" -> "10.99")
        cleaned = replacingRegex(
            pattern: "(\\d+)\\s+(?:nokta|v[iıİ]rg[uüÜ]l|point)\\s+(\\d{1,2})(?!\\d)",
            in: cleaned,
            with: "$1.$2",
            options: [.caseInsensitive]
        )
        return cleaned
    }

    // MARK: - 1. Reminder Extraction

    private static let spokenCountsTR: [String: Int] = [
        "bir": 1, "iki": 2, "üç": 3, "uc": 3,
        "dört": 4, "dort": 4, "beş": 5, "bes": 5,
        "altı": 6, "alti": 6, "yedi": 7
    ]

    private func extractReminderDays(from text: String) -> (days: Int?, remainingText: String) {
        var remaining = text
        var detectedDays: Int?
        var rangesToMask: [NSRange] = []

        // Weeks (digits)
        if let match = firstRegexMatch(
            pattern: "(?<![\\p{L}\\d])(\\d{1,2})\\s*hafta\\s*(?:[oöÖ]nce(?:den|sinden)?|evvel)(?![\\p{L}])",
            in: remaining,
            options: [.caseInsensitive]
        ) {
            let valueText = (remaining as NSString).substring(with: match.range(at: 1))
            if let weeks = Int(valueText) {
                detectedDays = weeks * 7
                rangesToMask.append(match.range)
            }
        }

        // Days (digits)
        if detectedDays == nil,
           let match = firstRegexMatch(
               pattern: "(?<![\\p{L}\\d])(\\d{1,2})\\s*g[uüÜ]n\\s*(?:[oöÖ]nce(?:den|sinden)?|evvel)(?![\\p{L}])",
               in: remaining,
               options: [.caseInsensitive]
           ) {
            let valueText = (remaining as NSString).substring(with: match.range(at: 1))
            if let days = Int(valueText) {
                detectedDays = days
                rangesToMask.append(match.range)
            }
        }

        // Spoken Turkish word counts (e.g. "iki gün önceden", "bir hafta önce")
        if detectedDays == nil,
           let match = firstRegexMatch(
               pattern: "(?<![\\p{L}])(bir|[iıİ]k[iıİ]|[uüÜ][cçÇ]|d[oöÖ]rt|be[sşŞ]|alt[ıiİ]|yed[iıİ])\\s*(hafta|g[uüÜ]n)\\s*(?:[oöÖ]nce(?:den|sinden)?|evvel)(?![\\p{L}])",
               in: remaining,
               options: [.caseInsensitive]
           ) {
            let countWord = (remaining as NSString).substring(with: match.range(at: 1))
                .lowercased(with: Locale(identifier: "tr_TR"))
            let unitWord = (remaining as NSString).substring(with: match.range(at: 2))
                .lowercased(with: Locale(identifier: "tr_TR"))
            if let base = Self.spokenCountsTR[countWord] {
                detectedDays = unitWord.hasPrefix("hafta") ? base * 7 : base
                rangesToMask.append(match.range)
            }
        }

        // English weeks/days before
        if detectedDays == nil,
           let match = firstRegexMatch(
               pattern: "(?<![\\p{L}\\d])(\\d{1,2})\\s*(weeks?|days?)\\s*(?:before|ahead|prior|earlier)(?![\\p{L}])",
               in: remaining,
               options: [.caseInsensitive]
           ) {
            let nsText = remaining as NSString
            if let count = Int(nsText.substring(with: match.range(at: 1))) {
                let unit = nsText.substring(with: match.range(at: 2)).lowercased()
                detectedDays = unit.hasPrefix("week") ? count * 7 : count
                rangesToMask.append(match.range)
            }
        }

        // Same day
        if detectedDays == nil,
           let match = firstRegexMatch(
               pattern: "(?<![\\p{L}])(?:ayn[ıiİ]\\s*g[uüÜ]n|same\\s*day)(?![\\p{L}])",
               in: remaining,
               options: [.caseInsensitive]
           ) {
            detectedDays = 0
            rangesToMask.append(match.range)
        }

        remaining = maskRanges(rangesToMask, in: remaining)
        return (detectedDays, remaining)
    }

    // MARK: - 2. Billing Cycle, Trial & Price Extraction

    private func extractBillingCycle(from text: String) -> (cycle: String?, remainingText: String) {
        let cyclePatterns: [(cycle: BillingCycle, pattern: String)] = [
            (.quarterly, "(?<![\\p{L}\\d])(?:3|[uüÜ][cçÇ])\\s*ayl[ıiİ]k(?![\\p{L}\\d])"),
            (.quarterly, "(?<![\\p{L}])(?:quarterly|every\\s+3\\s+months?)(?![\\p{L}])"),
            (.weekly,    "(?<![\\p{L}])(?:haftal[ıiİ]k|her\\s+hafta|weekly|every\\s+week)(?![\\p{L}])"),
            (.yearly,    "(?<![\\p{L}])(?:y[ıiİ]ll[ıiİ]k|senelik|her\\s+y[ıiİ]l|her\\s+sene|yearly|annual|/y[ıiİ]l|/yr|/year)(?![\\p{L}])"),
            (.monthly,   "(?<![\\p{L}])(?:ayl[ıiİ]k|her\\s+ay(?!\\s*[ıiİ]n)|monthly|/ay|/mo|/month)(?![\\p{L}])")
        ]

        var working = text
        var detected: String?
        var maskList: [NSRange] = []

        for item in cyclePatterns {
            if let regex = try? NSRegularExpression(pattern: item.pattern, options: [.caseInsensitive]) {
                let matches = regex.matches(in: working, range: NSRange(location: 0, length: (working as NSString).length))
                if !matches.isEmpty {
                    if detected == nil {
                        detected = item.cycle.rawValue
                    }
                    maskList.append(contentsOf: matches.map(\.range))
                }
            }
        }

        working = maskRanges(maskList, in: working)
        return (detected, working)
    }

    private func extractFreeTrial(from text: String) -> (isFreeTrial: Bool, remainingText: String) {
        let pattern = "(?<![\\p{L}])(?:[uüÜ]cretsiz\\s+deneme|deneme\\s+s[uüÜ]resi|deneme|free\\s+trial|trial)(?![\\p{L}])"
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return (false, text)
        }
        let matches = regex.matches(in: text, range: NSRange(location: 0, length: (text as NSString).length))
        guard !matches.isEmpty else { return (false, text) }
        return (true, maskRanges(matches.map(\.range), in: text))
    }

    private func extractCurrencyTaggedPrice(from text: String) -> (price: Double?, currencySymbol: String?, remainingText: String) {
        let nsText = text as NSString

        // 2a. Spoken fractional currency ("229 lira 99 kuruş" / "70 TL 50 kuruş")
        let spokenFractional = "(?<![\\d.,])(\\d+(?:\\.\\d{3})*)\\s*(tl|lira|₺|dolar|dollars?|\\$|euro|€|sterlin|pounds?)\\s*(\\d{1,2})(?:\\s*(?:kuru[sşŞ]|kurus|sent|cents?))?(?:'?(?:l[ıiİ]k|luk|l[uüÜ]k))?(?![\\p{L}\\d])"
        if let match = firstRegexMatch(pattern: spokenFractional, in: text, options: [.caseInsensitive]) {
            let major = nsText.substring(with: match.range(at: 1)).replacingOccurrences(of: ".", with: "")
            let unit = nsText.substring(with: match.range(at: 2))
            let minor = nsText.substring(with: match.range(at: 3))
            let paddedMinor = minor.count == 1 ? "\(minor)0" : minor
            if let value = Double("\(major).\(paddedMinor)"), value > 0 {
                return (value, mapCurrencySymbol(from: unit), maskRanges([match.range], in: text))
            }
        }

        // 2b. Suffix currency ("70 TL'lik", "70 TL", "79,99 lira", "15 dolar", "19.99 €")
        let suffixPattern = "(?<![\\d.,])(\\d{1,3}(?:\\.\\d{3})*(?:,\\d{1,2})|\\d+(?:[.,]\\d{1,2})?)\\s*(tl(?:'?(?:l[ıiİ]k|l[ıiİ][gğĞ][ıiİ])?)?|l[ıiİ]ra(?:l[ıiİ]k)?|₺|try|dolar(?:l[ıiİ]k)?|dollars?|usd|\\$|euro(?:luk)?|eur|€|sterl[ıiİ]n|pounds?|gbp)(?![\\p{L}\\d])"
        if let match = firstRegexMatch(pattern: suffixPattern, in: text, options: [.caseInsensitive]) {
            let rawAmount = nsText.substring(with: match.range(at: 1))
            let unit = nsText.substring(with: match.range(at: 2))
            if let value = parseNumericAmount(rawAmount), value > 0 {
                return (value, mapCurrencySymbol(from: unit), maskRanges([match.range], in: text))
            }
        }

        // 2c. Prefix currency symbol ("₺70", "$19.99", "€ 12.99", "£9.99")
        let prefixPattern = "([₺$€£])\\s*(\\d{1,3}(?:\\.\\d{3})*(?:,\\d{1,2})|\\d+(?:[.,]\\d{1,2})?)(?![\\p{L}\\d])"
        if let match = firstRegexMatch(pattern: prefixPattern, in: text) {
            let symbol = nsText.substring(with: match.range(at: 1))
            let rawAmount = nsText.substring(with: match.range(at: 2))
            if let value = parseNumericAmount(rawAmount), value > 0 {
                return (value, symbol, maskRanges([match.range], in: text))
            }
        }

        return (nil, nil, text)
    }

    private func extractFallbackBarePrice(from text: String) -> (price: Double?, remainingText: String) {
        var sanitized = replacingRegex(
            pattern: "(?<![\\d.,])\\d+\\s*(?:GB|TB|MB)(?![\\p{L}\\p{N}])",
            in: text,
            with: " ",
            options: [.caseInsensitive]
        )

        sanitized = replacingRegex(
            pattern: "(?<![\\d.])(\\d+)\\s+(\\d{2})(?![\\d.])",
            in: sanitized,
            with: "$1.$2"
        )

        let pattern = "(\\d{1,3}(?:\\.\\d{3})*(?:,\\d{1,2})|\\d+(?:[.,]\\d{1,2})?)"
        guard let regex = try? NSRegularExpression(pattern: pattern) else {
            return (nil, text)
        }

        let nsText = sanitized as NSString
        let matches = regex.matches(in: sanitized, range: NSRange(location: 0, length: nsText.length))

        var candidates: [(raw: String, value: Double, range: NSRange)] = []
        for match in matches {
            let raw = nsText.substring(with: match.range(at: 1))
            if let value = parseNumericAmount(raw), value > 0 {
                candidates.append((raw, value, match.range))
            }
        }

        guard let chosen = candidates.last(where: { $0.raw.contains(".") || $0.raw.contains(",") }) ?? candidates.last else {
            return (nil, sanitized)
        }

        return (chosen.value, maskRanges([chosen.range], in: sanitized))
    }

    private func parseNumericAmount(_ raw: String) -> Double? {
        let dotCount = raw.filter { $0 == "." }.count
        let commaCount = raw.filter { $0 == "," }.count

        let normalized: String
        if dotCount > 0 && commaCount > 0 {
            if let lastDot = raw.lastIndex(of: "."), let lastComma = raw.lastIndex(of: ",") {
                if lastComma > lastDot {
                    normalized = raw.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
                } else {
                    normalized = raw.replacingOccurrences(of: ",", with: "")
                }
            } else {
                normalized = raw.replacingOccurrences(of: ",", with: ".")
            }
        } else if dotCount == 1,
                  let dotIdx = raw.firstIndex(of: "."),
                  raw.distance(from: raw.index(after: dotIdx), to: raw.endIndex) == 3,
                  dotIdx != raw.startIndex {
            // Standalone thousands separator like "1.200"
            normalized = raw.replacingOccurrences(of: ".", with: "")
        } else {
            normalized = raw.replacingOccurrences(of: ",", with: ".")
        }

        return Double(normalized)
    }

    private func mapCurrencySymbol(from unit: String) -> String? {
        let lower = unit.lowercased(with: Locale(identifier: "tr_TR"))
        if lower.contains("tl") || lower.contains("lira") || lower.contains("₺") || lower.contains("try") {
            return "₺"
        }
        if lower.contains("dolar") || lower.contains("dollar") || lower.contains("$") || lower.contains("usd") {
            return "$"
        }
        if lower.contains("euro") || lower.contains("eur") || lower.contains("€") {
            return "€"
        }
        if lower.contains("sterlin") || lower.contains("pound") || lower.contains("£") || lower.contains("gbp") {
            return "£"
        }
        return nil
    }

    // MARK: - 3. Deterministic Date Extraction (Zero 1975/2000 Fallback)

    private static let monthLookup: [String: Int] = [
        "ocak": 1, "oca": 1, "january": 1, "jan": 1,
        "şubat": 2, "subat": 2, "şub": 2, "sub": 2, "february": 2, "feb": 2,
        "mart": 3, "mar": 3, "march": 3,
        "nisan": 4, "nis": 4, "april": 4, "apr": 4,
        "mayıs": 5, "mayis": 5, "may": 5,
        "haziran": 6, "haz": 6, "june": 6, "jun": 6,
        "temmuz": 7, "tem": 7, "july": 7, "jul": 7,
        "ağustos": 8, "agustos": 8, "ağu": 8, "agu": 8, "august": 8, "aug": 8,
        "eylül": 9, "eylul": 9, "eyl": 9, "september": 9, "sept": 9, "sep": 9,
        "ekim": 10, "eki": 10, "october": 10, "oct": 10,
        "kasım": 11, "kasim": 11, "kas": 11, "november": 11, "nov": 11,
        "aralık": 12, "aralik": 12, "ara": 12, "december": 12, "dec": 12
    ]

    private static let monthPatternAlternation: String = {
        let patterns = [
            "september", "november", "december", "february", "january", "october",
            "haz[iıİ]ran", "a[gğĞ]ustos", "aral[ıiİ]k", "temmuz", "kas[ıiİ]m",
            "eyl[uüÜ]l", "n[iıİ]san", "may[ıiİ]s", "[sşŞ]ubat",
            "august", "april", "march", "ocak", "mart", "ek[iıİ]m",
            "june", "july", "sept",
            "oca", "[sşŞ]ub", "mar", "n[iıİ]s", "may", "haz", "tem", "a[gğĞ]u", "eyl", "ek[iıİ]", "kas", "ara",
            "jan", "feb", "apr", "jun", "jul", "aug", "sep", "oct", "nov", "dec"
        ]
        return patterns.joined(separator: "|")
    }()

    private func extractDate(
        from text: String,
        referenceDate: Date
    ) -> (date: Date?, impliesMonthly: Bool, remainingText: String) {
        let startOfToday = calendar.startOfDay(for: referenceDate)
        let nsText = text as NSString

        // 3a. Day + Month name (+ optional Turkish suffix like "taki", "daki", "ta", "da" + optional year)
        let dayMonthPattern = "(?<![\\p{L}\\d])(\\d{1,2})\\s+(\(Self.monthPatternAlternation))(?:'?(?:tak[ıiİ]|tek[ıiİ]|dak[ıiİ]|dek[ıiİ]|nda|nde|ndak[ıiİ]|ndek[ıiİ]|ta|te|da|de|ya|ye|y[ıiİ]|a|e|[ıiİuüÜ]|s[ıiİ]))?(?:\\s+(20\\d{2}))?(?![\\p{L}\\d])"
        if let match = firstRegexMatch(pattern: dayMonthPattern, in: text, options: [.caseInsensitive]),
           let day = Int(nsText.substring(with: match.range(at: 1))),
           let month = resolveMonthNumber(from: nsText.substring(with: match.range(at: 2))) {
            let explicitYear = match.range(at: 3).location != NSNotFound
                ? Int(nsText.substring(with: match.range(at: 3)))
                : nil
            if let resolved = resolveCalendarDate(day: day, month: month, explicitYear: explicitYear, referenceDate: referenceDate) {
                return (resolved, false, maskRanges([match.range], in: text))
            }
        }

        // 3b. Month name + Day (+ optional ordinal + optional year, e.g. "Nov 27", "December 30th, 2026")
        let monthDayPattern = "(?<![\\p{L}\\d])(\(Self.monthPatternAlternation))\\s+(\\d{1,2})(?:st|nd|rd|th)?(?:,?\\s+(20\\d{2}))?(?![\\p{L}\\d])"
        if let match = firstRegexMatch(pattern: monthDayPattern, in: text, options: [.caseInsensitive]),
           let month = resolveMonthNumber(from: nsText.substring(with: match.range(at: 1))),
           let day = Int(nsText.substring(with: match.range(at: 2))) {
            let explicitYear = match.range(at: 3).location != NSNotFound
                ? Int(nsText.substring(with: match.range(at: 3)))
                : nil
            if let resolved = resolveCalendarDate(day: day, month: month, explicitYear: explicitYear, referenceDate: referenceDate) {
                return (resolved, false, maskRanges([match.range], in: text))
            }
        }

        // 3c. Day of month ("ayın 15'i", "her ayın 15'inde")
        let dayOfMonthPattern = "(?<![\\p{L}\\d])(her\\s+)?ay[ıiİ]n\\s+(\\d{1,2})(?:'?(?:ndak[ıiİ]|ndek[ıiİ]|nda|nde|s?[ıiİuü]|n[ıiİ]))?(?![\\p{L}\\d])"
        if let match = firstRegexMatch(pattern: dayOfMonthPattern, in: text, options: [.caseInsensitive]),
           let day = Int(nsText.substring(with: match.range(at: 2))) {
            let hasHerPrefix = match.range(at: 1).location != NSNotFound
            if let resolved = resolveNextDayOfMonth(day, referenceDate: referenceDate) {
                return (resolved, hasHerPrefix, maskRanges([match.range], in: text))
            }
        }

        // 3d. Numeric dates ("30.12.2026", "30/12", "30-12-2026")
        let numericPattern = "(?<![\\d.])(\\d{1,2})[./-](\\d{1,2})(?:[./-](\\d{2,4}))?(?![\\d.])"
        if let match = firstRegexMatch(pattern: numericPattern, in: text),
           let day = Int(nsText.substring(with: match.range(at: 1))),
           let month = Int(nsText.substring(with: match.range(at: 2))) {
            let explicitYear = match.range(at: 3).location != NSNotFound
                ? Int(nsText.substring(with: match.range(at: 3)))
                : nil
            if let resolved = resolveCalendarDate(day: day, month: month, explicitYear: explicitYear, referenceDate: referenceDate) {
                return (resolved, false, maskRanges([match.range], in: text))
            }
        }

        // 3e. Relative keywords ("bugün", "yarın", "today", "tomorrow")
        if let match = firstRegexMatch(
            pattern: "(?<![\\p{L}])(?:bug[uüÜ]n|today)(?![\\p{L}])",
            in: text,
            options: [.caseInsensitive]
        ) {
            return (startOfToday, false, maskRanges([match.range], in: text))
        }

        if let match = firstRegexMatch(
            pattern: "(?<![\\p{L}])(?:yar[ıiİ]n|tomorrow)(?![\\p{L}])",
            in: text,
            options: [.caseInsensitive]
        ) {
            let tomorrow = calendar.date(byAdding: .day, value: 1, to: startOfToday) ?? startOfToday
            return (tomorrow, false, maskRanges([match.range], in: text))
        }

        return (nil, false, text)
    }

    private func resolveMonthNumber(from rawMonth: String) -> Int? {
        let trLower = rawMonth.lowercased(with: Locale(identifier: "tr_TR"))
        if let value = Self.monthLookup[trLower] {
            return value
        }
        let folded = trLower.folding(options: [.diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX"))
        return Self.monthLookup[folded]
    }

    private func resolveCalendarDate(day: Int, month: Int, explicitYear: Int?, referenceDate: Date) -> Date? {
        guard (1...12).contains(month), (1...31).contains(day) else { return nil }

        let startOfToday = calendar.startOfDay(for: referenceDate)
        let currentYear = calendar.component(.year, from: referenceDate)

        if let explicitYear {
            let year = explicitYear < 100 ? (2000 + explicitYear) : explicitYear
            var comps = DateComponents()
            comps.year = year
            comps.month = month
            comps.day = day
            guard let date = calendar.date(from: comps),
                  calendar.component(.month, from: date) == month,
                  calendar.component(.day, from: date) == day else {
                return nil
            }
            return date
        }

        var comps = DateComponents()
        comps.year = currentYear
        comps.month = month
        comps.day = day

        if let thisYearDate = calendar.date(from: comps),
           calendar.component(.month, from: thisYearDate) == month,
           calendar.component(.day, from: thisYearDate) == day {
            if thisYearDate >= startOfToday {
                return thisYearDate
            }

            comps.year = currentYear + 1
            if let nextYearDate = calendar.date(from: comps),
               calendar.component(.month, from: nextYearDate) == month,
               calendar.component(.day, from: nextYearDate) == day {
                return nextYearDate
            }
        } else if month == 2 && day == 29 {
            for offset in 0...8 {
                comps.year = currentYear + offset
                if let leapDate = calendar.date(from: comps),
                   calendar.component(.month, from: leapDate) == 2,
                   calendar.component(.day, from: leapDate) == 29,
                   leapDate >= startOfToday {
                    return leapDate
                }
            }
        }

        return nil
    }

    private func resolveNextDayOfMonth(_ day: Int, referenceDate: Date) -> Date? {
        guard (1...31).contains(day) else { return nil }
        let startOfToday = calendar.startOfDay(for: referenceDate)
        let baseComps = calendar.dateComponents([.year, .month], from: startOfToday)

        for monthOffset in 0...12 {
            guard let monthStart = calendar.date(from: baseComps),
                  let shiftedMonth = calendar.date(byAdding: .month, value: monthOffset, to: monthStart) else {
                continue
            }
            var targetComps = calendar.dateComponents([.year, .month], from: shiftedMonth)
            targetComps.day = day

            if let candidate = calendar.date(from: targetComps),
               calendar.component(.day, from: candidate) == day,
               candidate >= startOfToday {
                return candidate
            }
        }
        return nil
    }

    // MARK: - 4. Subscription Name & Brand Resolution

    private static let fillerTokens: Set<String> = [
        "ödemem", "ödeme", "ödemesi", "ödemeyi", "ödememe", "odeme", "odemem",
        "için", "icin", "hatırlat", "hatirlat", "hatırlatma", "hatırlatıcı",
        "uyar", "bildir", "haber", "ver",
        "abonelik", "aboneliğim", "aboneliği", "aboneliğimi", "aboneliğime",
        "faturam", "fatura", "faturası", "faturasını",
        "üyelik", "üyeliğim", "üyeliği", "üyeliğimi",
        "plan", "planım", "planı", "tutar", "tutarı", "tutarındaki", "ücret", "ücreti",
        "tarihinde", "tarihli", "tarihi", "günü", "gün", "önce", "önceden",
        "tl", "lira", "liralık", "dolar", "euro", "sterlin",
        "olan", "ile", "ve", "veya", "bana", "beni", "lütfen", "lutfen",
        "ekle", "kaydet", "yap", "kur", "her", "lik", "lık", "luk", "lük",
        "de", "da", "te", "ta", "ki",
        "for", "my", "payment", "pay", "subscription", "remind", "me", "please",
        "add", "save", "on", "at", "due", "bill", "amount", "every"
    ]

    private func extractNameAndBrand(from remainingText: String) -> (name: String?, iconName: String?, colorHex: String?) {
        // Strip Turkish apostrophe suffixes (e.g. "Trendyol Plus'taki" -> "Trendyol Plus")
        var cleaned = replacingRegex(
            pattern: "'(?:tak[ıiİ]|tek[ıiİ]|dak[ıiİ]|dek[ıiİ]|nda|nde|ta|te|da|de|l[ıiİuüÜ]k|n[ıiİuüÜ]n|[ıiİuüÜ]n|ya|ye|y[ıiİ]|[ıiİuüÜ]|a|e|[ıiİ]?m)?(?=$|[\\s,.;:!?])",
            in: remainingText,
            with: "",
            options: [.caseInsensitive]
        )

        // Strip trailing punctuation except '+' (e.g. "iCloud+", "Disney+")
        cleaned = cleaned
            .components(separatedBy: CharacterSet.whitespacesAndNewlines)
            .compactMap { rawToken -> String? in
                var token = rawToken.trimmingCharacters(in: CharacterSet.punctuationCharacters.subtracting(CharacterSet(charactersIn: "+")))
                guard token.count >= 2 else { return nil }

                let trLower = token.lowercased(with: Locale(identifier: "tr_TR"))
                if Self.fillerTokens.contains(trLower) {
                    return nil
                }

                // Handle non-apostrophe locative suffix like "Plustaki" / "Netflixteki"
                for suffix in ["taki", "teki", "daki", "deki", "takı", "tekı"] where trLower.hasSuffix(suffix) && token.count - suffix.count >= 3 {
                    token = String(token.dropLast(suffix.count))
                    break
                }

                let trimmedLower = token.lowercased(with: Locale(identifier: "tr_TR"))
                if Self.fillerTokens.contains(trimmedLower) {
                    return nil
                }

                let hasLetter = token.unicodeScalars.contains { CharacterSet.letters.contains($0) }
                return hasLetter ? token : nil
            }
            .joined(separator: " ")

        guard !cleaned.isEmpty else {
            return (nil, nil, nil)
        }

        if let brand = BrandDirectory.match(query: cleaned) {
            return (brand.name, brand.iconName, brand.colorHex)
        }

        return (formatDisplayName(cleaned), BrandDirectory.defaultIconName, BrandDirectory.defaultColorHex)
    }

    private func formatDisplayName(_ raw: String) -> String {
        raw
            .split(separator: " ")
            .map { word -> String in
                let str = String(word)
                let hasUppercase = str.unicodeScalars.contains { CharacterSet.uppercaseLetters.contains($0) }
                if hasUppercase { return str }
                return str.prefix(1).uppercased(with: Locale(identifier: "tr_TR")) + str.dropFirst()
            }
            .joined(separator: " ")
    }

    // MARK: - String & Regex Utilities

    private func replacingRegex(
        pattern: String,
        in text: String,
        with template: String,
        options: NSRegularExpression.Options = []
    ) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: options) else {
            return text
        }
        let range = NSRange(location: 0, length: (text as NSString).length)
        return regex.stringByReplacingMatches(in: text, range: range, withTemplate: template)
    }

    private func maskRanges(_ ranges: [NSRange], in text: String) -> String {
        guard !ranges.isEmpty else { return text }
        let mutable = NSMutableString(string: text)
        for range in ranges where range.location != NSNotFound && range.location + range.length <= mutable.length {
            let spaces = String(repeating: " ", count: range.length)
            mutable.replaceCharacters(in: range, with: spaces)
        }
        return mutable as String
    }

    private func firstRegexMatch(
        pattern: String,
        in text: String,
        options: NSRegularExpression.Options = []
    ) -> NSTextCheckingResult? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: options) else {
            return nil
        }
        let nsText = text as NSString
        return regex.firstMatch(in: text, range: NSRange(location: 0, length: nsText.length))
    }
}
