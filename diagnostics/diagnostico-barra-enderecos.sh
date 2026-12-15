#!/usr/bin/env bash
# Coleta diagnóstico da barra de endereços do Navegador Maluco via ADB.
# Não coleta histórico, conteúdo de páginas, cookies, senhas ou arquivos pessoais.
set -euo pipefail

PACKAGE="com.example.extbrowser"
TAG="AddressDiag"
MODE="${1:-help}"
OUT="${2:-diagnostico-navegador-$(date +%Y%m%d-%H%M%S)}"

need_adb() {
  command -v adb >/dev/null 2>&1 || { echo "ERRO: ADB não encontrado. Instale Android Platform Tools."; exit 1; }
  adb get-state >/dev/null 2>&1 || { echo "ERRO: nenhum dispositivo Android autorizado via USB/ADB."; exit 1; }
}

case "$MODE" in
  start)
    need_adb
    adb logcat -c
    echo "Log limpo. Reproduza o problema no Navegador Maluco."
    echo "Digite, por exemplo, youtube.com e pressione Ir/Enter."
    echo "A captura ao vivo será encerrada com Ctrl+C."
    adb logcat -v threadtime AddressDiag:I chromium:E cr_*:E AndroidRuntime:E '*:S'
    ;;
  collect)
    need_adb
    mkdir -p "$OUT"
    adb shell getprop ro.build.version.release > "$OUT/android-version.txt"
    adb shell getprop ro.build.version.sdk > "$OUT/android-api.txt"
    adb shell dumpsys package "$PACKAGE" > "$OUT/app-package.txt" 2>&1 || true
    adb shell cmd webviewupdate getCurrentWebViewPackage > "$OUT/webview-engine.txt" 2>&1 || true
    adb logcat -d -v threadtime -s AddressDiag:I chromium:E cr_*:E AndroidRuntime:E > "$OUT/address-diagnostic.log"
    echo "Relatório salvo em: $OUT"
    echo "Arquivos: android-version.txt, android-api.txt, app-package.txt, webview-engine.txt, address-diagnostic.log"
    ;;
  *)
    echo "Uso:"
    echo "  $0 start             Limpa o log e acompanha a reprodução em tempo real"
    echo "  $0 collect [pasta]   Coleta relatório após reproduzir o erro"
    echo
    echo "Fluxo: execute 'start', reproduza o problema, encerre com Ctrl+C e execute 'collect'."
    exit 0
    ;;
esac
