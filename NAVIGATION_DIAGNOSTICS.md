# Diagnóstico e regressão da barra de endereços

## Instrumentação incluída

- O monitor nativo AndroidX WebKit registra início, cada redirect observado pelo Chromium e conclusão com estado de commit/status HTTP.
- Um identificador efêmero correlaciona início, redirects e conclusão da mesma navegação.
- O ciclo de renderização registra DOMContentLoaded, window.load, First Contentful Paint e Largest Contentful Paint.
- Os callbacks existentes do WebView continuam ativos como fallback e registram origem aparente, gesto, método e indicação de redirect quando disponível.
- O relatório da barra compara host exibido, host real do WebView e host salvo na aba.
- O registro é limitado a 100 eventos e guarda somente host/categoria; não inclui caminho, query, fragmento, cookies, tokens ou conteúdo da página.
- O listener nativo é habilitado apenas quando `WebViewFeature.NAVIGATION_LISTENER` é suportado pelo WebView instalado.

## Matriz manual de regressão

Executar em build debug, limpando os eventos do relatório antes de cada cenário.

| Cenário | Ação | Resultado esperado |
|---|---|---|
| Domínio simples | Digitar `youtube.com` | A barra e o WebView terminam no YouTube; redirects para `www`/ `m` aparecem na mesma navegação. |
| Mudança de domínio | Abrir DuckDuckGo e depois digitar `youtube.com` | A navegação anterior não reassume o WebView. |
| Redirect legítimo ao host anterior | Digitar um domínio que responda com HTTP 301/302 para o site anteriormente aberto | O redirect é aceito como destino final, a barra/aba refletem o host final e a proteção é liberada. |
| Histórico anterior | Abrir Wikipedia, iniciar carga lenta e digitar YouTube | Callbacks antigos não substituem o destino digitado. |
| Link interno | Abrir YouTube e tocar em link interno | Navegação iniciada pela página é identificada como tal e não é bloqueada pela proteção da barra. |
| Redirect HTTP | Usar endpoint de teste 301/302 | Cada destino intermediário observado é registrado e o destino final é coerente. |
| Redirect JavaScript | Testar `location.href` e `location.replace` | Origem página/renderer aparece no listener; URL final é sincronizada. |
| Meta refresh | Abrir página de teste com meta refresh | A troca é observada como navegação subsequente, sem atribuição falsa à barra. |
| Alternância de abas | Iniciar carga e trocar de aba durante o processo | Eventos permanecem associados ao ID da aba correto. |
| Restauração | Fechar e restaurar sessão com várias abas | A restauração é identificada quando o motor fornece essa classificação. |
| Extensão | Repetir com extensão de redirecionamento ligada e desligada | Diferenças de origem/destino ficam visíveis no relatório. |
| Renderização | Aguardar conclusão de cada navegação | NAV_COMPLETE/commit e marcos de renderização ajudam a separar navegação concluída de conteúdo renderizado. |

## Critério de aprovação

Para uma navegação simples, ao final devem coincidir o host da barra, o host do WebView e o host salvo na aba. Em redirects legítimos, o destino final pode diferir do domínio digitado, mas a cadeia deve estar correlacionada e a barra/aba devem refletir o destino final. Falha de commit, página de erro e navegação cancelada não devem ser tratadas como sucesso.

## Limites

O listener de navegação fornece eventos do frame principal; não substitui inspeção de sub-recursos. A matriz é um roteiro de testes manuais, não uma suíte automatizada nem prova de comportamento em aparelho. O caso de redirect HTTP para o host anterior foi tratado separadamente da detecção de callbacks obsoletos; redirects sem confirmação do WebView continuam sujeitos à proteção contra retorno de carga antiga. A compilação do APK valida integração de código, não todos os cenários de navegação.
