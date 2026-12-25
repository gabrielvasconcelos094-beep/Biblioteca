# Histórico do Skoob no Biblio

O que há aqui:

- [`instrucoes-para-a-ia.txt`](instrucoes-para-a-ia.txt): o texto que se cola na conversa com a IA antes das capturas. É o mesmo que o aplicativo copia.
- [`exemplo.json`](exemplo.json): um arquivo válido, com dados inventados.

Os dois são gerados de `lib/domain/skoob_prompt.dart`, e `test/skoob_test.dart` falha se um deles deixar de ser igual ao do aplicativo ou de passar pelo leitor.

## Viabilidade

Avaliada antes de implementar. Conclusão: **viável e de baixo risco**, desde que o histórico do Skoob fique numa tabela própria.

| Questão | Avaliação |
|---|---|
| Banco | Uma tabela nova (`skoob_entries`, esquema 12), ligada a `books`. A migração só cria a tabela: nenhuma coluna ou linha existente muda. |
| Histórico do Biblio | Guardar esses registros junto das leituras exigiria excluí-los de dezenas de cálculos (progresso, ciclos, ritmo, estatísticas, retrospectiva, Gostômetro). Numa tabela que nenhum desses cálculos lê, o isolamento é por construção. |
| Estabilidade | Gravação numa transação única, com a contagem conferida no fim; cópia de segurança antes; desfazer depois. |
| Desempenho | Só texto. Cada livro lê apenas os seus registros, por um índice em memória. Testado com 300 registros num livro. |
| Extração por IA | É o ponto fraco, e não está no controle do aplicativo: uma IA pode errar ao ler uma imagem. O protocolo, os totais declarados, os avisos de registro incompleto e a conferência diminuem o risco; não o eliminam. Convém comparar alguns registros com as capturas. |

Não foi avaliado: a qualidade da extração em capturas reais do Skoob, que não fizeram parte deste trabalho.

## Como usar

1. Perfil, Sobre o Biblio: sete toques seguidos na versão ligam as **Opções de desenvolvedor** (outros sete desligam). Elas aparecem no Perfil.
2. Opções de desenvolvedor, **Importar histórico do Skoob**, Copiar as instruções. Cole-as numa conversa nova com uma IA que leia imagens.
3. Mande as capturas aos poucos. Abra os comentários longos antes de capturar, e faça cada captura repetir um pedaço da anterior.
4. Escreva `CONFERIR` e o título para comparar um livro com as telas; escreva `FINALIZAR` para receber o arquivo.
5. No Biblio, escolha o arquivo ou cole a resposta. Confira os livros e confirme.

Com muitos livros, é melhor um arquivo a cada dois ou três: a IA erra menos em respostas curtas. Se a conversa ficar longa, abra outra, cole as instruções e o último arquivo, e continue.

## Formato, versão 1

JSON em UTF-8. O leitor aceita texto em volta (a resposta inteira da IA) e mais de um bloco.

| Campo | O que é |
|---|---|
| `formato` | sempre `"biblio-skoob"` |
| `versao` | `1`. Um número maior é recusado com a orientação de atualizar o aplicativo; os arquivos da versão 1 continuarão a ser lidos |
| `total_de_livros` | para perceber um arquivo com livros a menos |
| `livros[].titulo`, `autor` | como aparecem no Skoob |
| `livros[].total_de_registros` | para perceber um livro com registros a menos |
| `registros[].data` | `AAAA-MM-DD`, `AAAA-MM` ou `AAAA` |
| `hora` | `HH:MM` |
| `data_original` | a data como está escrita, quando é relativa ou duvidosa |
| `pagina`, `de_paginas`, `percentual` | números |
| `situacao`, `reacao`, `comentario` | textos, sem alteração |
| `incompleto`, `observacao` | o que falta no registro, e por quê |

Todos os campos de um registro são opcionais. O que não veio fica vazio; nada é calculado nem deduzido.

## O que o aplicativo garante

- **Livro certo.** Só associa sozinho quando título e autor coincidem com um único livro. No resto, mostra os parecidos e espera a escolha. Nunca cria livros.
- **Sem repetição.** Um registro igual a outro já guardado não entra. Um parecido (o mesmo dia com o texto cortado, por exemplo) aparece ao lado do outro para a pessoa decidir.
- **Sem parcial por inteiro.** Um arquivo cortado é recusado. Um livro com menos registros do que o declarado começa desligado, com o aviso.
- **Nada muda no resto.** Os registros não entram em progresso, datas, releituras, diário, Gostômetro nem estatísticas. Ficam na ficha do livro, em "Histórico do Skoob", e vão na cópia de segurança e na exportação das notas, com o nome de onde vieram.
- **Volta atrás.** Cada importação pode ser desfeita logo depois ou apagada mais tarde, inteira ou registro por registro.
