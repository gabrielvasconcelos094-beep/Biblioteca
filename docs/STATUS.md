# Status do projeto (v1.6.0)

## O que existe
| Área | Estado | Verificação |
|---|---|---|
| Navegação (4 abas + botão central "Adicionar livro") | implementado | teste de widget (abas renderizam) |
| Início (lendo agora, meta diária, meta anual, sequência, listas, organizar, estantes, calendário, sorteio, retrospectiva) | implementado | teste de widget |
| Cadastro: **leitor de código de barras ISBN**, ISBN digitado, cadastro manual | implementado | núcleo testado (21+19+9 testes); **câmera confirmada em aparelho pelo usuário (leu 978-65-5921-131-9); consulta de metadados: BrasilAPI + retry + chave opcional do Google Books, só testada com fixtures — aguardando reteste** |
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
| **Capas** (v1.6.0): várias URLs por livro (todas as dos provedores + Open Library por ISBN + Amazon por ISBN-10), testadas em paralelo na ordem de preferência, com validação real da imagem (dimensões lidas do cabeçalho; GIF 1×1, miniaturas e faixas rejeitados); prévia no cadastro = bytes gravados; capa buscada mesmo quando nenhum provedor acha o livro; busca continua depois de salvar. **Capa manual**: tela "Capa do livro" no cadastro, no detalhe (tocar na capa) e na edição — capas desta edição, de outras edições (Google Books por título/autor), fotografar com recorte 2:3, galeria, colar link, tirar a capa; foto reduzida para 1200 px em JPEG. "Buscar capas que faltam" em Configurações › Livros e leitor | implementado | 13 testes (validação, ordem, cadastro com 404 → Amazon, livro não encontrado com capa, capa tardia, escolha do usuário, "sem capa" respeitado, busca em lote, troca apaga o arquivo antigo, recorte) + 5 no pacote + 2 de widget + capturas `capa_1_cadastro.png` e `capa_2_escolha.png`; **não testado em aparelho nem em rede real** |
| **Plano de leitura** (v1.5.0): escolha dos livros da meta (seletor com busca, filtros, coleções e leitor de ISBN; roteiro reordenável), meta de hoje com página-alvo no livro da vez, adiantado/atrasado em dias e páginas, recuperação em 2 semanas, ritmo real (30 dias), previsão de término, prazos por livro, vagas livres e bônus, gráfico previsto × lido, mês a mês; "Na meta de AAAA" no detalhe do livro. Marcações de página datadas (banco v3) | implementado | 13 testes de cálculo com datas fixas (incl. migração v2→v3 e backup) + testes de widget (escolha na cerimônia, edição preserva a lista, números do painel) + capturas `plano_*.png` e `meta_2*.png`; **não testado em aparelho** |
| **Metas anuais por ano** (livros + extras opcionais: páginas, horas, livros em outro idioma; frase) e **cerimônia da meta do próximo ano** (retrospectiva do ano, sugestões e ritmo, extras, ficha de compromisso selada ao segurar o botão, confete, ficha compartilhável); convite no Início em dezembro/janeiro; tela Metas anuais com ritmo, projeção e histórico; parabéns ao bater a meta | implementado (v1.4.0) | 13 testes (domínio + fluxo completo de widget) + 12 capturas em `test/goldens/meta_*.png` (`VISUAL=1 flutter test --update-goldens test/goals_golden_test.dart`); **não testado em aparelho** (vibração, compartilhamento da imagem e confete só vistos em renderização) |
| Banco v2 + migração a partir do APK v1 | implementado | teste com banco v1 real |

## Limitações conhecidas (honestas)
- **Nenhum teste em aparelho físico foi feito por mim** (não há aparelho/emulador neste ambiente). O leitor depende de você: use o Diagnóstico (5 toques no título do Início; o ícone de inseto liga a faixa de depuração sobre a câmera).
- **Interface refeita (v1.2.0)** no estilo do Bookmory a partir das capturas do usuário (Início, Conquista, barra de 4 ícones). Calendário redesenhado (v1.3.0: troca de mês por deslize, resumo do mês, capas com nota, calor por tempo lido, detalhe do dia, seletor de mês); barras superiores curvas e cartões de livro com progresso/nota em todo o app. Memorizar/Perfil só reaproveitam o mesmo estilo; telas internas ainda não foram convertidas. Capturas de conferência: `test/goldens/` (`VISUAL=1 flutter test --update-goldens test/visual_golden_test.dart`).
- Interface apenas em **português (pt-BR)** — o original tem 14 idiomas de interface; não reproduzidos.
- Sem OCR de texto (usa Cloud Function proprietária no original), sem nuvem/login/anúncios/assinatura (backends proprietários; substituídos por backup local).
- Provedores de metadados testados só com fixtures escritas a partir da documentação das APIs (rede externa bloqueada no ambiente de desenvolvimento); Google Books sem chave pode responder 429.
- Notificações usam agendamento inexato do Android (pode atrasar alguns minutos).
- Estantes: uma localização por livro (exemplares múltiplos adiados — ver `ADVISOR-DECISIONS.md`, Consulta 6).
- Plano: o ritmo diário só enxerga páginas registradas a partir da v1.5.0 (sessões já existiam; marcações de página são novas). Livros marcados como lidos sem atualizar as páginas entram inteiros no dia da conclusão. Em livros sem nº de páginas, o plano usa a média.
- Capas: as fontes reais (Google Books, Open Library, Amazon) não são acessíveis neste ambiente, exceto a CDN da Amazon (conferida com o ISBN 978-65-5921-131-9: 317×500). O pedido de versão maior do Google (`fife=w800`) não foi conferido em rede; se falhar, cai na miniatura original. A imagem da Amazon por ISBN-10 é um recurso não documentado e só existe para ISBN 978-. Livros sem ISBN só têm "Outras edições" (busca por título). Câmera e galeria (`image_picker`) e a tela de recorte não foram testadas em aparelho.
- Metas: a ficha usa a fonte mono do sistema (`monospace`); nas capturas de conferência foi usada a DejaVu Sans Mono, então o desenho no aparelho pode variar um pouco.
- Desejos: "Quero ler" e "Não iniciado" são estados distintos; livros adicionados pelo menu "Adicionar à lista de desejos" ficam como Quero ler.
