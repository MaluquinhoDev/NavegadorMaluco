# TikTok Web Guard

## Objetivo

Manter o TikTok Web utilizável no navegador, impedindo que o site tente transferir
o usuário para o aplicativo ou para a página de instalação. A proteção não bloqueia
o feed, vídeos, login, comentários, pesquisa ou links internos do TikTok.

## Camadas implementadas

1. **Content script em document-start**
   - Intercepta cliques em links de deep link, TikTok OneLink e páginas de loja que
     identifiquem o pacote oficial do TikTok.
   - Intercepta \`window.open()\`, \`anchor.click()\` e formulários que apontem para
     destinos de instalação.
   - Identifica convites de instalação dentro de diálogos, banners fixos e controles
     com rótulos de abertura/instalação em português ou inglês.
   - Usa MutationObserver para tratar componentes adicionados depois da renderização.
   - Não remove nem oculta elementos do feed ou players de vídeo.

2. **Proteção nativa da navegação**
   - A decisão usa a origem TikTok da aba atual e, em popups \`about:blank\`, também
     a origem da aba-pai.
   - Bloqueia esquemas \`snssdk*\`, \`tiktok:\`, intents de abertura do TikTok,
     OneLink com prefixo \`snssdk\`, e URLs de loja cujo identificador seja um
     pacote conhecido do TikTok.
   - Não depende de \`hasGesture()\`: o botão de instalação pode ser acionado por
     um toque real e ainda assim deve ser bloqueado.
   - Links para outros aplicativos na Play Store permanecem permitidos.

3. **Diagnóstico**
   - Cada bloqueio nativo aparece no relatório da barra como categoria e host.
   - Não registra URL completa, caminho, query, fragmento, cookies ou tokens.

## Por que o caso do relatório é coberto

A cadeia observada foi TikTok → \`snssdk1233.onelink.me\` → \`play.google.com\`.
O primeiro destino é bloqueado enquanto a origem da navegação é TikTok. A página
de instalação da Play Store também é reconhecida pelo parâmetro \`id\` quando o
site tenta acessá-la diretamente.

## Regressão manual

- Abrir \`www.tiktok.com/foryou\`: feed e vídeos continuam funcionando.
- Aguardar o convite de abertura/instalação: o banner/diálogo não deve permanecer.
- Tocar em um vídeo e navegar pelo perfil: permitido.
- Abrir um link externo comum: permitido.
- Tocar em convite para abrir o TikTok: a navegação não deve sair do TikTok Web.
- Abrir um link da Play Store para outro aplicativo: permitido.
- Abrir o TikTok em nova aba e repetir: o bloqueio deve considerar a aba-pai.
- Abrir TikTok em desktop mode: a proteção continua ativa.

## Limites conhecidos

A interface do TikTok muda com frequência. A proteção nativa é a barreira final para
destinos conhecidos; o content script é a camada de supressão visual. Não existe
garantia de remover um prompt cujo texto, seletor e destino sejam completamente
opacos ou que seja desenhado dentro de um vídeo/canvas. O teste final deve ser feito
no WebView instalado e na versão atual do site.
