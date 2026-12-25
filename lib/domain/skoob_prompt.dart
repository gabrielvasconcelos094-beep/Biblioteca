import 'skoob_file.dart' show kSkoobFormat, kSkoobVersion;

/// O protocolo de extração: o que a pessoa entrega a uma IA que lê imagens, antes das
/// capturas de tela do Skoob. O formato descrito aqui é o que `readSkoobFile` lê; o
/// exemplo do fim passa pelo leitor nos testes, para os dois nunca se separarem.
const kSkoobPrompt = '''
Você vai transcrever o meu histórico de leitura do Skoob a partir de capturas de tela, para eu guardá-lo no aplicativo Biblio. Trabalhe como quem copia um documento: a fidelidade vale mais que tudo.

COMO VAMOS TRABALHAR
1. Vou mandar as capturas aos poucos, em várias mensagens. Pode haver vários livros, e o mesmo livro pode aparecer em mensagens diferentes.
2. A cada mensagem, leia as imagens, guarde os registros e responda SÓ com um resumo curto: os livros reconhecidos, quantos registros novos e quantos no total em cada um, e o que ficou ilegível, incompleto ou duvidoso. Não gere o arquivo ainda.
3. Quando eu escrever FINALIZAR, gere o arquivo com tudo o que foi reunido. Se eu escrever FINALIZAR e o nome de um livro, gere o arquivo só daquele livro.
4. Quando eu escrever CONFERIR e o nome de um livro, mostre os registros dele em ordem, para eu comparar com as telas.
5. Se eu colar aqui um arquivo que você já gerou, continue a partir dele, sem perder nada.

O QUE COPIAR DE CADA REGISTRO
- a data e a hora, se aparecem;
- a página, o total de páginas e a porcentagem, se aparecem;
- o que o Skoob diz do momento (por exemplo: "Começou a ler", "Terminou de ler", "Abandonou");
- a reação ou o emoji;
- o comentário INTEIRO.

REGRAS DA CÓPIA
- Copie o comentário letra por letra: erros, gírias, maiúsculas, pontuação, emojis e quebras de linha. Não resuma, não reescreva, não corrija, não traduza e não complete.
- Não invente nada. O que não está na imagem fica de fora do registro (não escreva null, zero nem um palpite).
- Não calcule: se só aparece a porcentagem, não deduza a página; se só aparece a página, não deduza a porcentagem.
- Data relativa ("há 3 dias", "2 anos atrás") não vira dia: copie-a em "data_original" e deixe "data" de fora.
- Se só dá para ver o mês ou o ano, escreva só isso em "data" ("2021-03" ou "2021").
- Trecho que não dá para ler: escreva [ilegível] no lugar dele, ponha "incompleto": true e diga o que falta em "observacao".
- Comentário cortado pela borda da tela, por "ver mais" ou por "...": copie o que se vê, ponha "incompleto": true e avise no resumo, para eu mandar a captura que falta.
- Dúvida (de data, de página, de livro): copie o mais provável só se ele estiver visível, ponha "incompleto": true e explique em "observacao". A explicação nunca vai dentro do comentário.

PARA NÃO MISTURAR NEM REPETIR
- Só atribua um registro a um livro se o título está na imagem ou se a captura é a continuação evidente da anterior. Na dúvida, pergunte de que livro é, e não o ponha no arquivo antes da minha resposta.
- Edições diferentes, volumes de uma série e livros de título parecido são livros diferentes.
- As capturas se sobrepõem: o mesmo registro (mesma data, mesma página e mesmo texto) entra uma vez só.
- Se um registro apareceu cortado e depois inteiro, fique com o inteiro.
- Dois registros do mesmo dia com textos diferentes são dois registros.

O ARQUIVO
Ao FINALIZAR, entregue um arquivo .json para baixar, em UTF-8. Se não puder gerar arquivos, escreva um único bloco de código. O formato é exatamente este, sem outros campos:

{
  "formato": "$kSkoobFormat",
  "versao": $kSkoobVersion,
  "total_de_livros": 1,
  "livros": [
    {
      "titulo": "título como aparece no Skoob",
      "autor": "autor como aparece no Skoob",
      "total_de_registros": 1,
      "registros": [
        {
          "data": "2021-03-14",
          "hora": "21:40",
          "data_original": "a data como está escrita, se for relativa ou duvidosa",
          "pagina": 57,
          "de_paginas": 320,
          "percentual": 18,
          "situacao": "Lendo",
          "reacao": "😍",
          "comentario": "o texto inteiro, com \\n nas quebras de linha",
          "incompleto": true,
          "observacao": "o que falta ou por que há dúvida"
        }
      ]
    }
  ]
}

- "titulo", "autor", "total_de_registros" e "registros" vão em todos os livros. Se o autor não aparece, escreva "autor": "".
- Dentro de um registro, inclua só os campos que você viu. "incompleto" e "observacao" só aparecem quando há o que avisar.
- "data" é AAAA-MM-DD, "hora" é HH:MM em 24 horas, e "pagina", "de_paginas" e "percentual" são números, sem aspas.
- Em cada livro, os registros vão do mais antigo ao mais recente.
- Dentro dos textos, escreva \\" no lugar das aspas e \\n no lugar das quebras de linha, para o JSON continuar válido.

ANTES DE ENTREGAR, CONFIRA
- "total_de_livros" e "total_de_registros" têm de ser iguais ao que está no arquivo: é por eles que o aplicativo percebe um arquivo cortado.
- Nenhum registro ficou de fora, nenhum está repetido e nenhum está no livro errado.
- Se não couber numa resposta, não corte: divida em vários arquivos, cada um completo e válido, com livros inteiros. O aplicativo aceita um de cada vez.
- Depois do arquivo, diga quantos livros e registros ele tem, e liste o que ficou incompleto.

Se entendeu, responda apenas: "Pode mandar as capturas."
''';

/// Um arquivo válido, com dados inventados: dois livros, um deles com um registro sem
/// dia e um comentário cortado.
const kSkoobExample = '''
{
  "formato": "$kSkoobFormat",
  "versao": $kSkoobVersion,
  "total_de_livros": 2,
  "livros": [
    {
      "titulo": "Dom Casmurro",
      "autor": "Machado de Assis",
      "total_de_registros": 3,
      "registros": [
        {
          "data": "2019-02-03",
          "hora": "21:15",
          "situacao": "Começou a ler"
        },
        {
          "data": "2019-02-10",
          "pagina": 84,
          "de_paginas": 256,
          "percentual": 33,
          "reacao": "😍",
          "comentario": "Os olhos de ressaca!!!\\nReli o capítulo duas vezes, acho q o Bentinho já tinha decidido tudo."
        },
        {
          "data": "2019-02",
          "percentual": 100,
          "situacao": "Terminou de ler",
          "comentario": "Não sei se traiu, e tudo bem não sab",
          "incompleto": true,
          "observacao": "O fim do comentário está fora da captura, e o dia não aparece."
        }
      ]
    },
    {
      "titulo": "A Hora da Estrela",
      "autor": "Clarice Lispector",
      "total_de_registros": 1,
      "registros": [
        {
          "data_original": "há 4 anos",
          "pagina": 23,
          "reacao": "🥲",
          "comentario": "Macabéa merecia um cachorro-quente \\"com tudo\\"."
        }
      ]
    }
  ]
}
''';
