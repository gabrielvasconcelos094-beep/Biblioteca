# Protocolo de testes do leitor ISBN em aparelho físico

> **Por quê:** o leitor só é considerado concluído quando funciona de forma confiável em aparelho real.
> Este protocolo gera **evidência objetiva** (log exportável) para a Consulta 4 ao Advisor.
> **Estado atual: NENHUM teste em aparelho foi executado** — a sessão de desenvolvimento não tem aparelho.

## Preparação
1. Instale o APK **release** (`app-release.apk`) no celular (permitir "fontes desconhecidas").
2. Imprima `docs/testes/folha-de-codigos.html` em **100 %** (sem "ajustar à página") e tenha **2–3 livros reais** (um com ISBN 978, se possível um 979, um já cadastrado).
3. Abra **Biblioteca** → toque **5 vezes** no título "Biblioteca" para abrir *Diagnóstico do leitor* → botão **Limpar**.
4. Anote: modelo do aparelho, versão do Android, luz do ambiente.

## Matriz (marque ✔/✘ e anote observações)
| # | Condição | Como testar | Resultado esperado | ✔/✘ | Obs. |
|---|---|---|---|---|---|
| 1 | Livro real 978 | Adicionar → Por código de barras → livro real | Lê em ≲ 2 s, card com título/autor/capa/idioma | | |
| 2 | Livro real 979 (ou T3 da folha) | idem | Lê; consulta pode não achar (OK) | | |
| 3 | Iluminação fraca | Apague a luz; sem e com lanterna | Lê com lanterna; sem ela, dica após ~8 s | | |
| 4 | Reflexo/capa plastificada | Incline o livro sob luz direta | Lê ao ajustar; sem travar | | |
| 5 | Tamanhos | Folha em 100 %, 70 %, 50 % (ajuste a impressão) | Lê nos tamanhos razoáveis; use o zoom nos menores | | |
| 6 | Código inclinado | Gire o papel ~10°, ~20°, ~30° | Lê até ~20–30° | | |
| 7 | Perto das bordas | Código na borda da moldura / fora | Só lê dentro da moldura | | |
| 8 | Impressão pouco nítida | Impressão em rascunho, desfocada | Lê ou mostra a dica; nunca ISBN errado | | |
| 9 | Código danificado | Risque/dobre parte das barras | Não aceita ISBN errado (pode não ler) | | |
| 10 | **T5** checksum errado | Escaneie T5 | **Não deve** aparecer card; dica após ~8 s | | |
| 11 | **T6** produto comum (789…) | Escaneie T6 | Mensagem "não é de um livro" | | |
| 12 | **T7** ISSN (977) / **T8** ISMN (979-0) | Escaneie | Mensagens específicas de revista/partitura | | |
| 13 | Livro já cadastrado | Cadastre T1/T2; escaneie de novo | "Este livro já está na sua biblioteca" **antes** de consultar a rede | | |
| 14 | Sem internet | Modo avião → escanear livro novo | ISBN lido; "Sem conexão…"; **Salvar com ISBN e completar depois** | | |
| 15 | Completar depois | Desligue modo avião → faixa amarela → **Completar** | Título/autor/capa preenchidos; campo que você editou não muda | | |
| 16 | Permissão negada | Configurações → Biblioteca → negar câmera; reabrir leitor | Tela explicativa + **Abrir configurações**; ao voltar e permitir, a câmera inicia | | |
| 17 | Interrupção | Escaneando: receba ligação/vá para outro app e volte | Câmera retoma sem travar nem duplicar | | |
| 18 | Lanterna e zoom | Ligue a lanterna; use o slider de zoom | Lanterna acende; zoom altera a imagem | | |
| 19 | Digitar ISBN | "Digitar ISBN": ISBN-10 com X, ISBN-13 com hífens, inválido | Converte ISBN-10→13; inválido mostra motivo | | |
| 20 | Falso positivo | 20 leituras seguidas de livros/códigos variados | **Nenhum** ISBN errado aceito | | |

## Coleta
1. No *Diagnóstico do leitor*, toque em **exportar** (ícone de compartilhar) e envie o `leitor-….json`.
2. Envie também: modelo/Android, fotos/vídeo curtos de qualquer falha, e o que você achou diferente do Bookmory.

## O que o log mostra
`session_start`, `camera_started` (ms para abrir), `detect` (valor, formato, ms desde o início, zoom, lanterna), `progress` (1/2), `accepted` (latências), `rejected` (motivo), `ambiguous`, `hint_shown` (8 s sem ler), `camera_error`, `sheet_closed`, `saved`.

## Critérios de aprovação sugeridos (a confirmar na Consulta 4)
- ≥ 95 % de leitura correta em livros reais com boa luz; mediana de tempo até aceitar ≲ 2 s.
- **0** ISBN errado aceito nos itens 5, 8, 9, 20.
- Todos os estados de erro (13–16) com mensagem correta e sem travar.
