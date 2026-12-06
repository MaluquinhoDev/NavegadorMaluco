# Navegador Maluco para iPhone

Implementação nativa independente para iOS. Não executa o APK Android nem reutiliza classes Kotlin: a navegação usa SwiftUI e WebKit (WKWebView).

## Primeira base implementada
- Navegação HTTP/HTTPS e pesquisa pelo DuckDuckGo.
- Abas independentes e abertura de pop-ups em nova aba.
- Histórico local limitado a 500 entradas.
- Favoritos persistidos localmente.
- Modo de leitura com Mozilla Readability e DOMPurify empacotados no app.
- Controle de velocidade de elementos HTML5 de áudio e vídeo.
- Filtro inicial do YouTube para reduzir recomendações, prateleiras e atalhos de Shorts.

## Ainda não portado
- Tradução offline do Android ML Kit: requer implementação iOS própria e validação por versão do sistema.
- Extensões Android: extensões Safari são extensões de app separadas, com ciclo de instalação e permissões próprios.
- Reprodução em segundo plano, Picture in Picture e player nativo.
- Controle de atenção, temporizadores, biblioteca de vídeos e anotações.
- Importação ZIP de extensões e bloqueio de requisições em nível de rede.

## Compilação
- Xcode 16 ou superior.
- iOS 17.0 ou superior.
- XcodeGen (brew install xcodegen).

```bash
cd ios
xcodegen generate
xcodebuild -project NavegadorMaluco.xcodeproj -scheme NavegadorMaluco -sdk iphonesimulator -configuration Debug -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
```

O workflow iOS Build compila em runner macOS. O artefato gerado é um app para simulador (.app), não um IPA instalável em iPhone físico.

## Limitações
- No Brasil, esta implementação usa o WebKit fornecido pelo iOS. Mecanismos alternativos dependem de elegibilidade regional e entitlements da Apple.
- O filtro do YouTube depende de seletores DOM e não bloqueia anúncios dentro do player.
- O modo leitura depende de o conteúdo principal estar presente no DOM.
- A velocidade depende de o player usar elementos HTML5 video ou audio.
- Favoritos e histórico ficam no armazenamento local do app; não há sincronização.

Readability (Mozilla) e DOMPurify (Cure53) são empacotados localmente. As licenças acompanham os arquivos em Resources.
