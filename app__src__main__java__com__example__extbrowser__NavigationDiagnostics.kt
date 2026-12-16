package com.example.extbrowser

import android.webkit.WebView
import androidx.webkit.Navigation
import androidx.webkit.NavigationListener
import androidx.webkit.Page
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
                    val id = System.identityHashCode(navigation).toString(16)
                    emit(
                        "NAV_START#$id · origem=" + (if (navigation.wasInitiatedByPage()) "página" else "app/navegador") +
                            " · history=${navigation.isHistory()} · reload=${navigation.isReload()} · " +
                            "back=${navigation.isBack()} · forward=${navigation.isForward()} · " +
                            "restore=${navigation.isRestore()} · sameDocument=${navigation.isSameDocument()}",
                        navigation.url
                    )
                }

                override fun onNavigationRedirected(navigation: Navigation) {
                    val id = System.identityHashCode(navigation).toString(16)
                    emit("NAV_REDIRECT#$id · destino intermediário observado pelo Chromium", navigation.url)
                }

                override fun onNavigationCompleted(navigation: Navigation) {
                    val id = System.identityHashCode(navigation).toString(16)
                    emit(
                        "NAV_COMPLETE#$id · commit=${navigation.didCommit()} · " +
                            "errorPage=${navigation.didCommitErrorPage()} · status=${navigation.statusCode}",
                        navigation.url
                    )
                }

                override fun onPageDomContentLoadedEvent(page: Page) {
                    emit("DOM_CONTENT_LOADED · ciclo de renderização", webView.url)
                }

                override fun onPageLoadEvent(page: Page) {
                    emit("WINDOW_LOAD · ciclo de renderização", webView.url)
                }

                override fun onFirstContentfulPaintMillis(page: Page, durationMillis: Long) {
                    emit("FIRST_CONTENTFUL_PAINT · ${durationMillis}ms", webView.url)
                }

                override fun onLargestContentfulPaintMillis(page: Page, durationMillis: Long) {
                    emit("LARGEST_CONTENTFUL_PAINT · ${durationMillis}ms", webView.url)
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
