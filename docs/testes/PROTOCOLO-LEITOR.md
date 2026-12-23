# Protocolo de testes do leitor num celular

O leitor de ISBN só está concluído quando funciona num aparelho de verdade. Este roteiro leva uns 20 minutos e termina num registro que mostra, leitura por leitura, o que aconteceu.

**O que já foi conferido:** no Android 9 emulado, com câmera virtual, o app lê códigos EAN-13 reais, recusa os que não são de livro, lê o número impresso, a prateleira em sequência e a etiqueta. O emulador não tem foco, reflexo, tremor nem pouca luz. É isso que falta aqui.

## Preparação

1. Instale o APK de release no celular (o Android pede para permitir a origem).
2. Imprima [`folha-de-codigos.html`](folha-de-codigos.html) em 100 %, sem "ajustar à página". Separe dois ou três livros de verdade, um deles já cadastrado, e se possível um com ISBN 979.
3. Em **Perfil**, abra **Diagnóstico do leitor** (ou toque cinco vezes no título do Início) e toque em **Limpar**.
4. Anote o modelo do celular, a versão do Android e a luz do ambiente.

O leitor abre pelo botão **+**, **Ler código de barras (ISBN)**.

## Matriz

Marque ✔ ou ✘ e anote o que estranhar.

| # | Condição | Como testar | O que deve acontecer | ✔/✘ |
|---|---|---|---|---|
| 1 | Livro real 978 | Aponte para o código da contracapa | Lê em até 2 s, vibra, e a ficha traz título, autor, capa e idioma | |
| 2 | Livro real 979 (ou T3) | O mesmo | Lê. A busca pode não achar o livro, e aí ele entra com o ISBN | |
| 3 | Pouca luz | Apague a luz, sem e com a lanterna | Lê com a lanterna. Sem ela, a dica aparece depois de uns 8 s | |
| 4 | Capa que reflete | Incline o livro sob luz direta | Lê ao mudar o ângulo, sem travar | |
| 5 | Tamanhos | Folha impressa a 100 %, 70 % e 50 % | Lê. Nos menores, use o zoom | |
| 6 | Código torto | Gire o papel 10°, 20°, 30° | Lê até uns 20° ou 30° | |
| 7 | Perto da borda | Código na borda da moldura e fora dela | Só lê dentro da moldura | |
| 8 | Impressão ruim | Impressão em rascunho | Lê ou mostra a dica. Nunca um ISBN errado | |
| 9 | Código danificado | Risque ou dobre parte das barras | Pode não ler. Nunca um ISBN errado | |
| 10 | Dígito errado (T5) | Escaneie T5 | Nada é aceito | |
| 11 | Produto comum (T6) | Escaneie T6 | Diz que não é de livro | |
| 12 | Revista (T7) e partitura (T8) | Escaneie | Mensagem própria de cada um | |
| 13 | Livro que já é seu | Escaneie um livro cadastrado | Diz que ele já está na biblioteca e oferece o que fazer com ele, sem consultar a internet | |
| 14 | Sem internet | Modo avião, livro novo | O ISBN é lido e dá para **Salvar com ISBN e completar depois** | |
| 15 | Completar depois | Desligue o modo avião e abra o app | Título, autor e capa entram sozinhos. O que você editou não muda | |
| 16 | Permissão negada | Negue a câmera nas configurações do Android | Explica e oferece **Abrir configurações**. Ao voltar com a permissão, a câmera abre | |
| 17 | Interrupção | Atenda uma ligação ou troque de app no meio | A câmera volta sem travar | |
| 18 | Lanterna e zoom | Use os dois | A lanterna acende e a imagem aproxima | |
| 19 | Número impresso | Botão **Número impresso**, foto da linha do ISBN na folha de rosto | Acha o ISBN. Se houver mais de um, pergunta qual é | |
| 20 | Digitar | Botão **Digitar ISBN**: um ISBN-10 com X, um com hífens, um errado | Converte o de 10. O errado diz o motivo | |
| 21 | Prateleira inteira | **+**, **Ler uma prateleira inteira**, dez livros em sequência | Cada um entra uma vez só, na ordem lida. A conferência no fim guarda todos no lugar | |
| 22 | Etiqueta | Imprima uma etiqueta em **Estantes** e leia no meio da sequência | Os livros vão para aquela prateleira | |
| 23 | Falso positivo | Vinte leituras seguidas de livros e códigos variados | Nenhum ISBN errado é aceito | |

## Coleta

1. Volte ao **Diagnóstico do leitor**, toque em **Exportar e compartilhar** e mande o arquivo.
2. Mande junto o modelo, a versão do Android e um vídeo curto de qualquer falha.

O registro guarda a abertura da câmera e o tempo que levou (`camera_started`), cada código visto (`detect`), a contagem de leituras iguais (`progress`), o que foi aceito e em quanto tempo (`accepted`), o que foi recusado e por quê (`rejected`), dois códigos no quadro (`ambiguous`), a dica (`hint_shown`), a etiqueta (`shelf_label`), o número impresso (`printed_isbn`) e os erros da câmera (`camera_error`). Ele não guarda fotos.

## Para dar o leitor por concluído

- 95 % ou mais de leituras certas em livros reais com boa luz, na metade das vezes em até 2 s.
- Nenhum ISBN errado aceito nos itens 5, 8, 9, 10 e 23.
- Itens 13 a 17 com a mensagem certa e sem travar.
