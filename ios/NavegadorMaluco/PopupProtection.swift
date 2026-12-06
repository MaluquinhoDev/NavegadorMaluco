import Foundation

enum PopupProtectionMode: String, CaseIterable, Identifiable {
    case automatic
    case strict
    case off

    var id: String { rawValue }

    var title: String {
        switch self {
        case .automatic: return "Automático"
        case .strict: return "Rigoroso"
        case .off: return "Desligado"
        }
    }

    var detail: String {
        switch self {
        case .automatic: return "Bloqueia pop-ups sem interação e destinos publicitários conhecidos."
        case .strict: return "Também bloqueia janelas entre domínios, preservando serviços de login e pagamento."
        case .off: return "Permite janelas solicitadas pelos sites."
        }
    }
}

enum PopupProtection {
    private static let advertisingFragments = [
        "popunder", "popads", "adsterra", "propellerads", "onclickads",
        "doubleclick", "exoclick", "trafficjunky", "clickadu"
    ]

    private static let trustedHosts = [
        "accounts.google.com", "login.microsoftonline.com", "appleid.apple.com",
        "github.com", "login.live.com", "paypal.com", "checkout.stripe.com",
        "mercadopago.com.br"
    ]

    static func host(for url: URL?) -> String? {
        guard let host = url?.host?.lowercased(), !host.isEmpty else { return nil }
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }

    static func sameSite(_ first: String?, _ second: String?) -> Bool {
        guard let first, let second else { return false }
        return first == second || first.hasSuffix("." + second) || second.hasSuffix("." + first)
    }

    static func isTrusted(_ host: String) -> Bool {
        trustedHosts.contains { host == $0 || host.hasSuffix("." + $0) }
    }

    static func isAdvertising(_ host: String) -> Bool {
        advertisingFragments.contains { host.contains($0) }
    }

    static func shouldBlock(
        destination: URL?,
        source: URL?,
        mode: PopupProtectionMode,
        hasUserGesture: Bool
    ) -> Bool {
        guard mode != .off else { return false }
        guard let destination else { return !hasUserGesture }

        let scheme = destination.scheme?.lowercased()
        guard scheme == "http" || scheme == "https" else { return false }
        guard let destinationHost = host(for: destination) else { return false }

        if isAdvertising(destinationHost) { return true }

        let sourceHost = host(for: source)
        let sameSiteDestination = sameSite(sourceHost, destinationHost)
        let trustedDestination = isTrusted(destinationHost)

        // WKNavigationAction não fornece um indicador completo de gesto para
        // window.open executado por JavaScript. No modo automático, tratamos
        // destinos externos sem gesto como suspeitos, sem quebrar pop-ups locais
        // nem fluxos conhecidos de autenticação e pagamento.
        if mode == .automatic && !hasUserGesture &&
            !sameSiteDestination && !trustedDestination {
            return true
        }

        if mode == .strict && !sameSiteDestination && !trustedDestination {
            return true
        }
        return false
    }
}
