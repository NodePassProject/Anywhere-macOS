//
//  License.swift
//  Anywhere
//
//  Created by NodePassProject on 12/11/26.
//

import Foundation

// MARK: - Key

nonisolated enum LicenseKey {
    static let length = 25
    static let placeholder = "XXXXX-XXXXX-XXXXX-XXXXX-XXXXX"

    private static let alphabet = Set("0123456789ABCDEFGHJKMNPQRSTVWXYZ")
    private static let groupLength = 5

    static func normalized(_ input: String) -> String {
        String(
            input.uppercased().compactMap { character -> Character? in
                switch character {
                case "O": "0"
                case "I", "L": "1"
                default: alphabet.contains(character) ? character : nil
                }
            }
        )
    }

    static func isComplete(_ input: String) -> Bool {
        normalized(input).count >= length
    }

    static func formatted(_ key: String) -> String {
        groups(of: normalized(key)).joined(separator: "-")
    }

    static func masked(_ key: String) -> String {
        let groups = groups(of: normalized(key))
        guard groups.count > 2 else { return groups.joined(separator: "-") }
        let hidden = String(repeating: "•", count: groupLength)
        return ([groups[0]] + Array(repeating: hidden, count: groups.count - 2) + [groups[groups.count - 1]])
            .joined(separator: "-")
    }

    private static func groups(of key: String) -> [String] {
        stride(from: 0, to: key.count, by: groupLength).map { offset in
            let start = key.index(key.startIndex, offsetBy: offset)
            let end = key.index(start, offsetBy: groupLength, limitedBy: key.endIndex) ?? key.endIndex
            return String(key[start..<end])
        }
    }
}

// MARK: - Error

nonisolated enum LicenseError: LocalizedError, Equatable {
    case notActivated
    case refused(LicenseRefusal)
    case serverUnreachable
    case unexpectedResponse
    case deviceUnidentified

    var errorDescription: String? {
        switch self {
        case .notActivated:
            String(localized: "Activate a license to connect.")
        case .refused(let refusal):
            refusal.message
        case .serverUnreachable:
            String(localized: "The license server could not be reached. Check your network connection and try again.")
        case .unexpectedResponse:
            String(localized: "The license server returned an unexpected response. Update Anywhere and try again.")
        case .deviceUnidentified:
            String(localized: "This Mac could not be identified.")
        }
    }
}

// MARK: - Refusal

nonisolated enum LicenseRefusal: String, Sendable {
    case invalidKey = "invalid_key"
    case revoked
    case expired
    case seatLost = "seat_lost"
    case deviceLimit = "device_limit"

    var message: String {
        switch self {
        case .invalidKey:
            String(localized: "This license key is not valid.")
        case .revoked:
            String(localized: "This license has been revoked.")
        case .expired:
            String(localized: "This license has expired.")
        case .seatLost:
            String(localized: "This license is in use on other devices. Activate it again to use it on this Mac.")
        case .deviceLimit:
            String(localized: "This license has been activated on too many devices recently. Try again later.")
        }
    }
}

// MARK: - Recovery

nonisolated enum LicenseEmail {
    private static let maxLength = 254

    static func normalized(_ input: String) -> String {
        input.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    static func isValid(_ input: String) -> Bool {
        let email = normalized(input)
        return email.utf16.count <= maxLength && email.wholeMatch(of: /[^\s@]+@[^\s@]+\.[^\s@]+/) != nil
    }
}

nonisolated enum LicenseRecoveryError: LocalizedError, Equatable {
    case invalidEmail
    case rateLimited
    case serverUnreachable
    case unexpectedResponse

    var errorDescription: String? {
        switch self {
        case .invalidEmail:
            String(localized: "Enter a valid email address.")
        case .rateLimited:
            String(localized: "Too many requests. Wait a minute and try again.")
        case .serverUnreachable:
            LicenseError.serverUnreachable.errorDescription
        case .unexpectedResponse:
            LicenseError.unexpectedResponse.errorDescription
        }
    }
}
