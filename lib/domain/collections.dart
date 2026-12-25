import '../core/text.dart' show fold;

/// O tipo da coleção que o coração enche; as outras não têm tipo.
const kFavoritesKind = 'favorites';
const kFavoritesName = 'Favoritos';

/// Uma coleção com este nome, criada à mão ou vinda de outro app, é a dos favoritos?
bool isFavoritesName(String name) =>
    const {'favoritos', 'meus favoritos', 'livros favoritos', 'favorites', 'my favorites', 'favourites'}.contains(fold(name.trim()));
