package com.example.extbrowser

import android.webkit.WebView
import androidx.webkit.Navigation
import androidx.webkit.NavigationListener
import androidx.webkit.WebViewCompat
import androidx.webkit.WebViewFeature

/**
 * Observa o ciclo real de navegação do Chromium sem interceptar nem alterar cargas.
 * URLs completas nunca são persistidas: o consumidor recebe o valor apenas para
 * extrair o host e registrar a categoria do evento.
 */
internal object NavigationDiagnostics {
    fun install(
        webView: WebView,
        emit: (event: String, url: String?) -> Unit
    ): Boolean {
        if (!WebViewFeature.isFeatureSupported(WebViewFeature.NAVIGATION_LISTENER)) {
            emit("NAV_LISTENER indisponível nesta versão do WebView", webView.url)
            return false
        }

        return runCatching {
            WebViewCompat.addNavigationListener(webView, object : NavigationListener {
                override fun onNavigationStarted(navigation: Navigation) {
                    emit(
                        "NAV_START · origem=" + (if (navigation.wasInitiatedByPage()) "página" else "app/navegador") +
                            " · history=${navigation.isHistory()} · reload=${navigation.isReload()} · " +
                            "back=${navigation.isBack()} · forward=${navigation.isForward()} · " +
                            "restore=${navigation.isRestore()} · sameDocument=${navigation.isSameDocument()}",
                        navigation.url
                    )
                }

                override fun onNavigationRedirected(navigation: Navigation) {
                    emit("NAV_REDIRECT · destino intermediário observado pelo Chromium", navigation.url)
                }

                override fun onNavigationCompleted(navigation: Navigation) {
                    emit(
                        "NAV_COMPLETE · commit=${navigation.didCommit()} · " +
                            "errorPage=${navigation.didCommitErrorPage()} · status=${navigation.statusCode}",
                        navigation.url
                    )
                }
            })
            emit("NAV_LISTENER ativado", webView.url)
            true
        }.getOrElse {
            emit("NAV_LISTENER falhou ao instalar · ${it.javaClass.simpleName}", webView.url)
            false
        }
    }
}
