import 'package:biblioteca/services/import/incoming.dart';

/// Uma biblioteca de outro app, com um livro que a de exemplo já tem.
IncomingLibrary sampleIncoming() => IncomingLibrary(
      IncomingSource.bookmory,
      [
        for (final (i, (title, author, lang, pages)) in const [
          ('Dom Casmurro', 'Machado de Assis', 'pt', 256),
          ('Vidas Secas', 'Graciliano Ramos', 'pt', 176),
          ('Capitães da Areia', 'Jorge Amado', 'pt', 280),
          ('A Hora da Estrela', 'Clarice Lispector', 'pt', 88),
          ('Quarto de Despejo', 'Carolina Maria de Jesus', 'pt', 200),
          ('Torto Arado', 'Itamar Vieira Junior', 'pt', 264),
          ('Middlemarch', 'George Eliot', 'en', 880),
          ('To the Lighthouse', 'Virginia Woolf', 'en', 209),
          ('Beloved', 'Toni Morrison', 'en', 324),
          ('Germinal', 'Émile Zola', 'fr', 592),
          ('Madame Bovary', 'Gustave Flaubert', 'fr', 430),
          ('Der Zauberberg', 'Thomas Mann', 'de', 1008),
          ('Pedro Páramo', 'Juan Rulfo', 'es', 136),
          ('Rayuela', 'Julio Cortázar', 'es', 600),
          ('Memorial do Convento', 'José Saramago', 'pt', 352),
          ('Ficciones', 'Jorge Luis Borges', 'es', 224),
        ].indexed)
          IncomingBook(
            title: title,
            authors: [author],
            language: lang,
            languageGuessed: true,
            pages: pages,
            wished: i > 12,
            reads: i > 12
                ? const []
                : [IncomingRead(i == 6 ? 'reading' : (i == 11 ? 'gaveUp' : 'done'), start: DateTime(2025, 1 + i % 12, 3), end: i == 6 ? null : DateTime(2025, 1 + i % 12, 20), page: 80)],
            notes: i == 3 ? const [IncomingNote('quote', 'Uma frase para guardar.', page: 12)] : const [],
            tags: i.isEven ? const ['clássicos'] : const [],
            collections: i == 5 ? const ['Clube do livro'] : const [],
          ),
      ],
      yearGoals: const {2024: 20, 2025: 24},
      remarks: const ['Um livro tinha um código que não é ISBN: entra sem ele.'],
    );
