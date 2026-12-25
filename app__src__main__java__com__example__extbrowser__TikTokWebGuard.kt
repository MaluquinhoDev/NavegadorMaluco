package com.example.extbrowser

import android.net.Uri
import java.util.Locale

/**
 * Proteção específica contra handoff do TikTok Web para o aplicativo.
 *
 * A decisão é baseada na origem real da navegação e no destino, não apenas em
 * hasGesture(): o CTA de instalação também pode ser acionado por um toque real.
 */
internal object TikTokWebGuard {
    private val appPackages = setOf(
        "com.zhiliaoapp.musically",
        "com.zhiliaoapp.musically.go",
        "com.ss.android.ugc.trill"
    )

    private fun host(raw: String?): String? = runCatching {
        Uri.parse(raw).host?.lowercase(Locale.ROOT)
    }.getOrNull()

    fun isTikTokHost(host: String?): Boolean {
        val value = host?.lowercase(Locale.ROOT) ?: return false
        return value == "tiktok.com" || value.endsWith(".tiktok.com")
    }

    private fun isTikTokPackage(value: String?): Boolean =
        value?.lowercase(Locale.ROOT)?.let { it in appPackages } == true

    /**
     * Retorna uma categoria curta para diagnóstico, ou null para permitir.
     * sourceUrls inclui a URL da WebView e a URL da aba-pai em popups about:blank.
     */
    fun blockReason(sourceUrls: List<String?>, rawTarget: String): String? {
        if (sourceUrls.none { isTikTokHost(host(it)) }) return null

        val target = Uri.parse(rawTarget)
        val scheme = target.scheme?.lowercase(Locale.ROOT).orEmpty()
        val targetHost = target.host?.lowercase(Locale.ROOT).orEmpty()
        val raw = rawTarget.lowercase(Locale.ROOT)

        if (scheme.startsWith("snssdk") || scheme == "tiktok") {
            return "deep link do aplicativo"
        }

        if (scheme == "market" && isTikTokPackage(target.getQueryParameter("id"))) {
            return "URI da Play Store do TikTok"
        }

        if (scheme == "intent" &&
            (raw.contains("snssdk") || appPackages.any { raw.contains(it) })) {
            return "intent de abertura/instalação do TikTok"
        }

        // Domínio observado nos diagnósticos do usuário: snssdk1233.onelink.me.
        // Restringe o bloqueio a hosts OneLink com prefixo snssdk, não a todo onelink.me.
        if (targetHost.startsWith("snssdk") && targetHost.endsWith(".onelink.me")) {
            return "redirecionador TikTok OneLink"
        }

        if (targetHost == "play.google.com" &&
            target.path.orEmpty().startsWith("/store/apps/details") &&
            isTikTokPackage(target.getQueryParameter("id"))) {
            return "página da Play Store do TikTok"
        }

        if (targetHost == "apps.apple.com" &&
            (target.path.orEmpty().contains("id835599320") ||
                target.path.orEmpty().contains("/app/tiktok"))) {
            return "página da App Store do TikTok"
        }

        return null
    }
}
