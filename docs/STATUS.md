# Status do projeto (v1.1.0)

## O que existe
| Área | Estado | Verificação |
|---|---|---|
| Navegação (4 abas + botão central "Adicionar livro") | implementado | teste de widget (abas renderizam) |
| Início (lendo agora, meta diária, meta anual, sequência, listas, organizar, estantes, calendário, sorteio, retrospectiva) | implementado | teste de widget |
| Cadastro: **leitor de código de barras ISBN**, ISBN digitado, cadastro manual | implementado | núcleo testado (21+19+9 testes); **câmera NÃO testada em aparelho por mim** |
| Detalhe do livro (status, leituras múltiplas, progresso, sessões, notas, tags, coleções, série, aquisição, localização) | implementado | testes de domínio + widget |
| Cronômetro de leitura persistente + registro manual de sessão | implementado | lógica testada; UI não exercitada em aparelho |
| Memorizar (notas: trecho/reflexão, curtir, buscar, aleatória, compartilhar) | implementado | testes |
| Coleções, séries, tags | implementado | testes |
| **Estantes / prateleiras / posição / `LF-B2-07` / Localizador** | implementado | testes (inserção desloca, reordenar, transferir, remover, índice único) |
| Estatísticas gerais | implementado | teste |
| **Estatísticas por idioma** (livros/páginas/horas, mensal, anual, evolução, %, comparação, filtro de período) | implementado | testes + widget |
| Conquistas (19) | implementado | — |
| Configurações: tema (4), data/hora, cards do Início, idioma padrão, nome do autor, vibração do leitor, metas, cronômetro, notificações, bloqueio (senha + biometria), parabéns | implementado | widget (abre) |
| Backup/restauração local (JSON + capas), exportar CSV/notas, importar CSV | implementado | teste de ida-e-volta do backup |
| Banco v2 + migração a partir do APK v1 | implementado | teste com banco v1 real |

## Limitações conhecidas (honestas)
- **Nenhum teste em aparelho físico foi feito por mim** (não há aparelho/emulador neste ambiente). O leitor depende de você: use a linha de estado no topo do leitor ("câmera / leituras / último") e o Diagnóstico (Perfil › Diagnóstico do leitor, ou 5 toques no título do Início).
- Interface apenas em **português (pt-BR)** — o original tem 14 idiomas de interface; não reproduzidos.
- Sem OCR de texto (usa Cloud Function proprietária no original), sem nuvem/login/anúncios/assinatura (backends proprietários; substituídos por backup local).
- Provedores de metadados testados só com fixtures escritas a partir da documentação das APIs (rede externa bloqueada no ambiente de desenvolvimento); Google Books sem chave pode responder 429.
- Notificações usam agendamento inexato do Android (pode atrasar alguns minutos).
- Estantes: uma localização por livro (exemplares múltiplos adiados — ver `ADVISOR-DECISIONS.md`, Consulta 6).
- Desejos: "Quero ler" e "Não iniciado" são estados distintos; livros adicionados pelo menu "Adicionar à lista de desejos" ficam como Quero ler.
