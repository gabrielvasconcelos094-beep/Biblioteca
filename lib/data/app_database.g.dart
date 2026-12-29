// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $BooksTable extends Books with TableInfo<$BooksTable, BookRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BooksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _isbn13Meta = const VerificationMeta('isbn13');
  @override
  late final GeneratedColumn<String> isbn13 = GeneratedColumn<String>(
    'isbn13',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _subtitleMeta = const VerificationMeta(
    'subtitle',
  );
  @override
  late final GeneratedColumn<String> subtitle = GeneratedColumn<String>(
    'subtitle',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _authorsMeta = const VerificationMeta(
    'authors',
  );
  @override
  late final GeneratedColumn<String> authors = GeneratedColumn<String>(
    'authors',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _publisherMeta = const VerificationMeta(
    'publisher',
  );
  @override
  late final GeneratedColumn<String> publisher = GeneratedColumn<String>(
    'publisher',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _publishedYearMeta = const VerificationMeta(
    'publishedYear',
  );
  @override
  late final GeneratedColumn<int> publishedYear = GeneratedColumn<int>(
    'published_year',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _pageCountMeta = const VerificationMeta(
    'pageCount',
  );
  @override
  late final GeneratedColumn<int> pageCount = GeneratedColumn<int>(
    'page_count',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _languageCodeMeta = const VerificationMeta(
    'languageCode',
  );
  @override
  late final GeneratedColumn<String> languageCode = GeneratedColumn<String>(
    'language_code',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _descriptionMeta = const VerificationMeta(
    'description',
  );
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _coverFileMeta = const VerificationMeta(
    'coverFile',
  );
  @override
  late final GeneratedColumn<String> coverFile = GeneratedColumn<String>(
    'cover_file',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _metadataStatusMeta = const VerificationMeta(
    'metadataStatus',
  );
  @override
  late final GeneratedColumn<String> metadataStatus = GeneratedColumn<String>(
    'metadata_status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _userEditedFieldsMeta = const VerificationMeta(
    'userEditedFields',
  );
  @override
  late final GeneratedColumn<String> userEditedFields = GeneratedColumn<String>(
    'user_edited_fields',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _ratingMeta = const VerificationMeta('rating');
  @override
  late final GeneratedColumn<double> rating = GeneratedColumn<double>(
    'rating',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _seriesNameMeta = const VerificationMeta(
    'seriesName',
  );
  @override
  late final GeneratedColumn<String> seriesName = GeneratedColumn<String>(
    'series_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _seriesIndexMeta = const VerificationMeta(
    'seriesIndex',
  );
  @override
  late final GeneratedColumn<double> seriesIndex = GeneratedColumn<double>(
    'series_index',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _wishlistMeta = const VerificationMeta(
    'wishlist',
  );
  @override
  late final GeneratedColumn<bool> wishlist = GeneratedColumn<bool>(
    'wishlist',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("wishlist" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _acquisitionMeta = const VerificationMeta(
    'acquisition',
  );
  @override
  late final GeneratedColumn<String> acquisition = GeneratedColumn<String>(
    'acquisition',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('owned'),
  );
  static const VerificationMeta _priceMeta = const VerificationMeta('price');
  @override
  late final GeneratedColumn<double> price = GeneratedColumn<double>(
    'price',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _acquiredAtMeta = const VerificationMeta(
    'acquiredAt',
  );
  @override
  late final GeneratedColumn<DateTime> acquiredAt = GeneratedColumn<DateTime>(
    'acquired_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _dueAtMeta = const VerificationMeta('dueAt');
  @override
  late final GeneratedColumn<DateTime> dueAt = GeneratedColumn<DateTime>(
    'due_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _formatMeta = const VerificationMeta('format');
  @override
  late final GeneratedColumn<String> format = GeneratedColumn<String>(
    'format',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _originalLanguageMeta = const VerificationMeta(
    'originalLanguage',
  );
  @override
  late final GeneratedColumn<String> originalLanguage = GeneratedColumn<String>(
    'original_language',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _translatorsMeta = const VerificationMeta(
    'translators',
  );
  @override
  late final GeneratedColumn<String> translators = GeneratedColumn<String>(
    'translators',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _coverColorMeta = const VerificationMeta(
    'coverColor',
  );
  @override
  late final GeneratedColumn<int> coverColor = GeneratedColumn<int>(
    'cover_color',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _originCountryMeta = const VerificationMeta(
    'originCountry',
  );
  @override
  late final GeneratedColumn<String> originCountry = GeneratedColumn<String>(
    'origin_country',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _originalYearMeta = const VerificationMeta(
    'originalYear',
  );
  @override
  late final GeneratedColumn<int> originalYear = GeneratedColumn<int>(
    'original_year',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _digitalMeta = const VerificationMeta(
    'digital',
  );
  @override
  late final GeneratedColumn<String> digital = GeneratedColumn<String>(
    'digital',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _digitalBoughtMeta = const VerificationMeta(
    'digitalBought',
  );
  @override
  late final GeneratedColumn<bool> digitalBought = GeneratedColumn<bool>(
    'digital_bought',
    aliasedName,
    true,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("digital_bought" IN (0, 1))',
    ),
  );
  static const VerificationMeta _digitalPriceMeta = const VerificationMeta(
    'digitalPrice',
  );
  @override
  late final GeneratedColumn<double> digitalPrice = GeneratedColumn<double>(
    'digital_price',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _digitalAtMeta = const VerificationMeta(
    'digitalAt',
  );
  @override
  late final GeneratedColumn<DateTime> digitalAt = GeneratedColumn<DateTime>(
    'digital_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _spineColorMeta = const VerificationMeta(
    'spineColor',
  );
  @override
  late final GeneratedColumn<int> spineColor = GeneratedColumn<int>(
    'spine_color',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _pageSecondsMeta = const VerificationMeta(
    'pageSeconds',
  );
  @override
  late final GeneratedColumn<double> pageSeconds = GeneratedColumn<double>(
    'page_seconds',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _wholeSecondsMeta = const VerificationMeta(
    'wholeSeconds',
  );
  @override
  late final GeneratedColumn<int> wholeSeconds = GeneratedColumn<int>(
    'whole_seconds',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _editionMeta = const VerificationMeta(
    'edition',
  );
  @override
  late final GeneratedColumn<String> edition = GeneratedColumn<String>(
    'edition',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    isbn13,
    title,
    subtitle,
    authors,
    publisher,
    publishedYear,
    pageCount,
    languageCode,
    description,
    coverFile,
    metadataStatus,
    userEditedFields,
    createdAt,
    updatedAt,
    rating,
    seriesName,
    seriesIndex,
    wishlist,
    acquisition,
    price,
    acquiredAt,
    dueAt,
    format,
    originalLanguage,
    translators,
    coverColor,
    originCountry,
    originalYear,
    digital,
    digitalBought,
    digitalPrice,
    digitalAt,
    spineColor,
    pageSeconds,
    wholeSeconds,
    edition,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'books';
  @override
  VerificationContext validateIntegrity(
    Insertable<BookRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('isbn13')) {
      context.handle(
        _isbn13Meta,
        isbn13.isAcceptableOrUnknown(data['isbn13']!, _isbn13Meta),
      );
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('subtitle')) {
      context.handle(
        _subtitleMeta,
        subtitle.isAcceptableOrUnknown(data['subtitle']!, _subtitleMeta),
      );
    }
    if (data.containsKey('authors')) {
      context.handle(
        _authorsMeta,
        authors.isAcceptableOrUnknown(data['authors']!, _authorsMeta),
      );
    }
    if (data.containsKey('publisher')) {
      context.handle(
        _publisherMeta,
        publisher.isAcceptableOrUnknown(data['publisher']!, _publisherMeta),
      );
    }
    if (data.containsKey('published_year')) {
      context.handle(
        _publishedYearMeta,
        publishedYear.isAcceptableOrUnknown(
          data['published_year']!,
          _publishedYearMeta,
        ),
      );
    }
    if (data.containsKey('page_count')) {
      context.handle(
        _pageCountMeta,
        pageCount.isAcceptableOrUnknown(data['page_count']!, _pageCountMeta),
      );
    }
    if (data.containsKey('language_code')) {
      context.handle(
        _languageCodeMeta,
        languageCode.isAcceptableOrUnknown(
          data['language_code']!,
          _languageCodeMeta,
        ),
      );
    }
    if (data.containsKey('description')) {
      context.handle(
        _descriptionMeta,
        description.isAcceptableOrUnknown(
          data['description']!,
          _descriptionMeta,
        ),
      );
    }
    if (data.containsKey('cover_file')) {
      context.handle(
        _coverFileMeta,
        coverFile.isAcceptableOrUnknown(data['cover_file']!, _coverFileMeta),
      );
    }
    if (data.containsKey('metadata_status')) {
      context.handle(
        _metadataStatusMeta,
        metadataStatus.isAcceptableOrUnknown(
          data['metadata_status']!,
          _metadataStatusMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_metadataStatusMeta);
    }
    if (data.containsKey('user_edited_fields')) {
      context.handle(
        _userEditedFieldsMeta,
        userEditedFields.isAcceptableOrUnknown(
          data['user_edited_fields']!,
          _userEditedFieldsMeta,
        ),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMeta);
    }
    if (data.containsKey('rating')) {
      context.handle(
        _ratingMeta,
        rating.isAcceptableOrUnknown(data['rating']!, _ratingMeta),
      );
    }
    if (data.containsKey('series_name')) {
      context.handle(
        _seriesNameMeta,
        seriesName.isAcceptableOrUnknown(data['series_name']!, _seriesNameMeta),
      );
    }
    if (data.containsKey('series_index')) {
      context.handle(
        _seriesIndexMeta,
        seriesIndex.isAcceptableOrUnknown(
          data['series_index']!,
          _seriesIndexMeta,
        ),
      );
    }
    if (data.containsKey('wishlist')) {
      context.handle(
        _wishlistMeta,
        wishlist.isAcceptableOrUnknown(data['wishlist']!, _wishlistMeta),
      );
    }
    if (data.containsKey('acquisition')) {
      context.handle(
        _acquisitionMeta,
        acquisition.isAcceptableOrUnknown(
          data['acquisition']!,
          _acquisitionMeta,
        ),
      );
    }
    if (data.containsKey('price')) {
      context.handle(
        _priceMeta,
        price.isAcceptableOrUnknown(data['price']!, _priceMeta),
      );
    }
    if (data.containsKey('acquired_at')) {
      context.handle(
        _acquiredAtMeta,
        acquiredAt.isAcceptableOrUnknown(data['acquired_at']!, _acquiredAtMeta),
      );
    }
    if (data.containsKey('due_at')) {
      context.handle(
        _dueAtMeta,
        dueAt.isAcceptableOrUnknown(data['due_at']!, _dueAtMeta),
      );
    }
    if (data.containsKey('format')) {
      context.handle(
        _formatMeta,
        format.isAcceptableOrUnknown(data['format']!, _formatMeta),
      );
    }
    if (data.containsKey('original_language')) {
      context.handle(
        _originalLanguageMeta,
        originalLanguage.isAcceptableOrUnknown(
          data['original_language']!,
          _originalLanguageMeta,
        ),
      );
    }
    if (data.containsKey('translators')) {
      context.handle(
        _translatorsMeta,
        translators.isAcceptableOrUnknown(
          data['translators']!,
          _translatorsMeta,
        ),
      );
    }
    if (data.containsKey('cover_color')) {
      context.handle(
        _coverColorMeta,
        coverColor.isAcceptableOrUnknown(data['cover_color']!, _coverColorMeta),
      );
    }
    if (data.containsKey('origin_country')) {
      context.handle(
        _originCountryMeta,
        originCountry.isAcceptableOrUnknown(
          data['origin_country']!,
          _originCountryMeta,
        ),
      );
    }
    if (data.containsKey('original_year')) {
      context.handle(
        _originalYearMeta,
        originalYear.isAcceptableOrUnknown(
          data['original_year']!,
          _originalYearMeta,
        ),
      );
    }
    if (data.containsKey('digital')) {
      context.handle(
        _digitalMeta,
        digital.isAcceptableOrUnknown(data['digital']!, _digitalMeta),
      );
    }
    if (data.containsKey('digital_bought')) {
      context.handle(
        _digitalBoughtMeta,
        digitalBought.isAcceptableOrUnknown(
          data['digital_bought']!,
          _digitalBoughtMeta,
        ),
      );
    }
    if (data.containsKey('digital_price')) {
      context.handle(
        _digitalPriceMeta,
        digitalPrice.isAcceptableOrUnknown(
          data['digital_price']!,
          _digitalPriceMeta,
        ),
      );
    }
    if (data.containsKey('digital_at')) {
      context.handle(
        _digitalAtMeta,
        digitalAt.isAcceptableOrUnknown(data['digital_at']!, _digitalAtMeta),
      );
    }
    if (data.containsKey('spine_color')) {
      context.handle(
        _spineColorMeta,
        spineColor.isAcceptableOrUnknown(data['spine_color']!, _spineColorMeta),
      );
    }
    if (data.containsKey('page_seconds')) {
      context.handle(
        _pageSecondsMeta,
        pageSeconds.isAcceptableOrUnknown(
          data['page_seconds']!,
          _pageSecondsMeta,
        ),
      );
    }
    if (data.containsKey('whole_seconds')) {
      context.handle(
        _wholeSecondsMeta,
        wholeSeconds.isAcceptableOrUnknown(
          data['whole_seconds']!,
          _wholeSecondsMeta,
        ),
      );
    }
    if (data.containsKey('edition')) {
      context.handle(
        _editionMeta,
        edition.isAcceptableOrUnknown(data['edition']!, _editionMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  BookRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BookRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      isbn13: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}isbn13'],
      ),
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      subtitle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}subtitle'],
      ),
      authors: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}authors'],
      )!,
      publisher: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}publisher'],
      ),
      publishedYear: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}published_year'],
      ),
      pageCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}page_count'],
      ),
      languageCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}language_code'],
      ),
      description: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description'],
      ),
      coverFile: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cover_file'],
      ),
      metadataStatus: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}metadata_status'],
      )!,
      userEditedFields: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}user_edited_fields'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
      rating: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}rating'],
      ),
      seriesName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}series_name'],
      ),
      seriesIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}series_index'],
      ),
      wishlist: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}wishlist'],
      )!,
      acquisition: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}acquisition'],
      )!,
      price: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}price'],
      ),
      acquiredAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}acquired_at'],
      ),
      dueAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}due_at'],
      ),
      format: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}format'],
      ),
      originalLanguage: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}original_language'],
      ),
      translators: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}translators'],
      )!,
      coverColor: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}cover_color'],
      ),
      originCountry: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}origin_country'],
      ),
      originalYear: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}original_year'],
      ),
      digital: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}digital'],
      ),
      digitalBought: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}digital_bought'],
      ),
      digitalPrice: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}digital_price'],
      ),
      digitalAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}digital_at'],
      ),
      spineColor: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}spine_color'],
      ),
      pageSeconds: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}page_seconds'],
      ),
      wholeSeconds: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}whole_seconds'],
      ),
      edition: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}edition'],
      ),
    );
  }

  @override
  $BooksTable createAlias(String alias) {
    return $BooksTable(attachedDatabase, alias);
  }
}

class BookRow extends DataClass implements Insertable<BookRow> {
  final int id;

  /// ISBN-13 canônico; NULL para livros sem ISBN. A unicidade é um ÍNDICE
  /// PARCIAL (criado na migração), não uma constraint de coluna: assim pode ser
  /// removida sem reconstruir a tabela (exemplares múltiplos — Consulta 5).
  final String? isbn13;
  final String title;
  final String? subtitle;

  /// Lista JSON de autores.
  final String authors;
  final String? publisher;
  final int? publishedYear;
  final int? pageCount;

  /// ISO 639-1 do idioma da EDIÇÃO lida (base das estatísticas por idioma).
  final String? languageCode;
  final String? description;

  /// Caminho RELATIVO da capa dentro de `covers/` (resolvido em tempo de execução).
  final String? coverFile;
  final String metadataStatus;

  /// Campos editados pelo usuário (lista JSON): o preenchimento tardio não os sobrescreve.
  final String userEditedFields;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// A última nota dada, de 0 a 5 (passos de 0,5); NULL = sem avaliação. A de cada
  /// leitura fica em [Reads.rating]; esta é sempre a da mais recente que tem nota.
  final double? rating;
  final String? seriesName;
  final double? seriesIndex;

  /// "Quero ler": só a vontade. Desde a v9 não diz nada sobre a posse, que está em
  /// [acquisition] e em [digital] (veja `domain/possession.dart`).
  final bool wishlist;

  /// O exemplar IMPRESSO: owned | purchased | rented | borrowed | none (não tenho).
  /// [price], [acquiredAt] e [dueAt] são dele.
  final String acquisition;
  final double? price;
  final DateTime? acquiredAt;

  /// Devolução (aluguel/empréstimo).
  final DateTime? dueAt;

  /// print | ebook | audio (NULL = não informado).
  final String? format;

  /// Idioma ORIGINAL da obra (ISO 639-1): separa "li no original" de "li a
  /// tradução". [languageCode] continua sendo o idioma da edição lida.
  final String? originalLanguage;

  /// Lista JSON de tradutores.
  final String translators;

  /// Cor dominante da capa (ARGB), calculada uma vez: lombada na estante visual.
  final int? coverColor;

  /// País onde o livro foi escrito (ISO 3166-1, duas letras).
  final String? originCountry;

  /// Ano em que a obra foi escrita; negativo = antes de Cristo.
  /// [publishedYear] continua sendo o ano da edição.
  final int? originalYear;

  /// O exemplar DIGITAL, à parte do impresso: um livro pode estar nos dois acervos.
  /// kindle | other (outro formato digital); nulo = não tenho.
  final String? digital;

  /// O digital foi comprado? Nulo = não se disse.
  final bool? digitalBought;
  final double? digitalPrice;
  final DateTime? digitalAt;

  /// A cor da lombada dita pela pessoa (ARGB); nulo = a que o app tirou da capa, em
  /// [coverColor]. Trocar a capa não mexe nela.
  final int? spineColor;

  /// Quanto a pessoa leva neste livro, dito por ela: segundos por página ou, pelo que
  /// falta no Kindle, o livro inteiro. Só um dos dois tem valor.
  final double? pageSeconds;
  final int? wholeSeconds;

  /// Que edição é esta, por extenso: "Bilíngue", "2ª edição", "Caixa 80".
  final String? edition;
  const BookRow({
    required this.id,
    this.isbn13,
    required this.title,
    this.subtitle,
    required this.authors,
    this.publisher,
    this.publishedYear,
    this.pageCount,
    this.languageCode,
    this.description,
    this.coverFile,
    required this.metadataStatus,
    required this.userEditedFields,
    required this.createdAt,
    required this.updatedAt,
    this.rating,
    this.seriesName,
    this.seriesIndex,
    required this.wishlist,
    required this.acquisition,
    this.price,
    this.acquiredAt,
    this.dueAt,
    this.format,
    this.originalLanguage,
    required this.translators,
    this.coverColor,
    this.originCountry,
    this.originalYear,
    this.digital,
    this.digitalBought,
    this.digitalPrice,
    this.digitalAt,
    this.spineColor,
    this.pageSeconds,
    this.wholeSeconds,
    this.edition,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    if (!nullToAbsent || isbn13 != null) {
      map['isbn13'] = Variable<String>(isbn13);
    }
    map['title'] = Variable<String>(title);
    if (!nullToAbsent || subtitle != null) {
      map['subtitle'] = Variable<String>(subtitle);
    }
    map['authors'] = Variable<String>(authors);
    if (!nullToAbsent || publisher != null) {
      map['publisher'] = Variable<String>(publisher);
    }
    if (!nullToAbsent || publishedYear != null) {
      map['published_year'] = Variable<int>(publishedYear);
    }
    if (!nullToAbsent || pageCount != null) {
      map['page_count'] = Variable<int>(pageCount);
    }
    if (!nullToAbsent || languageCode != null) {
      map['language_code'] = Variable<String>(languageCode);
    }
    if (!nullToAbsent || description != null) {
      map['description'] = Variable<String>(description);
    }
    if (!nullToAbsent || coverFile != null) {
      map['cover_file'] = Variable<String>(coverFile);
    }
    map['metadata_status'] = Variable<String>(metadataStatus);
    map['user_edited_fields'] = Variable<String>(userEditedFields);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    if (!nullToAbsent || rating != null) {
      map['rating'] = Variable<double>(rating);
    }
    if (!nullToAbsent || seriesName != null) {
      map['series_name'] = Variable<String>(seriesName);
    }
    if (!nullToAbsent || seriesIndex != null) {
      map['series_index'] = Variable<double>(seriesIndex);
    }
    map['wishlist'] = Variable<bool>(wishlist);
    map['acquisition'] = Variable<String>(acquisition);
    if (!nullToAbsent || price != null) {
      map['price'] = Variable<double>(price);
    }
    if (!nullToAbsent || acquiredAt != null) {
      map['acquired_at'] = Variable<DateTime>(acquiredAt);
    }
    if (!nullToAbsent || dueAt != null) {
      map['due_at'] = Variable<DateTime>(dueAt);
    }
    if (!nullToAbsent || format != null) {
      map['format'] = Variable<String>(format);
    }
    if (!nullToAbsent || originalLanguage != null) {
      map['original_language'] = Variable<String>(originalLanguage);
    }
    map['translators'] = Variable<String>(translators);
    if (!nullToAbsent || coverColor != null) {
      map['cover_color'] = Variable<int>(coverColor);
    }
    if (!nullToAbsent || originCountry != null) {
      map['origin_country'] = Variable<String>(originCountry);
    }
    if (!nullToAbsent || originalYear != null) {
      map['original_year'] = Variable<int>(originalYear);
    }
    if (!nullToAbsent || digital != null) {
      map['digital'] = Variable<String>(digital);
    }
    if (!nullToAbsent || digitalBought != null) {
      map['digital_bought'] = Variable<bool>(digitalBought);
    }
    if (!nullToAbsent || digitalPrice != null) {
      map['digital_price'] = Variable<double>(digitalPrice);
    }
    if (!nullToAbsent || digitalAt != null) {
      map['digital_at'] = Variable<DateTime>(digitalAt);
    }
    if (!nullToAbsent || spineColor != null) {
      map['spine_color'] = Variable<int>(spineColor);
    }
    if (!nullToAbsent || pageSeconds != null) {
      map['page_seconds'] = Variable<double>(pageSeconds);
    }
    if (!nullToAbsent || wholeSeconds != null) {
      map['whole_seconds'] = Variable<int>(wholeSeconds);
    }
    if (!nullToAbsent || edition != null) {
      map['edition'] = Variable<String>(edition);
    }
    return map;
  }

  BooksCompanion toCompanion(bool nullToAbsent) {
    return BooksCompanion(
      id: Value(id),
      isbn13: isbn13 == null && nullToAbsent
          ? const Value.absent()
          : Value(isbn13),
      title: Value(title),
      subtitle: subtitle == null && nullToAbsent
          ? const Value.absent()
          : Value(subtitle),
      authors: Value(authors),
      publisher: publisher == null && nullToAbsent
          ? const Value.absent()
          : Value(publisher),
      publishedYear: publishedYear == null && nullToAbsent
          ? const Value.absent()
          : Value(publishedYear),
      pageCount: pageCount == null && nullToAbsent
          ? const Value.absent()
          : Value(pageCount),
      languageCode: languageCode == null && nullToAbsent
          ? const Value.absent()
          : Value(languageCode),
      description: description == null && nullToAbsent
          ? const Value.absent()
          : Value(description),
      coverFile: coverFile == null && nullToAbsent
          ? const Value.absent()
          : Value(coverFile),
      metadataStatus: Value(metadataStatus),
      userEditedFields: Value(userEditedFields),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
      rating: rating == null && nullToAbsent
          ? const Value.absent()
          : Value(rating),
      seriesName: seriesName == null && nullToAbsent
          ? const Value.absent()
          : Value(seriesName),
      seriesIndex: seriesIndex == null && nullToAbsent
          ? const Value.absent()
          : Value(seriesIndex),
      wishlist: Value(wishlist),
      acquisition: Value(acquisition),
      price: price == null && nullToAbsent
          ? const Value.absent()
          : Value(price),
      acquiredAt: acquiredAt == null && nullToAbsent
          ? const Value.absent()
          : Value(acquiredAt),
      dueAt: dueAt == null && nullToAbsent
          ? const Value.absent()
          : Value(dueAt),
      format: format == null && nullToAbsent
          ? const Value.absent()
          : Value(format),
      originalLanguage: originalLanguage == null && nullToAbsent
          ? const Value.absent()
          : Value(originalLanguage),
      translators: Value(translators),
      coverColor: coverColor == null && nullToAbsent
          ? const Value.absent()
          : Value(coverColor),
      originCountry: originCountry == null && nullToAbsent
          ? const Value.absent()
          : Value(originCountry),
      originalYear: originalYear == null && nullToAbsent
          ? const Value.absent()
          : Value(originalYear),
      digital: digital == null && nullToAbsent
          ? const Value.absent()
          : Value(digital),
      digitalBought: digitalBought == null && nullToAbsent
          ? const Value.absent()
          : Value(digitalBought),
      digitalPrice: digitalPrice == null && nullToAbsent
          ? const Value.absent()
          : Value(digitalPrice),
      digitalAt: digitalAt == null && nullToAbsent
          ? const Value.absent()
          : Value(digitalAt),
      spineColor: spineColor == null && nullToAbsent
          ? const Value.absent()
          : Value(spineColor),
      pageSeconds: pageSeconds == null && nullToAbsent
          ? const Value.absent()
          : Value(pageSeconds),
      wholeSeconds: wholeSeconds == null && nullToAbsent
          ? const Value.absent()
          : Value(wholeSeconds),
      edition: edition == null && nullToAbsent
          ? const Value.absent()
          : Value(edition),
    );
  }

  factory BookRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BookRow(
      id: serializer.fromJson<int>(json['id']),
      isbn13: serializer.fromJson<String?>(json['isbn13']),
      title: serializer.fromJson<String>(json['title']),
      subtitle: serializer.fromJson<String?>(json['subtitle']),
      authors: serializer.fromJson<String>(json['authors']),
      publisher: serializer.fromJson<String?>(json['publisher']),
      publishedYear: serializer.fromJson<int?>(json['publishedYear']),
      pageCount: serializer.fromJson<int?>(json['pageCount']),
      languageCode: serializer.fromJson<String?>(json['languageCode']),
      description: serializer.fromJson<String?>(json['description']),
      coverFile: serializer.fromJson<String?>(json['coverFile']),
      metadataStatus: serializer.fromJson<String>(json['metadataStatus']),
      userEditedFields: serializer.fromJson<String>(json['userEditedFields']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
      rating: serializer.fromJson<double?>(json['rating']),
      seriesName: serializer.fromJson<String?>(json['seriesName']),
      seriesIndex: serializer.fromJson<double?>(json['seriesIndex']),
      wishlist: serializer.fromJson<bool>(json['wishlist']),
      acquisition: serializer.fromJson<String>(json['acquisition']),
      price: serializer.fromJson<double?>(json['price']),
      acquiredAt: serializer.fromJson<DateTime?>(json['acquiredAt']),
      dueAt: serializer.fromJson<DateTime?>(json['dueAt']),
      format: serializer.fromJson<String?>(json['format']),
      originalLanguage: serializer.fromJson<String?>(json['originalLanguage']),
      translators: serializer.fromJson<String>(json['translators']),
      coverColor: serializer.fromJson<int?>(json['coverColor']),
      originCountry: serializer.fromJson<String?>(json['originCountry']),
      originalYear: serializer.fromJson<int?>(json['originalYear']),
      digital: serializer.fromJson<String?>(json['digital']),
      digitalBought: serializer.fromJson<bool?>(json['digitalBought']),
      digitalPrice: serializer.fromJson<double?>(json['digitalPrice']),
      digitalAt: serializer.fromJson<DateTime?>(json['digitalAt']),
      spineColor: serializer.fromJson<int?>(json['spineColor']),
      pageSeconds: serializer.fromJson<double?>(json['pageSeconds']),
      wholeSeconds: serializer.fromJson<int?>(json['wholeSeconds']),
      edition: serializer.fromJson<String?>(json['edition']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'isbn13': serializer.toJson<String?>(isbn13),
      'title': serializer.toJson<String>(title),
      'subtitle': serializer.toJson<String?>(subtitle),
      'authors': serializer.toJson<String>(authors),
      'publisher': serializer.toJson<String?>(publisher),
      'publishedYear': serializer.toJson<int?>(publishedYear),
      'pageCount': serializer.toJson<int?>(pageCount),
      'languageCode': serializer.toJson<String?>(languageCode),
      'description': serializer.toJson<String?>(description),
      'coverFile': serializer.toJson<String?>(coverFile),
      'metadataStatus': serializer.toJson<String>(metadataStatus),
      'userEditedFields': serializer.toJson<String>(userEditedFields),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
      'rating': serializer.toJson<double?>(rating),
      'seriesName': serializer.toJson<String?>(seriesName),
      'seriesIndex': serializer.toJson<double?>(seriesIndex),
      'wishlist': serializer.toJson<bool>(wishlist),
      'acquisition': serializer.toJson<String>(acquisition),
      'price': serializer.toJson<double?>(price),
      'acquiredAt': serializer.toJson<DateTime?>(acquiredAt),
      'dueAt': serializer.toJson<DateTime?>(dueAt),
      'format': serializer.toJson<String?>(format),
      'originalLanguage': serializer.toJson<String?>(originalLanguage),
      'translators': serializer.toJson<String>(translators),
      'coverColor': serializer.toJson<int?>(coverColor),
      'originCountry': serializer.toJson<String?>(originCountry),
      'originalYear': serializer.toJson<int?>(originalYear),
      'digital': serializer.toJson<String?>(digital),
      'digitalBought': serializer.toJson<bool?>(digitalBought),
      'digitalPrice': serializer.toJson<double?>(digitalPrice),
      'digitalAt': serializer.toJson<DateTime?>(digitalAt),
      'spineColor': serializer.toJson<int?>(spineColor),
      'pageSeconds': serializer.toJson<double?>(pageSeconds),
      'wholeSeconds': serializer.toJson<int?>(wholeSeconds),
      'edition': serializer.toJson<String?>(edition),
    };
  }

  BookRow copyWith({
    int? id,
    Value<String?> isbn13 = const Value.absent(),
    String? title,
    Value<String?> subtitle = const Value.absent(),
    String? authors,
    Value<String?> publisher = const Value.absent(),
    Value<int?> publishedYear = const Value.absent(),
    Value<int?> pageCount = const Value.absent(),
    Value<String?> languageCode = const Value.absent(),
    Value<String?> description = const Value.absent(),
    Value<String?> coverFile = const Value.absent(),
    String? metadataStatus,
    String? userEditedFields,
    DateTime? createdAt,
    DateTime? updatedAt,
    Value<double?> rating = const Value.absent(),
    Value<String?> seriesName = const Value.absent(),
    Value<double?> seriesIndex = const Value.absent(),
    bool? wishlist,
    String? acquisition,
    Value<double?> price = const Value.absent(),
    Value<DateTime?> acquiredAt = const Value.absent(),
    Value<DateTime?> dueAt = const Value.absent(),
    Value<String?> format = const Value.absent(),
    Value<String?> originalLanguage = const Value.absent(),
    String? translators,
    Value<int?> coverColor = const Value.absent(),
    Value<String?> originCountry = const Value.absent(),
    Value<int?> originalYear = const Value.absent(),
    Value<String?> digital = const Value.absent(),
    Value<bool?> digitalBought = const Value.absent(),
    Value<double?> digitalPrice = const Value.absent(),
    Value<DateTime?> digitalAt = const Value.absent(),
    Value<int?> spineColor = const Value.absent(),
    Value<double?> pageSeconds = const Value.absent(),
    Value<int?> wholeSeconds = const Value.absent(),
    Value<String?> edition = const Value.absent(),
  }) => BookRow(
    id: id ?? this.id,
    isbn13: isbn13.present ? isbn13.value : this.isbn13,
    title: title ?? this.title,
    subtitle: subtitle.present ? subtitle.value : this.subtitle,
    authors: authors ?? this.authors,
    publisher: publisher.present ? publisher.value : this.publisher,
    publishedYear: publishedYear.present
        ? publishedYear.value
        : this.publishedYear,
    pageCount: pageCount.present ? pageCount.value : this.pageCount,
    languageCode: languageCode.present ? languageCode.value : this.languageCode,
    description: description.present ? description.value : this.description,
    coverFile: coverFile.present ? coverFile.value : this.coverFile,
    metadataStatus: metadataStatus ?? this.metadataStatus,
    userEditedFields: userEditedFields ?? this.userEditedFields,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
    rating: rating.present ? rating.value : this.rating,
    seriesName: seriesName.present ? seriesName.value : this.seriesName,
    seriesIndex: seriesIndex.present ? seriesIndex.value : this.seriesIndex,
    wishlist: wishlist ?? this.wishlist,
    acquisition: acquisition ?? this.acquisition,
    price: price.present ? price.value : this.price,
    acquiredAt: acquiredAt.present ? acquiredAt.value : this.acquiredAt,
    dueAt: dueAt.present ? dueAt.value : this.dueAt,
    format: format.present ? format.value : this.format,
    originalLanguage: originalLanguage.present
        ? originalLanguage.value
        : this.originalLanguage,
    translators: translators ?? this.translators,
    coverColor: coverColor.present ? coverColor.value : this.coverColor,
    originCountry: originCountry.present
        ? originCountry.value
        : this.originCountry,
    originalYear: originalYear.present ? originalYear.value : this.originalYear,
    digital: digital.present ? digital.value : this.digital,
    digitalBought: digitalBought.present
        ? digitalBought.value
        : this.digitalBought,
    digitalPrice: digitalPrice.present ? digitalPrice.value : this.digitalPrice,
    digitalAt: digitalAt.present ? digitalAt.value : this.digitalAt,
    spineColor: spineColor.present ? spineColor.value : this.spineColor,
    pageSeconds: pageSeconds.present ? pageSeconds.value : this.pageSeconds,
    wholeSeconds: wholeSeconds.present ? wholeSeconds.value : this.wholeSeconds,
    edition: edition.present ? edition.value : this.edition,
  );
  BookRow copyWithCompanion(BooksCompanion data) {
    return BookRow(
      id: data.id.present ? data.id.value : this.id,
      isbn13: data.isbn13.present ? data.isbn13.value : this.isbn13,
      title: data.title.present ? data.title.value : this.title,
      subtitle: data.subtitle.present ? data.subtitle.value : this.subtitle,
      authors: data.authors.present ? data.authors.value : this.authors,
      publisher: data.publisher.present ? data.publisher.value : this.publisher,
      publishedYear: data.publishedYear.present
          ? data.publishedYear.value
          : this.publishedYear,
      pageCount: data.pageCount.present ? data.pageCount.value : this.pageCount,
      languageCode: data.languageCode.present
          ? data.languageCode.value
          : this.languageCode,
      description: data.description.present
          ? data.description.value
          : this.description,
      coverFile: data.coverFile.present ? data.coverFile.value : this.coverFile,
      metadataStatus: data.metadataStatus.present
          ? data.metadataStatus.value
          : this.metadataStatus,
      userEditedFields: data.userEditedFields.present
          ? data.userEditedFields.value
          : this.userEditedFields,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      rating: data.rating.present ? data.rating.value : this.rating,
      seriesName: data.seriesName.present
          ? data.seriesName.value
          : this.seriesName,
      seriesIndex: data.seriesIndex.present
          ? data.seriesIndex.value
          : this.seriesIndex,
      wishlist: data.wishlist.present ? data.wishlist.value : this.wishlist,
      acquisition: data.acquisition.present
          ? data.acquisition.value
          : this.acquisition,
      price: data.price.present ? data.price.value : this.price,
      acquiredAt: data.acquiredAt.present
          ? data.acquiredAt.value
          : this.acquiredAt,
      dueAt: data.dueAt.present ? data.dueAt.value : this.dueAt,
      format: data.format.present ? data.format.value : this.format,
      originalLanguage: data.originalLanguage.present
          ? data.originalLanguage.value
          : this.originalLanguage,
      translators: data.translators.present
          ? data.translators.value
          : this.translators,
      coverColor: data.coverColor.present
          ? data.coverColor.value
          : this.coverColor,
      originCountry: data.originCountry.present
          ? data.originCountry.value
          : this.originCountry,
      originalYear: data.originalYear.present
          ? data.originalYear.value
          : this.originalYear,
      digital: data.digital.present ? data.digital.value : this.digital,
      digitalBought: data.digitalBought.present
          ? data.digitalBought.value
          : this.digitalBought,
      digitalPrice: data.digitalPrice.present
          ? data.digitalPrice.value
          : this.digitalPrice,
      digitalAt: data.digitalAt.present ? data.digitalAt.value : this.digitalAt,
      spineColor: data.spineColor.present
          ? data.spineColor.value
          : this.spineColor,
      pageSeconds: data.pageSeconds.present
          ? data.pageSeconds.value
          : this.pageSeconds,
      wholeSeconds: data.wholeSeconds.present
          ? data.wholeSeconds.value
          : this.wholeSeconds,
      edition: data.edition.present ? data.edition.value : this.edition,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BookRow(')
          ..write('id: $id, ')
          ..write('isbn13: $isbn13, ')
          ..write('title: $title, ')
          ..write('subtitle: $subtitle, ')
          ..write('authors: $authors, ')
          ..write('publisher: $publisher, ')
          ..write('publishedYear: $publishedYear, ')
          ..write('pageCount: $pageCount, ')
          ..write('languageCode: $languageCode, ')
          ..write('description: $description, ')
          ..write('coverFile: $coverFile, ')
          ..write('metadataStatus: $metadataStatus, ')
          ..write('userEditedFields: $userEditedFields, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rating: $rating, ')
          ..write('seriesName: $seriesName, ')
          ..write('seriesIndex: $seriesIndex, ')
          ..write('wishlist: $wishlist, ')
          ..write('acquisition: $acquisition, ')
          ..write('price: $price, ')
          ..write('acquiredAt: $acquiredAt, ')
          ..write('dueAt: $dueAt, ')
          ..write('format: $format, ')
          ..write('originalLanguage: $originalLanguage, ')
          ..write('translators: $translators, ')
          ..write('coverColor: $coverColor, ')
          ..write('originCountry: $originCountry, ')
          ..write('originalYear: $originalYear, ')
          ..write('digital: $digital, ')
          ..write('digitalBought: $digitalBought, ')
          ..write('digitalPrice: $digitalPrice, ')
          ..write('digitalAt: $digitalAt, ')
          ..write('spineColor: $spineColor, ')
          ..write('pageSeconds: $pageSeconds, ')
          ..write('wholeSeconds: $wholeSeconds, ')
          ..write('edition: $edition')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    isbn13,
    title,
    subtitle,
    authors,
    publisher,
    publishedYear,
    pageCount,
    languageCode,
    description,
    coverFile,
    metadataStatus,
    userEditedFields,
    createdAt,
    updatedAt,
    rating,
    seriesName,
    seriesIndex,
    wishlist,
    acquisition,
    price,
    acquiredAt,
    dueAt,
    format,
    originalLanguage,
    translators,
    coverColor,
    originCountry,
    originalYear,
    digital,
    digitalBought,
    digitalPrice,
    digitalAt,
    spineColor,
    pageSeconds,
    wholeSeconds,
    edition,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BookRow &&
          other.id == this.id &&
          other.isbn13 == this.isbn13 &&
          other.title == this.title &&
          other.subtitle == this.subtitle &&
          other.authors == this.authors &&
          other.publisher == this.publisher &&
          other.publishedYear == this.publishedYear &&
          other.pageCount == this.pageCount &&
          other.languageCode == this.languageCode &&
          other.description == this.description &&
          other.coverFile == this.coverFile &&
          other.metadataStatus == this.metadataStatus &&
          other.userEditedFields == this.userEditedFields &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt &&
          other.rating == this.rating &&
          other.seriesName == this.seriesName &&
          other.seriesIndex == this.seriesIndex &&
          other.wishlist == this.wishlist &&
          other.acquisition == this.acquisition &&
          other.price == this.price &&
          other.acquiredAt == this.acquiredAt &&
          other.dueAt == this.dueAt &&
          other.format == this.format &&
          other.originalLanguage == this.originalLanguage &&
          other.translators == this.translators &&
          other.coverColor == this.coverColor &&
          other.originCountry == this.originCountry &&
          other.originalYear == this.originalYear &&
          other.digital == this.digital &&
          other.digitalBought == this.digitalBought &&
          other.digitalPrice == this.digitalPrice &&
          other.digitalAt == this.digitalAt &&
          other.spineColor == this.spineColor &&
          other.pageSeconds == this.pageSeconds &&
          other.wholeSeconds == this.wholeSeconds &&
          other.edition == this.edition);
}

class BooksCompanion extends UpdateCompanion<BookRow> {
  final Value<int> id;
  final Value<String?> isbn13;
  final Value<String> title;
  final Value<String?> subtitle;
  final Value<String> authors;
  final Value<String?> publisher;
  final Value<int?> publishedYear;
  final Value<int?> pageCount;
  final Value<String?> languageCode;
  final Value<String?> description;
  final Value<String?> coverFile;
  final Value<String> metadataStatus;
  final Value<String> userEditedFields;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<double?> rating;
  final Value<String?> seriesName;
  final Value<double?> seriesIndex;
  final Value<bool> wishlist;
  final Value<String> acquisition;
  final Value<double?> price;
  final Value<DateTime?> acquiredAt;
  final Value<DateTime?> dueAt;
  final Value<String?> format;
  final Value<String?> originalLanguage;
  final Value<String> translators;
  final Value<int?> coverColor;
  final Value<String?> originCountry;
  final Value<int?> originalYear;
  final Value<String?> digital;
  final Value<bool?> digitalBought;
  final Value<double?> digitalPrice;
  final Value<DateTime?> digitalAt;
  final Value<int?> spineColor;
  final Value<double?> pageSeconds;
  final Value<int?> wholeSeconds;
  final Value<String?> edition;
  const BooksCompanion({
    this.id = const Value.absent(),
    this.isbn13 = const Value.absent(),
    this.title = const Value.absent(),
    this.subtitle = const Value.absent(),
    this.authors = const Value.absent(),
    this.publisher = const Value.absent(),
    this.publishedYear = const Value.absent(),
    this.pageCount = const Value.absent(),
    this.languageCode = const Value.absent(),
    this.description = const Value.absent(),
    this.coverFile = const Value.absent(),
    this.metadataStatus = const Value.absent(),
    this.userEditedFields = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rating = const Value.absent(),
    this.seriesName = const Value.absent(),
    this.seriesIndex = const Value.absent(),
    this.wishlist = const Value.absent(),
    this.acquisition = const Value.absent(),
    this.price = const Value.absent(),
    this.acquiredAt = const Value.absent(),
    this.dueAt = const Value.absent(),
    this.format = const Value.absent(),
    this.originalLanguage = const Value.absent(),
    this.translators = const Value.absent(),
    this.coverColor = const Value.absent(),
    this.originCountry = const Value.absent(),
    this.originalYear = const Value.absent(),
    this.digital = const Value.absent(),
    this.digitalBought = const Value.absent(),
    this.digitalPrice = const Value.absent(),
    this.digitalAt = const Value.absent(),
    this.spineColor = const Value.absent(),
    this.pageSeconds = const Value.absent(),
    this.wholeSeconds = const Value.absent(),
    this.edition = const Value.absent(),
  });
  BooksCompanion.insert({
    this.id = const Value.absent(),
    this.isbn13 = const Value.absent(),
    required String title,
    this.subtitle = const Value.absent(),
    this.authors = const Value.absent(),
    this.publisher = const Value.absent(),
    this.publishedYear = const Value.absent(),
    this.pageCount = const Value.absent(),
    this.languageCode = const Value.absent(),
    this.description = const Value.absent(),
    this.coverFile = const Value.absent(),
    required String metadataStatus,
    this.userEditedFields = const Value.absent(),
    required DateTime createdAt,
    required DateTime updatedAt,
    this.rating = const Value.absent(),
    this.seriesName = const Value.absent(),
    this.seriesIndex = const Value.absent(),
    this.wishlist = const Value.absent(),
    this.acquisition = const Value.absent(),
    this.price = const Value.absent(),
    this.acquiredAt = const Value.absent(),
    this.dueAt = const Value.absent(),
    this.format = const Value.absent(),
    this.originalLanguage = const Value.absent(),
    this.translators = const Value.absent(),
    this.coverColor = const Value.absent(),
    this.originCountry = const Value.absent(),
    this.originalYear = const Value.absent(),
    this.digital = const Value.absent(),
    this.digitalBought = const Value.absent(),
    this.digitalPrice = const Value.absent(),
    this.digitalAt = const Value.absent(),
    this.spineColor = const Value.absent(),
    this.pageSeconds = const Value.absent(),
    this.wholeSeconds = const Value.absent(),
    this.edition = const Value.absent(),
  }) : title = Value(title),
       metadataStatus = Value(metadataStatus),
       createdAt = Value(createdAt),
       updatedAt = Value(updatedAt);
  static Insertable<BookRow> custom({
    Expression<int>? id,
    Expression<String>? isbn13,
    Expression<String>? title,
    Expression<String>? subtitle,
    Expression<String>? authors,
    Expression<String>? publisher,
    Expression<int>? publishedYear,
    Expression<int>? pageCount,
    Expression<String>? languageCode,
    Expression<String>? description,
    Expression<String>? coverFile,
    Expression<String>? metadataStatus,
    Expression<String>? userEditedFields,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<double>? rating,
    Expression<String>? seriesName,
    Expression<double>? seriesIndex,
    Expression<bool>? wishlist,
    Expression<String>? acquisition,
    Expression<double>? price,
    Expression<DateTime>? acquiredAt,
    Expression<DateTime>? dueAt,
    Expression<String>? format,
    Expression<String>? originalLanguage,
    Expression<String>? translators,
    Expression<int>? coverColor,
    Expression<String>? originCountry,
    Expression<int>? originalYear,
    Expression<String>? digital,
    Expression<bool>? digitalBought,
    Expression<double>? digitalPrice,
    Expression<DateTime>? digitalAt,
    Expression<int>? spineColor,
    Expression<double>? pageSeconds,
    Expression<int>? wholeSeconds,
    Expression<String>? edition,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (isbn13 != null) 'isbn13': isbn13,
      if (title != null) 'title': title,
      if (subtitle != null) 'subtitle': subtitle,
      if (authors != null) 'authors': authors,
      if (publisher != null) 'publisher': publisher,
      if (publishedYear != null) 'published_year': publishedYear,
      if (pageCount != null) 'page_count': pageCount,
      if (languageCode != null) 'language_code': languageCode,
      if (description != null) 'description': description,
      if (coverFile != null) 'cover_file': coverFile,
      if (metadataStatus != null) 'metadata_status': metadataStatus,
      if (userEditedFields != null) 'user_edited_fields': userEditedFields,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rating != null) 'rating': rating,
      if (seriesName != null) 'series_name': seriesName,
      if (seriesIndex != null) 'series_index': seriesIndex,
      if (wishlist != null) 'wishlist': wishlist,
      if (acquisition != null) 'acquisition': acquisition,
      if (price != null) 'price': price,
      if (acquiredAt != null) 'acquired_at': acquiredAt,
      if (dueAt != null) 'due_at': dueAt,
      if (format != null) 'format': format,
      if (originalLanguage != null) 'original_language': originalLanguage,
      if (translators != null) 'translators': translators,
      if (coverColor != null) 'cover_color': coverColor,
      if (originCountry != null) 'origin_country': originCountry,
      if (originalYear != null) 'original_year': originalYear,
      if (digital != null) 'digital': digital,
      if (digitalBought != null) 'digital_bought': digitalBought,
      if (digitalPrice != null) 'digital_price': digitalPrice,
      if (digitalAt != null) 'digital_at': digitalAt,
      if (spineColor != null) 'spine_color': spineColor,
      if (pageSeconds != null) 'page_seconds': pageSeconds,
      if (wholeSeconds != null) 'whole_seconds': wholeSeconds,
      if (edition != null) 'edition': edition,
    });
  }

  BooksCompanion copyWith({
    Value<int>? id,
    Value<String?>? isbn13,
    Value<String>? title,
    Value<String?>? subtitle,
    Value<String>? authors,
    Value<String?>? publisher,
    Value<int?>? publishedYear,
    Value<int?>? pageCount,
    Value<String?>? languageCode,
    Value<String?>? description,
    Value<String?>? coverFile,
    Value<String>? metadataStatus,
    Value<String>? userEditedFields,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<double?>? rating,
    Value<String?>? seriesName,
    Value<double?>? seriesIndex,
    Value<bool>? wishlist,
    Value<String>? acquisition,
    Value<double?>? price,
    Value<DateTime?>? acquiredAt,
    Value<DateTime?>? dueAt,
    Value<String?>? format,
    Value<String?>? originalLanguage,
    Value<String>? translators,
    Value<int?>? coverColor,
    Value<String?>? originCountry,
    Value<int?>? originalYear,
    Value<String?>? digital,
    Value<bool?>? digitalBought,
    Value<double?>? digitalPrice,
    Value<DateTime?>? digitalAt,
    Value<int?>? spineColor,
    Value<double?>? pageSeconds,
    Value<int?>? wholeSeconds,
    Value<String?>? edition,
  }) {
    return BooksCompanion(
      id: id ?? this.id,
      isbn13: isbn13 ?? this.isbn13,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      authors: authors ?? this.authors,
      publisher: publisher ?? this.publisher,
      publishedYear: publishedYear ?? this.publishedYear,
      pageCount: pageCount ?? this.pageCount,
      languageCode: languageCode ?? this.languageCode,
      description: description ?? this.description,
      coverFile: coverFile ?? this.coverFile,
      metadataStatus: metadataStatus ?? this.metadataStatus,
      userEditedFields: userEditedFields ?? this.userEditedFields,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rating: rating ?? this.rating,
      seriesName: seriesName ?? this.seriesName,
      seriesIndex: seriesIndex ?? this.seriesIndex,
      wishlist: wishlist ?? this.wishlist,
      acquisition: acquisition ?? this.acquisition,
      price: price ?? this.price,
      acquiredAt: acquiredAt ?? this.acquiredAt,
      dueAt: dueAt ?? this.dueAt,
      format: format ?? this.format,
      originalLanguage: originalLanguage ?? this.originalLanguage,
      translators: translators ?? this.translators,
      coverColor: coverColor ?? this.coverColor,
      originCountry: originCountry ?? this.originCountry,
      originalYear: originalYear ?? this.originalYear,
      digital: digital ?? this.digital,
      digitalBought: digitalBought ?? this.digitalBought,
      digitalPrice: digitalPrice ?? this.digitalPrice,
      digitalAt: digitalAt ?? this.digitalAt,
      spineColor: spineColor ?? this.spineColor,
      pageSeconds: pageSeconds ?? this.pageSeconds,
      wholeSeconds: wholeSeconds ?? this.wholeSeconds,
      edition: edition ?? this.edition,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (isbn13.present) {
      map['isbn13'] = Variable<String>(isbn13.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (subtitle.present) {
      map['subtitle'] = Variable<String>(subtitle.value);
    }
    if (authors.present) {
      map['authors'] = Variable<String>(authors.value);
    }
    if (publisher.present) {
      map['publisher'] = Variable<String>(publisher.value);
    }
    if (publishedYear.present) {
      map['published_year'] = Variable<int>(publishedYear.value);
    }
    if (pageCount.present) {
      map['page_count'] = Variable<int>(pageCount.value);
    }
    if (languageCode.present) {
      map['language_code'] = Variable<String>(languageCode.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (coverFile.present) {
      map['cover_file'] = Variable<String>(coverFile.value);
    }
    if (metadataStatus.present) {
      map['metadata_status'] = Variable<String>(metadataStatus.value);
    }
    if (userEditedFields.present) {
      map['user_edited_fields'] = Variable<String>(userEditedFields.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rating.present) {
      map['rating'] = Variable<double>(rating.value);
    }
    if (seriesName.present) {
      map['series_name'] = Variable<String>(seriesName.value);
    }
    if (seriesIndex.present) {
      map['series_index'] = Variable<double>(seriesIndex.value);
    }
    if (wishlist.present) {
      map['wishlist'] = Variable<bool>(wishlist.value);
    }
    if (acquisition.present) {
      map['acquisition'] = Variable<String>(acquisition.value);
    }
    if (price.present) {
      map['price'] = Variable<double>(price.value);
    }
    if (acquiredAt.present) {
      map['acquired_at'] = Variable<DateTime>(acquiredAt.value);
    }
    if (dueAt.present) {
      map['due_at'] = Variable<DateTime>(dueAt.value);
    }
    if (format.present) {
      map['format'] = Variable<String>(format.value);
    }
    if (originalLanguage.present) {
      map['original_language'] = Variable<String>(originalLanguage.value);
    }
    if (translators.present) {
      map['translators'] = Variable<String>(translators.value);
    }
    if (coverColor.present) {
      map['cover_color'] = Variable<int>(coverColor.value);
    }
    if (originCountry.present) {
      map['origin_country'] = Variable<String>(originCountry.value);
    }
    if (originalYear.present) {
      map['original_year'] = Variable<int>(originalYear.value);
    }
    if (digital.present) {
      map['digital'] = Variable<String>(digital.value);
    }
    if (digitalBought.present) {
      map['digital_bought'] = Variable<bool>(digitalBought.value);
    }
    if (digitalPrice.present) {
      map['digital_price'] = Variable<double>(digitalPrice.value);
    }
    if (digitalAt.present) {
      map['digital_at'] = Variable<DateTime>(digitalAt.value);
    }
    if (spineColor.present) {
      map['spine_color'] = Variable<int>(spineColor.value);
    }
    if (pageSeconds.present) {
      map['page_seconds'] = Variable<double>(pageSeconds.value);
    }
    if (wholeSeconds.present) {
      map['whole_seconds'] = Variable<int>(wholeSeconds.value);
    }
    if (edition.present) {
      map['edition'] = Variable<String>(edition.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BooksCompanion(')
          ..write('id: $id, ')
          ..write('isbn13: $isbn13, ')
          ..write('title: $title, ')
          ..write('subtitle: $subtitle, ')
          ..write('authors: $authors, ')
          ..write('publisher: $publisher, ')
          ..write('publishedYear: $publishedYear, ')
          ..write('pageCount: $pageCount, ')
          ..write('languageCode: $languageCode, ')
          ..write('description: $description, ')
          ..write('coverFile: $coverFile, ')
          ..write('metadataStatus: $metadataStatus, ')
          ..write('userEditedFields: $userEditedFields, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rating: $rating, ')
          ..write('seriesName: $seriesName, ')
          ..write('seriesIndex: $seriesIndex, ')
          ..write('wishlist: $wishlist, ')
          ..write('acquisition: $acquisition, ')
          ..write('price: $price, ')
          ..write('acquiredAt: $acquiredAt, ')
          ..write('dueAt: $dueAt, ')
          ..write('format: $format, ')
          ..write('originalLanguage: $originalLanguage, ')
          ..write('translators: $translators, ')
          ..write('coverColor: $coverColor, ')
          ..write('originCountry: $originCountry, ')
          ..write('originalYear: $originalYear, ')
          ..write('digital: $digital, ')
          ..write('digitalBought: $digitalBought, ')
          ..write('digitalPrice: $digitalPrice, ')
          ..write('digitalAt: $digitalAt, ')
          ..write('spineColor: $spineColor, ')
          ..write('pageSeconds: $pageSeconds, ')
          ..write('wholeSeconds: $wholeSeconds, ')
          ..write('edition: $edition')
          ..write(')'))
        .toString();
  }
}

class $MetadataCacheTable extends MetadataCache
    with TableInfo<$MetadataCacheTable, CacheRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MetadataCacheTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _isbn13Meta = const VerificationMeta('isbn13');
  @override
  late final GeneratedColumn<String> isbn13 = GeneratedColumn<String>(
    'isbn13',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _providerIdMeta = const VerificationMeta(
    'providerId',
  );
  @override
  late final GeneratedColumn<String> providerId = GeneratedColumn<String>(
    'provider_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadMeta = const VerificationMeta(
    'payload',
  );
  @override
  late final GeneratedColumn<String> payload = GeneratedColumn<String>(
    'payload',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fetchedAtMeta = const VerificationMeta(
    'fetchedAt',
  );
  @override
  late final GeneratedColumn<DateTime> fetchedAt = GeneratedColumn<DateTime>(
    'fetched_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    isbn13,
    providerId,
    payload,
    fetchedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'metadata_cache';
  @override
  VerificationContext validateIntegrity(
    Insertable<CacheRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('isbn13')) {
      context.handle(
        _isbn13Meta,
        isbn13.isAcceptableOrUnknown(data['isbn13']!, _isbn13Meta),
      );
    } else if (isInserting) {
      context.missing(_isbn13Meta);
    }
    if (data.containsKey('provider_id')) {
      context.handle(
        _providerIdMeta,
        providerId.isAcceptableOrUnknown(data['provider_id']!, _providerIdMeta),
      );
    } else if (isInserting) {
      context.missing(_providerIdMeta);
    }
    if (data.containsKey('payload')) {
      context.handle(
        _payloadMeta,
        payload.isAcceptableOrUnknown(data['payload']!, _payloadMeta),
      );
    } else if (isInserting) {
      context.missing(_payloadMeta);
    }
    if (data.containsKey('fetched_at')) {
      context.handle(
        _fetchedAtMeta,
        fetchedAt.isAcceptableOrUnknown(data['fetched_at']!, _fetchedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_fetchedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {isbn13, providerId};
  @override
  CacheRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CacheRow(
      isbn13: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}isbn13'],
      )!,
      providerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}provider_id'],
      )!,
      payload: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload'],
      )!,
      fetchedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}fetched_at'],
      )!,
    );
  }

  @override
  $MetadataCacheTable createAlias(String alias) {
    return $MetadataCacheTable(attachedDatabase, alias);
  }
}

class CacheRow extends DataClass implements Insertable<CacheRow> {
  final String isbn13;
  final String providerId;
  final String payload;
  final DateTime fetchedAt;
  const CacheRow({
    required this.isbn13,
    required this.providerId,
    required this.payload,
    required this.fetchedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['isbn13'] = Variable<String>(isbn13);
    map['provider_id'] = Variable<String>(providerId);
    map['payload'] = Variable<String>(payload);
    map['fetched_at'] = Variable<DateTime>(fetchedAt);
    return map;
  }

  MetadataCacheCompanion toCompanion(bool nullToAbsent) {
    return MetadataCacheCompanion(
      isbn13: Value(isbn13),
      providerId: Value(providerId),
      payload: Value(payload),
      fetchedAt: Value(fetchedAt),
    );
  }

  factory CacheRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CacheRow(
      isbn13: serializer.fromJson<String>(json['isbn13']),
      providerId: serializer.fromJson<String>(json['providerId']),
      payload: serializer.fromJson<String>(json['payload']),
      fetchedAt: serializer.fromJson<DateTime>(json['fetchedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'isbn13': serializer.toJson<String>(isbn13),
      'providerId': serializer.toJson<String>(providerId),
      'payload': serializer.toJson<String>(payload),
      'fetchedAt': serializer.toJson<DateTime>(fetchedAt),
    };
  }

  CacheRow copyWith({
    String? isbn13,
    String? providerId,
    String? payload,
    DateTime? fetchedAt,
  }) => CacheRow(
    isbn13: isbn13 ?? this.isbn13,
    providerId: providerId ?? this.providerId,
    payload: payload ?? this.payload,
    fetchedAt: fetchedAt ?? this.fetchedAt,
  );
  CacheRow copyWithCompanion(MetadataCacheCompanion data) {
    return CacheRow(
      isbn13: data.isbn13.present ? data.isbn13.value : this.isbn13,
      providerId: data.providerId.present
          ? data.providerId.value
          : this.providerId,
      payload: data.payload.present ? data.payload.value : this.payload,
      fetchedAt: data.fetchedAt.present ? data.fetchedAt.value : this.fetchedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CacheRow(')
          ..write('isbn13: $isbn13, ')
          ..write('providerId: $providerId, ')
          ..write('payload: $payload, ')
          ..write('fetchedAt: $fetchedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(isbn13, providerId, payload, fetchedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CacheRow &&
          other.isbn13 == this.isbn13 &&
          other.providerId == this.providerId &&
          other.payload == this.payload &&
          other.fetchedAt == this.fetchedAt);
}

class MetadataCacheCompanion extends UpdateCompanion<CacheRow> {
  final Value<String> isbn13;
  final Value<String> providerId;
  final Value<String> payload;
  final Value<DateTime> fetchedAt;
  final Value<int> rowid;
  const MetadataCacheCompanion({
    this.isbn13 = const Value.absent(),
    this.providerId = const Value.absent(),
    this.payload = const Value.absent(),
    this.fetchedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MetadataCacheCompanion.insert({
    required String isbn13,
    required String providerId,
    required String payload,
    required DateTime fetchedAt,
    this.rowid = const Value.absent(),
  }) : isbn13 = Value(isbn13),
       providerId = Value(providerId),
       payload = Value(payload),
       fetchedAt = Value(fetchedAt);
  static Insertable<CacheRow> custom({
    Expression<String>? isbn13,
    Expression<String>? providerId,
    Expression<String>? payload,
    Expression<DateTime>? fetchedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (isbn13 != null) 'isbn13': isbn13,
      if (providerId != null) 'provider_id': providerId,
      if (payload != null) 'payload': payload,
      if (fetchedAt != null) 'fetched_at': fetchedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MetadataCacheCompanion copyWith({
    Value<String>? isbn13,
    Value<String>? providerId,
    Value<String>? payload,
    Value<DateTime>? fetchedAt,
    Value<int>? rowid,
  }) {
    return MetadataCacheCompanion(
      isbn13: isbn13 ?? this.isbn13,
      providerId: providerId ?? this.providerId,
      payload: payload ?? this.payload,
      fetchedAt: fetchedAt ?? this.fetchedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (isbn13.present) {
      map['isbn13'] = Variable<String>(isbn13.value);
    }
    if (providerId.present) {
      map['provider_id'] = Variable<String>(providerId.value);
    }
    if (payload.present) {
      map['payload'] = Variable<String>(payload.value);
    }
    if (fetchedAt.present) {
      map['fetched_at'] = Variable<DateTime>(fetchedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MetadataCacheCompanion(')
          ..write('isbn13: $isbn13, ')
          ..write('providerId: $providerId, ')
          ..write('payload: $payload, ')
          ..write('fetchedAt: $fetchedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PendingLookupsTable extends PendingLookups
    with TableInfo<$PendingLookupsTable, PendingRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PendingLookupsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _isbn13Meta = const VerificationMeta('isbn13');
  @override
  late final GeneratedColumn<String> isbn13 = GeneratedColumn<String>(
    'isbn13',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _attemptsMeta = const VerificationMeta(
    'attempts',
  );
  @override
  late final GeneratedColumn<int> attempts = GeneratedColumn<int>(
    'attempts',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastErrorMeta = const VerificationMeta(
    'lastError',
  );
  @override
  late final GeneratedColumn<String> lastError = GeneratedColumn<String>(
    'last_error',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _nextTryAtMeta = const VerificationMeta(
    'nextTryAt',
  );
  @override
  late final GeneratedColumn<DateTime> nextTryAt = GeneratedColumn<DateTime>(
    'next_try_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    isbn13,
    attempts,
    lastError,
    nextTryAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'pending_lookups';
  @override
  VerificationContext validateIntegrity(
    Insertable<PendingRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('isbn13')) {
      context.handle(
        _isbn13Meta,
        isbn13.isAcceptableOrUnknown(data['isbn13']!, _isbn13Meta),
      );
    } else if (isInserting) {
      context.missing(_isbn13Meta);
    }
    if (data.containsKey('attempts')) {
      context.handle(
        _attemptsMeta,
        attempts.isAcceptableOrUnknown(data['attempts']!, _attemptsMeta),
      );
    }
    if (data.containsKey('last_error')) {
      context.handle(
        _lastErrorMeta,
        lastError.isAcceptableOrUnknown(data['last_error']!, _lastErrorMeta),
      );
    }
    if (data.containsKey('next_try_at')) {
      context.handle(
        _nextTryAtMeta,
        nextTryAt.isAcceptableOrUnknown(data['next_try_at']!, _nextTryAtMeta),
      );
    } else if (isInserting) {
      context.missing(_nextTryAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {isbn13};
  @override
  PendingRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PendingRow(
      isbn13: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}isbn13'],
      )!,
      attempts: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}attempts'],
      )!,
      lastError: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}last_error'],
      ),
      nextTryAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}next_try_at'],
      )!,
    );
  }

  @override
  $PendingLookupsTable createAlias(String alias) {
    return $PendingLookupsTable(attachedDatabase, alias);
  }
}

class PendingRow extends DataClass implements Insertable<PendingRow> {
  final String isbn13;
  final int attempts;
  final String? lastError;
  final DateTime nextTryAt;
  const PendingRow({
    required this.isbn13,
    required this.attempts,
    this.lastError,
    required this.nextTryAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['isbn13'] = Variable<String>(isbn13);
    map['attempts'] = Variable<int>(attempts);
    if (!nullToAbsent || lastError != null) {
      map['last_error'] = Variable<String>(lastError);
    }
    map['next_try_at'] = Variable<DateTime>(nextTryAt);
    return map;
  }

  PendingLookupsCompanion toCompanion(bool nullToAbsent) {
    return PendingLookupsCompanion(
      isbn13: Value(isbn13),
      attempts: Value(attempts),
      lastError: lastError == null && nullToAbsent
          ? const Value.absent()
          : Value(lastError),
      nextTryAt: Value(nextTryAt),
    );
  }

  factory PendingRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PendingRow(
      isbn13: serializer.fromJson<String>(json['isbn13']),
      attempts: serializer.fromJson<int>(json['attempts']),
      lastError: serializer.fromJson<String?>(json['lastError']),
      nextTryAt: serializer.fromJson<DateTime>(json['nextTryAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'isbn13': serializer.toJson<String>(isbn13),
      'attempts': serializer.toJson<int>(attempts),
      'lastError': serializer.toJson<String?>(lastError),
      'nextTryAt': serializer.toJson<DateTime>(nextTryAt),
    };
  }

  PendingRow copyWith({
    String? isbn13,
    int? attempts,
    Value<String?> lastError = const Value.absent(),
    DateTime? nextTryAt,
  }) => PendingRow(
    isbn13: isbn13 ?? this.isbn13,
    attempts: attempts ?? this.attempts,
    lastError: lastError.present ? lastError.value : this.lastError,
    nextTryAt: nextTryAt ?? this.nextTryAt,
  );
  PendingRow copyWithCompanion(PendingLookupsCompanion data) {
    return PendingRow(
      isbn13: data.isbn13.present ? data.isbn13.value : this.isbn13,
      attempts: data.attempts.present ? data.attempts.value : this.attempts,
      lastError: data.lastError.present ? data.lastError.value : this.lastError,
      nextTryAt: data.nextTryAt.present ? data.nextTryAt.value : this.nextTryAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PendingRow(')
          ..write('isbn13: $isbn13, ')
          ..write('attempts: $attempts, ')
          ..write('lastError: $lastError, ')
          ..write('nextTryAt: $nextTryAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(isbn13, attempts, lastError, nextTryAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PendingRow &&
          other.isbn13 == this.isbn13 &&
          other.attempts == this.attempts &&
          other.lastError == this.lastError &&
          other.nextTryAt == this.nextTryAt);
}

class PendingLookupsCompanion extends UpdateCompanion<PendingRow> {
  final Value<String> isbn13;
  final Value<int> attempts;
  final Value<String?> lastError;
  final Value<DateTime> nextTryAt;
  final Value<int> rowid;
  const PendingLookupsCompanion({
    this.isbn13 = const Value.absent(),
    this.attempts = const Value.absent(),
    this.lastError = const Value.absent(),
    this.nextTryAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PendingLookupsCompanion.insert({
    required String isbn13,
    this.attempts = const Value.absent(),
    this.lastError = const Value.absent(),
    required DateTime nextTryAt,
    this.rowid = const Value.absent(),
  }) : isbn13 = Value(isbn13),
       nextTryAt = Value(nextTryAt);
  static Insertable<PendingRow> custom({
    Expression<String>? isbn13,
    Expression<int>? attempts,
    Expression<String>? lastError,
    Expression<DateTime>? nextTryAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (isbn13 != null) 'isbn13': isbn13,
      if (attempts != null) 'attempts': attempts,
      if (lastError != null) 'last_error': lastError,
      if (nextTryAt != null) 'next_try_at': nextTryAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PendingLookupsCompanion copyWith({
    Value<String>? isbn13,
    Value<int>? attempts,
    Value<String?>? lastError,
    Value<DateTime>? nextTryAt,
    Value<int>? rowid,
  }) {
    return PendingLookupsCompanion(
      isbn13: isbn13 ?? this.isbn13,
      attempts: attempts ?? this.attempts,
      lastError: lastError ?? this.lastError,
      nextTryAt: nextTryAt ?? this.nextTryAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (isbn13.present) {
      map['isbn13'] = Variable<String>(isbn13.value);
    }
    if (attempts.present) {
      map['attempts'] = Variable<int>(attempts.value);
    }
    if (lastError.present) {
      map['last_error'] = Variable<String>(lastError.value);
    }
    if (nextTryAt.present) {
      map['next_try_at'] = Variable<DateTime>(nextTryAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PendingLookupsCompanion(')
          ..write('isbn13: $isbn13, ')
          ..write('attempts: $attempts, ')
          ..write('lastError: $lastError, ')
          ..write('nextTryAt: $nextTryAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ReadsTable extends Reads with TableInfo<$ReadsTable, ReadRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ReadsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _bookIdMeta = const VerificationMeta('bookId');
  @override
  late final GeneratedColumn<int> bookId = GeneratedColumn<int>(
    'book_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES books (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startedAtMeta = const VerificationMeta(
    'startedAt',
  );
  @override
  late final GeneratedColumn<DateTime> startedAt = GeneratedColumn<DateTime>(
    'started_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _finishedAtMeta = const VerificationMeta(
    'finishedAt',
  );
  @override
  late final GeneratedColumn<DateTime> finishedAt = GeneratedColumn<DateTime>(
    'finished_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _currentPageMeta = const VerificationMeta(
    'currentPage',
  );
  @override
  late final GeneratedColumn<int> currentPage = GeneratedColumn<int>(
    'current_page',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _yearOnlyMeta = const VerificationMeta(
    'yearOnly',
  );
  @override
  late final GeneratedColumn<bool> yearOnly = GeneratedColumn<bool>(
    'year_only',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("year_only" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _startKnownMeta = const VerificationMeta(
    'startKnown',
  );
  @override
  late final GeneratedColumn<bool> startKnown = GeneratedColumn<bool>(
    'start_known',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("start_known" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _ratingMeta = const VerificationMeta('rating');
  @override
  late final GeneratedColumn<double> rating = GeneratedColumn<double>(
    'rating',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _mediumMeta = const VerificationMeta('medium');
  @override
  late final GeneratedColumn<String> medium = GeneratedColumn<String>(
    'medium',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    bookId,
    status,
    startedAt,
    finishedAt,
    currentPage,
    yearOnly,
    startKnown,
    rating,
    medium,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'reads';
  @override
  VerificationContext validateIntegrity(
    Insertable<ReadRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('book_id')) {
      context.handle(
        _bookIdMeta,
        bookId.isAcceptableOrUnknown(data['book_id']!, _bookIdMeta),
      );
    } else if (isInserting) {
      context.missing(_bookIdMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('started_at')) {
      context.handle(
        _startedAtMeta,
        startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_startedAtMeta);
    }
    if (data.containsKey('finished_at')) {
      context.handle(
        _finishedAtMeta,
        finishedAt.isAcceptableOrUnknown(data['finished_at']!, _finishedAtMeta),
      );
    }
    if (data.containsKey('current_page')) {
      context.handle(
        _currentPageMeta,
        currentPage.isAcceptableOrUnknown(
          data['current_page']!,
          _currentPageMeta,
        ),
      );
    }
    if (data.containsKey('year_only')) {
      context.handle(
        _yearOnlyMeta,
        yearOnly.isAcceptableOrUnknown(data['year_only']!, _yearOnlyMeta),
      );
    }
    if (data.containsKey('start_known')) {
      context.handle(
        _startKnownMeta,
        startKnown.isAcceptableOrUnknown(data['start_known']!, _startKnownMeta),
      );
    }
    if (data.containsKey('rating')) {
      context.handle(
        _ratingMeta,
        rating.isAcceptableOrUnknown(data['rating']!, _ratingMeta),
      );
    }
    if (data.containsKey('medium')) {
      context.handle(
        _mediumMeta,
        medium.isAcceptableOrUnknown(data['medium']!, _mediumMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ReadRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ReadRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      bookId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}book_id'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      startedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}started_at'],
      )!,
      finishedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}finished_at'],
      ),
      currentPage: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}current_page'],
      )!,
      yearOnly: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}year_only'],
      )!,
      startKnown: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}start_known'],
      )!,
      rating: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}rating'],
      ),
      medium: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}medium'],
      ),
    );
  }

  @override
  $ReadsTable createAlias(String alias) {
    return $ReadsTable(attachedDatabase, alias);
  }
}

class ReadRow extends DataClass implements Insertable<ReadRow> {
  final int id;
  final int bookId;

  /// reading | paused | done | gaveUp
  final String status;
  final DateTime startedAt;
  final DateTime? finishedAt;
  final int currentPage;

  /// v5: de quando terminou só se sabe o ano. [finishedAt] guarda um dia desse
  /// ano para ordenar; ele não vale para mês, dia nem calendário.
  final bool yearOnly;

  /// v10: a pessoa sabe quando começou? Se não, [startedAt] só serve para ordenar
  /// (repete o término ou é `kUnknownDate`). Antes isto se deduzia de as duas datas
  /// serem iguais, e o começo no próprio dia do término se perdia.
  final bool startKnown;

  /// v13: a nota dada a esta leitura. Reler e dar outra não muda a de antes.
  final double? rating;

  /// v13: em que exemplar foi lido, para quem tem os dois: print | digital | both.
  /// Nulo = não se disse.
  final String? medium;
  const ReadRow({
    required this.id,
    required this.bookId,
    required this.status,
    required this.startedAt,
    this.finishedAt,
    required this.currentPage,
    required this.yearOnly,
    required this.startKnown,
    this.rating,
    this.medium,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['book_id'] = Variable<int>(bookId);
    map['status'] = Variable<String>(status);
    map['started_at'] = Variable<DateTime>(startedAt);
    if (!nullToAbsent || finishedAt != null) {
      map['finished_at'] = Variable<DateTime>(finishedAt);
    }
    map['current_page'] = Variable<int>(currentPage);
    map['year_only'] = Variable<bool>(yearOnly);
    map['start_known'] = Variable<bool>(startKnown);
    if (!nullToAbsent || rating != null) {
      map['rating'] = Variable<double>(rating);
    }
    if (!nullToAbsent || medium != null) {
      map['medium'] = Variable<String>(medium);
    }
    return map;
  }

  ReadsCompanion toCompanion(bool nullToAbsent) {
    return ReadsCompanion(
      id: Value(id),
      bookId: Value(bookId),
      status: Value(status),
      startedAt: Value(startedAt),
      finishedAt: finishedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(finishedAt),
      currentPage: Value(currentPage),
      yearOnly: Value(yearOnly),
      startKnown: Value(startKnown),
      rating: rating == null && nullToAbsent
          ? const Value.absent()
          : Value(rating),
      medium: medium == null && nullToAbsent
          ? const Value.absent()
          : Value(medium),
    );
  }

  factory ReadRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ReadRow(
      id: serializer.fromJson<int>(json['id']),
      bookId: serializer.fromJson<int>(json['bookId']),
      status: serializer.fromJson<String>(json['status']),
      startedAt: serializer.fromJson<DateTime>(json['startedAt']),
      finishedAt: serializer.fromJson<DateTime?>(json['finishedAt']),
      currentPage: serializer.fromJson<int>(json['currentPage']),
      yearOnly: serializer.fromJson<bool>(json['yearOnly']),
      startKnown: serializer.fromJson<bool>(json['startKnown']),
      rating: serializer.fromJson<double?>(json['rating']),
      medium: serializer.fromJson<String?>(json['medium']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'bookId': serializer.toJson<int>(bookId),
      'status': serializer.toJson<String>(status),
      'startedAt': serializer.toJson<DateTime>(startedAt),
      'finishedAt': serializer.toJson<DateTime?>(finishedAt),
      'currentPage': serializer.toJson<int>(currentPage),
      'yearOnly': serializer.toJson<bool>(yearOnly),
      'startKnown': serializer.toJson<bool>(startKnown),
      'rating': serializer.toJson<double?>(rating),
      'medium': serializer.toJson<String?>(medium),
    };
  }

  ReadRow copyWith({
    int? id,
    int? bookId,
    String? status,
    DateTime? startedAt,
    Value<DateTime?> finishedAt = const Value.absent(),
    int? currentPage,
    bool? yearOnly,
    bool? startKnown,
    Value<double?> rating = const Value.absent(),
    Value<String?> medium = const Value.absent(),
  }) => ReadRow(
    id: id ?? this.id,
    bookId: bookId ?? this.bookId,
    status: status ?? this.status,
    startedAt: startedAt ?? this.startedAt,
    finishedAt: finishedAt.present ? finishedAt.value : this.finishedAt,
    currentPage: currentPage ?? this.currentPage,
    yearOnly: yearOnly ?? this.yearOnly,
    startKnown: startKnown ?? this.startKnown,
    rating: rating.present ? rating.value : this.rating,
    medium: medium.present ? medium.value : this.medium,
  );
  ReadRow copyWithCompanion(ReadsCompanion data) {
    return ReadRow(
      id: data.id.present ? data.id.value : this.id,
      bookId: data.bookId.present ? data.bookId.value : this.bookId,
      status: data.status.present ? data.status.value : this.status,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      finishedAt: data.finishedAt.present
          ? data.finishedAt.value
          : this.finishedAt,
      currentPage: data.currentPage.present
          ? data.currentPage.value
          : this.currentPage,
      yearOnly: data.yearOnly.present ? data.yearOnly.value : this.yearOnly,
      startKnown: data.startKnown.present
          ? data.startKnown.value
          : this.startKnown,
      rating: data.rating.present ? data.rating.value : this.rating,
      medium: data.medium.present ? data.medium.value : this.medium,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ReadRow(')
          ..write('id: $id, ')
          ..write('bookId: $bookId, ')
          ..write('status: $status, ')
          ..write('startedAt: $startedAt, ')
          ..write('finishedAt: $finishedAt, ')
          ..write('currentPage: $currentPage, ')
          ..write('yearOnly: $yearOnly, ')
          ..write('startKnown: $startKnown, ')
          ..write('rating: $rating, ')
          ..write('medium: $medium')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    bookId,
    status,
    startedAt,
    finishedAt,
    currentPage,
    yearOnly,
    startKnown,
    rating,
    medium,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ReadRow &&
          other.id == this.id &&
          other.bookId == this.bookId &&
          other.status == this.status &&
          other.startedAt == this.startedAt &&
          other.finishedAt == this.finishedAt &&
          other.currentPage == this.currentPage &&
          other.yearOnly == this.yearOnly &&
          other.startKnown == this.startKnown &&
          other.rating == this.rating &&
          other.medium == this.medium);
}

class ReadsCompanion extends UpdateCompanion<ReadRow> {
  final Value<int> id;
  final Value<int> bookId;
  final Value<String> status;
  final Value<DateTime> startedAt;
  final Value<DateTime?> finishedAt;
  final Value<int> currentPage;
  final Value<bool> yearOnly;
  final Value<bool> startKnown;
  final Value<double?> rating;
  final Value<String?> medium;
  const ReadsCompanion({
    this.id = const Value.absent(),
    this.bookId = const Value.absent(),
    this.status = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.finishedAt = const Value.absent(),
    this.currentPage = const Value.absent(),
    this.yearOnly = const Value.absent(),
    this.startKnown = const Value.absent(),
    this.rating = const Value.absent(),
    this.medium = const Value.absent(),
  });
  ReadsCompanion.insert({
    this.id = const Value.absent(),
    required int bookId,
    required String status,
    required DateTime startedAt,
    this.finishedAt = const Value.absent(),
    this.currentPage = const Value.absent(),
    this.yearOnly = const Value.absent(),
    this.startKnown = const Value.absent(),
    this.rating = const Value.absent(),
    this.medium = const Value.absent(),
  }) : bookId = Value(bookId),
       status = Value(status),
       startedAt = Value(startedAt);
  static Insertable<ReadRow> custom({
    Expression<int>? id,
    Expression<int>? bookId,
    Expression<String>? status,
    Expression<DateTime>? startedAt,
    Expression<DateTime>? finishedAt,
    Expression<int>? currentPage,
    Expression<bool>? yearOnly,
    Expression<bool>? startKnown,
    Expression<double>? rating,
    Expression<String>? medium,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (bookId != null) 'book_id': bookId,
      if (status != null) 'status': status,
      if (startedAt != null) 'started_at': startedAt,
      if (finishedAt != null) 'finished_at': finishedAt,
      if (currentPage != null) 'current_page': currentPage,
      if (yearOnly != null) 'year_only': yearOnly,
      if (startKnown != null) 'start_known': startKnown,
      if (rating != null) 'rating': rating,
      if (medium != null) 'medium': medium,
    });
  }

  ReadsCompanion copyWith({
    Value<int>? id,
    Value<int>? bookId,
    Value<String>? status,
    Value<DateTime>? startedAt,
    Value<DateTime?>? finishedAt,
    Value<int>? currentPage,
    Value<bool>? yearOnly,
    Value<bool>? startKnown,
    Value<double?>? rating,
    Value<String?>? medium,
  }) {
    return ReadsCompanion(
      id: id ?? this.id,
      bookId: bookId ?? this.bookId,
      status: status ?? this.status,
      startedAt: startedAt ?? this.startedAt,
      finishedAt: finishedAt ?? this.finishedAt,
      currentPage: currentPage ?? this.currentPage,
      yearOnly: yearOnly ?? this.yearOnly,
      startKnown: startKnown ?? this.startKnown,
      rating: rating ?? this.rating,
      medium: medium ?? this.medium,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (bookId.present) {
      map['book_id'] = Variable<int>(bookId.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<DateTime>(startedAt.value);
    }
    if (finishedAt.present) {
      map['finished_at'] = Variable<DateTime>(finishedAt.value);
    }
    if (currentPage.present) {
      map['current_page'] = Variable<int>(currentPage.value);
    }
    if (yearOnly.present) {
      map['year_only'] = Variable<bool>(yearOnly.value);
    }
    if (startKnown.present) {
      map['start_known'] = Variable<bool>(startKnown.value);
    }
    if (rating.present) {
      map['rating'] = Variable<double>(rating.value);
    }
    if (medium.present) {
      map['medium'] = Variable<String>(medium.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReadsCompanion(')
          ..write('id: $id, ')
          ..write('bookId: $bookId, ')
          ..write('status: $status, ')
          ..write('startedAt: $startedAt, ')
          ..write('finishedAt: $finishedAt, ')
          ..write('currentPage: $currentPage, ')
          ..write('yearOnly: $yearOnly, ')
          ..write('startKnown: $startKnown, ')
          ..write('rating: $rating, ')
          ..write('medium: $medium')
          ..write(')'))
        .toString();
  }
}

class $ReadingSessionsTable extends ReadingSessions
    with TableInfo<$ReadingSessionsTable, SessionRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ReadingSessionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _readIdMeta = const VerificationMeta('readId');
  @override
  late final GeneratedColumn<int> readId = GeneratedColumn<int>(
    'read_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES reads (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _bookIdMeta = const VerificationMeta('bookId');
  @override
  late final GeneratedColumn<int> bookId = GeneratedColumn<int>(
    'book_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES books (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _startedAtMeta = const VerificationMeta(
    'startedAt',
  );
  @override
  late final GeneratedColumn<DateTime> startedAt = GeneratedColumn<DateTime>(
    'started_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _secondsMeta = const VerificationMeta(
    'seconds',
  );
  @override
  late final GeneratedColumn<int> seconds = GeneratedColumn<int>(
    'seconds',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startPageMeta = const VerificationMeta(
    'startPage',
  );
  @override
  late final GeneratedColumn<int> startPage = GeneratedColumn<int>(
    'start_page',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _endPageMeta = const VerificationMeta(
    'endPage',
  );
  @override
  late final GeneratedColumn<int> endPage = GeneratedColumn<int>(
    'end_page',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _percentMeta = const VerificationMeta(
    'percent',
  );
  @override
  late final GeneratedColumn<int> percent = GeneratedColumn<int>(
    'percent',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _commentMeta = const VerificationMeta(
    'comment',
  );
  @override
  late final GeneratedColumn<String> comment = GeneratedColumn<String>(
    'comment',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _moodMeta = const VerificationMeta('mood');
  @override
  late final GeneratedColumn<int> mood = GeneratedColumn<int>(
    'mood',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _quoteMeta = const VerificationMeta('quote');
  @override
  late final GeneratedColumn<String> quote = GeneratedColumn<String>(
    'quote',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    readId,
    bookId,
    startedAt,
    seconds,
    startPage,
    endPage,
    percent,
    comment,
    mood,
    quote,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'reading_sessions';
  @override
  VerificationContext validateIntegrity(
    Insertable<SessionRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('read_id')) {
      context.handle(
        _readIdMeta,
        readId.isAcceptableOrUnknown(data['read_id']!, _readIdMeta),
      );
    } else if (isInserting) {
      context.missing(_readIdMeta);
    }
    if (data.containsKey('book_id')) {
      context.handle(
        _bookIdMeta,
        bookId.isAcceptableOrUnknown(data['book_id']!, _bookIdMeta),
      );
    } else if (isInserting) {
      context.missing(_bookIdMeta);
    }
    if (data.containsKey('started_at')) {
      context.handle(
        _startedAtMeta,
        startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_startedAtMeta);
    }
    if (data.containsKey('seconds')) {
      context.handle(
        _secondsMeta,
        seconds.isAcceptableOrUnknown(data['seconds']!, _secondsMeta),
      );
    } else if (isInserting) {
      context.missing(_secondsMeta);
    }
    if (data.containsKey('start_page')) {
      context.handle(
        _startPageMeta,
        startPage.isAcceptableOrUnknown(data['start_page']!, _startPageMeta),
      );
    }
    if (data.containsKey('end_page')) {
      context.handle(
        _endPageMeta,
        endPage.isAcceptableOrUnknown(data['end_page']!, _endPageMeta),
      );
    }
    if (data.containsKey('percent')) {
      context.handle(
        _percentMeta,
        percent.isAcceptableOrUnknown(data['percent']!, _percentMeta),
      );
    }
    if (data.containsKey('comment')) {
      context.handle(
        _commentMeta,
        comment.isAcceptableOrUnknown(data['comment']!, _commentMeta),
      );
    }
    if (data.containsKey('mood')) {
      context.handle(
        _moodMeta,
        mood.isAcceptableOrUnknown(data['mood']!, _moodMeta),
      );
    }
    if (data.containsKey('quote')) {
      context.handle(
        _quoteMeta,
        quote.isAcceptableOrUnknown(data['quote']!, _quoteMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SessionRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SessionRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      readId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}read_id'],
      )!,
      bookId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}book_id'],
      )!,
      startedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}started_at'],
      )!,
      seconds: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}seconds'],
      )!,
      startPage: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}start_page'],
      )!,
      endPage: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}end_page'],
      )!,
      percent: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}percent'],
      ),
      comment: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}comment'],
      ),
      mood: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}mood'],
      ),
      quote: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}quote'],
      ),
    );
  }

  @override
  $ReadingSessionsTable createAlias(String alias) {
    return $ReadingSessionsTable(attachedDatabase, alias);
  }
}

class SessionRow extends DataClass implements Insertable<SessionRow> {
  final int id;
  final int readId;
  final int bookId;
  final DateTime startedAt;
  final int seconds;
  final int startPage;
  final int endPage;

  /// v6: até onde leu, em %, se foi assim que a pessoa registrou (Kindle).
  final int? percent;

  /// v6: o que a pessoa escreveu no diário ao guardar a sessão.
  final String? comment;

  /// v9: o Gostômetro neste momento da leitura, de 1 (detestando) a 5 (adorando).
  final int? mood;

  /// v13: o trecho do livro que o comentário acompanha.
  final String? quote;
  const SessionRow({
    required this.id,
    required this.readId,
    required this.bookId,
    required this.startedAt,
    required this.seconds,
    required this.startPage,
    required this.endPage,
    this.percent,
    this.comment,
    this.mood,
    this.quote,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['read_id'] = Variable<int>(readId);
    map['book_id'] = Variable<int>(bookId);
    map['started_at'] = Variable<DateTime>(startedAt);
    map['seconds'] = Variable<int>(seconds);
    map['start_page'] = Variable<int>(startPage);
    map['end_page'] = Variable<int>(endPage);
    if (!nullToAbsent || percent != null) {
      map['percent'] = Variable<int>(percent);
    }
    if (!nullToAbsent || comment != null) {
      map['comment'] = Variable<String>(comment);
    }
    if (!nullToAbsent || mood != null) {
      map['mood'] = Variable<int>(mood);
    }
    if (!nullToAbsent || quote != null) {
      map['quote'] = Variable<String>(quote);
    }
    return map;
  }

  ReadingSessionsCompanion toCompanion(bool nullToAbsent) {
    return ReadingSessionsCompanion(
      id: Value(id),
      readId: Value(readId),
      bookId: Value(bookId),
      startedAt: Value(startedAt),
      seconds: Value(seconds),
      startPage: Value(startPage),
      endPage: Value(endPage),
      percent: percent == null && nullToAbsent
          ? const Value.absent()
          : Value(percent),
      comment: comment == null && nullToAbsent
          ? const Value.absent()
          : Value(comment),
      mood: mood == null && nullToAbsent ? const Value.absent() : Value(mood),
      quote: quote == null && nullToAbsent
          ? const Value.absent()
          : Value(quote),
    );
  }

  factory SessionRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SessionRow(
      id: serializer.fromJson<int>(json['id']),
      readId: serializer.fromJson<int>(json['readId']),
      bookId: serializer.fromJson<int>(json['bookId']),
      startedAt: serializer.fromJson<DateTime>(json['startedAt']),
      seconds: serializer.fromJson<int>(json['seconds']),
      startPage: serializer.fromJson<int>(json['startPage']),
      endPage: serializer.fromJson<int>(json['endPage']),
      percent: serializer.fromJson<int?>(json['percent']),
      comment: serializer.fromJson<String?>(json['comment']),
      mood: serializer.fromJson<int?>(json['mood']),
      quote: serializer.fromJson<String?>(json['quote']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'readId': serializer.toJson<int>(readId),
      'bookId': serializer.toJson<int>(bookId),
      'startedAt': serializer.toJson<DateTime>(startedAt),
      'seconds': serializer.toJson<int>(seconds),
      'startPage': serializer.toJson<int>(startPage),
      'endPage': serializer.toJson<int>(endPage),
      'percent': serializer.toJson<int?>(percent),
      'comment': serializer.toJson<String?>(comment),
      'mood': serializer.toJson<int?>(mood),
      'quote': serializer.toJson<String?>(quote),
    };
  }

  SessionRow copyWith({
    int? id,
    int? readId,
    int? bookId,
    DateTime? startedAt,
    int? seconds,
    int? startPage,
    int? endPage,
    Value<int?> percent = const Value.absent(),
    Value<String?> comment = const Value.absent(),
    Value<int?> mood = const Value.absent(),
    Value<String?> quote = const Value.absent(),
  }) => SessionRow(
    id: id ?? this.id,
    readId: readId ?? this.readId,
    bookId: bookId ?? this.bookId,
    startedAt: startedAt ?? this.startedAt,
    seconds: seconds ?? this.seconds,
    startPage: startPage ?? this.startPage,
    endPage: endPage ?? this.endPage,
    percent: percent.present ? percent.value : this.percent,
    comment: comment.present ? comment.value : this.comment,
    mood: mood.present ? mood.value : this.mood,
    quote: quote.present ? quote.value : this.quote,
  );
  SessionRow copyWithCompanion(ReadingSessionsCompanion data) {
    return SessionRow(
      id: data.id.present ? data.id.value : this.id,
      readId: data.readId.present ? data.readId.value : this.readId,
      bookId: data.bookId.present ? data.bookId.value : this.bookId,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      seconds: data.seconds.present ? data.seconds.value : this.seconds,
      startPage: data.startPage.present ? data.startPage.value : this.startPage,
      endPage: data.endPage.present ? data.endPage.value : this.endPage,
      percent: data.percent.present ? data.percent.value : this.percent,
      comment: data.comment.present ? data.comment.value : this.comment,
      mood: data.mood.present ? data.mood.value : this.mood,
      quote: data.quote.present ? data.quote.value : this.quote,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SessionRow(')
          ..write('id: $id, ')
          ..write('readId: $readId, ')
          ..write('bookId: $bookId, ')
          ..write('startedAt: $startedAt, ')
          ..write('seconds: $seconds, ')
          ..write('startPage: $startPage, ')
          ..write('endPage: $endPage, ')
          ..write('percent: $percent, ')
          ..write('comment: $comment, ')
          ..write('mood: $mood, ')
          ..write('quote: $quote')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    readId,
    bookId,
    startedAt,
    seconds,
    startPage,
    endPage,
    percent,
    comment,
    mood,
    quote,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SessionRow &&
          other.id == this.id &&
          other.readId == this.readId &&
          other.bookId == this.bookId &&
          other.startedAt == this.startedAt &&
          other.seconds == this.seconds &&
          other.startPage == this.startPage &&
          other.endPage == this.endPage &&
          other.percent == this.percent &&
          other.comment == this.comment &&
          other.mood == this.mood &&
          other.quote == this.quote);
}

class ReadingSessionsCompanion extends UpdateCompanion<SessionRow> {
  final Value<int> id;
  final Value<int> readId;
  final Value<int> bookId;
  final Value<DateTime> startedAt;
  final Value<int> seconds;
  final Value<int> startPage;
  final Value<int> endPage;
  final Value<int?> percent;
  final Value<String?> comment;
  final Value<int?> mood;
  final Value<String?> quote;
  const ReadingSessionsCompanion({
    this.id = const Value.absent(),
    this.readId = const Value.absent(),
    this.bookId = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.seconds = const Value.absent(),
    this.startPage = const Value.absent(),
    this.endPage = const Value.absent(),
    this.percent = const Value.absent(),
    this.comment = const Value.absent(),
    this.mood = const Value.absent(),
    this.quote = const Value.absent(),
  });
  ReadingSessionsCompanion.insert({
    this.id = const Value.absent(),
    required int readId,
    required int bookId,
    required DateTime startedAt,
    required int seconds,
    this.startPage = const Value.absent(),
    this.endPage = const Value.absent(),
    this.percent = const Value.absent(),
    this.comment = const Value.absent(),
    this.mood = const Value.absent(),
    this.quote = const Value.absent(),
  }) : readId = Value(readId),
       bookId = Value(bookId),
       startedAt = Value(startedAt),
       seconds = Value(seconds);
  static Insertable<SessionRow> custom({
    Expression<int>? id,
    Expression<int>? readId,
    Expression<int>? bookId,
    Expression<DateTime>? startedAt,
    Expression<int>? seconds,
    Expression<int>? startPage,
    Expression<int>? endPage,
    Expression<int>? percent,
    Expression<String>? comment,
    Expression<int>? mood,
    Expression<String>? quote,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (readId != null) 'read_id': readId,
      if (bookId != null) 'book_id': bookId,
      if (startedAt != null) 'started_at': startedAt,
      if (seconds != null) 'seconds': seconds,
      if (startPage != null) 'start_page': startPage,
      if (endPage != null) 'end_page': endPage,
      if (percent != null) 'percent': percent,
      if (comment != null) 'comment': comment,
      if (mood != null) 'mood': mood,
      if (quote != null) 'quote': quote,
    });
  }

  ReadingSessionsCompanion copyWith({
    Value<int>? id,
    Value<int>? readId,
    Value<int>? bookId,
    Value<DateTime>? startedAt,
    Value<int>? seconds,
    Value<int>? startPage,
    Value<int>? endPage,
    Value<int?>? percent,
    Value<String?>? comment,
    Value<int?>? mood,
    Value<String?>? quote,
  }) {
    return ReadingSessionsCompanion(
      id: id ?? this.id,
      readId: readId ?? this.readId,
      bookId: bookId ?? this.bookId,
      startedAt: startedAt ?? this.startedAt,
      seconds: seconds ?? this.seconds,
      startPage: startPage ?? this.startPage,
      endPage: endPage ?? this.endPage,
      percent: percent ?? this.percent,
      comment: comment ?? this.comment,
      mood: mood ?? this.mood,
      quote: quote ?? this.quote,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (readId.present) {
      map['read_id'] = Variable<int>(readId.value);
    }
    if (bookId.present) {
      map['book_id'] = Variable<int>(bookId.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<DateTime>(startedAt.value);
    }
    if (seconds.present) {
      map['seconds'] = Variable<int>(seconds.value);
    }
    if (startPage.present) {
      map['start_page'] = Variable<int>(startPage.value);
    }
    if (endPage.present) {
      map['end_page'] = Variable<int>(endPage.value);
    }
    if (percent.present) {
      map['percent'] = Variable<int>(percent.value);
    }
    if (comment.present) {
      map['comment'] = Variable<String>(comment.value);
    }
    if (mood.present) {
      map['mood'] = Variable<int>(mood.value);
    }
    if (quote.present) {
      map['quote'] = Variable<String>(quote.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReadingSessionsCompanion(')
          ..write('id: $id, ')
          ..write('readId: $readId, ')
          ..write('bookId: $bookId, ')
          ..write('startedAt: $startedAt, ')
          ..write('seconds: $seconds, ')
          ..write('startPage: $startPage, ')
          ..write('endPage: $endPage, ')
          ..write('percent: $percent, ')
          ..write('comment: $comment, ')
          ..write('mood: $mood, ')
          ..write('quote: $quote')
          ..write(')'))
        .toString();
  }
}

class $PageMarksTable extends PageMarks
    with TableInfo<$PageMarksTable, PageMarkRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PageMarksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _readIdMeta = const VerificationMeta('readId');
  @override
  late final GeneratedColumn<int> readId = GeneratedColumn<int>(
    'read_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES reads (id) ON DELETE SET NULL',
    ),
  );
  static const VerificationMeta _bookIdMeta = const VerificationMeta('bookId');
  @override
  late final GeneratedColumn<int> bookId = GeneratedColumn<int>(
    'book_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES books (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _atMeta = const VerificationMeta('at');
  @override
  late final GeneratedColumn<DateTime> at = GeneratedColumn<DateTime>(
    'at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fromPageMeta = const VerificationMeta(
    'fromPage',
  );
  @override
  late final GeneratedColumn<int> fromPage = GeneratedColumn<int>(
    'from_page',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _toPageMeta = const VerificationMeta('toPage');
  @override
  late final GeneratedColumn<int> toPage = GeneratedColumn<int>(
    'to_page',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _undatedMeta = const VerificationMeta(
    'undated',
  );
  @override
  late final GeneratedColumn<bool> undated = GeneratedColumn<bool>(
    'undated',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("undated" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _percentMeta = const VerificationMeta(
    'percent',
  );
  @override
  late final GeneratedColumn<int> percent = GeneratedColumn<int>(
    'percent',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _commentMeta = const VerificationMeta(
    'comment',
  );
  @override
  late final GeneratedColumn<String> comment = GeneratedColumn<String>(
    'comment',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _moodMeta = const VerificationMeta('mood');
  @override
  late final GeneratedColumn<int> mood = GeneratedColumn<int>(
    'mood',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _quoteMeta = const VerificationMeta('quote');
  @override
  late final GeneratedColumn<String> quote = GeneratedColumn<String>(
    'quote',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    readId,
    bookId,
    at,
    fromPage,
    toPage,
    undated,
    percent,
    comment,
    mood,
    quote,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'page_marks';
  @override
  VerificationContext validateIntegrity(
    Insertable<PageMarkRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('read_id')) {
      context.handle(
        _readIdMeta,
        readId.isAcceptableOrUnknown(data['read_id']!, _readIdMeta),
      );
    }
    if (data.containsKey('book_id')) {
      context.handle(
        _bookIdMeta,
        bookId.isAcceptableOrUnknown(data['book_id']!, _bookIdMeta),
      );
    } else if (isInserting) {
      context.missing(_bookIdMeta);
    }
    if (data.containsKey('at')) {
      context.handle(_atMeta, at.isAcceptableOrUnknown(data['at']!, _atMeta));
    } else if (isInserting) {
      context.missing(_atMeta);
    }
    if (data.containsKey('from_page')) {
      context.handle(
        _fromPageMeta,
        fromPage.isAcceptableOrUnknown(data['from_page']!, _fromPageMeta),
      );
    } else if (isInserting) {
      context.missing(_fromPageMeta);
    }
    if (data.containsKey('to_page')) {
      context.handle(
        _toPageMeta,
        toPage.isAcceptableOrUnknown(data['to_page']!, _toPageMeta),
      );
    } else if (isInserting) {
      context.missing(_toPageMeta);
    }
    if (data.containsKey('undated')) {
      context.handle(
        _undatedMeta,
        undated.isAcceptableOrUnknown(data['undated']!, _undatedMeta),
      );
    }
    if (data.containsKey('percent')) {
      context.handle(
        _percentMeta,
        percent.isAcceptableOrUnknown(data['percent']!, _percentMeta),
      );
    }
    if (data.containsKey('comment')) {
      context.handle(
        _commentMeta,
        comment.isAcceptableOrUnknown(data['comment']!, _commentMeta),
      );
    }
    if (data.containsKey('mood')) {
      context.handle(
        _moodMeta,
        mood.isAcceptableOrUnknown(data['mood']!, _moodMeta),
      );
    }
    if (data.containsKey('quote')) {
      context.handle(
        _quoteMeta,
        quote.isAcceptableOrUnknown(data['quote']!, _quoteMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PageMarkRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PageMarkRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      readId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}read_id'],
      ),
      bookId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}book_id'],
      )!,
      at: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}at'],
      )!,
      fromPage: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}from_page'],
      )!,
      toPage: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}to_page'],
      )!,
      undated: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}undated'],
      )!,
      percent: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}percent'],
      ),
      comment: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}comment'],
      ),
      mood: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}mood'],
      ),
      quote: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}quote'],
      ),
    );
  }

  @override
  $PageMarksTable createAlias(String alias) {
    return $PageMarksTable(attachedDatabase, alias);
  }
}

class PageMarkRow extends DataClass implements Insertable<PageMarkRow> {
  final int id;

  /// v6: nulo = a leitura foi apagada, mas o comentário ficou no diário. Não
  /// conta em nenhuma estatística.
  final int? readId;
  final int bookId;
  final DateTime at;
  final int fromPage;
  final int toPage;

  /// v4: o usuário disse que já tinha lido estas páginas antes (livro começado
  /// antes de entrar no app). Conta no progresso, não em "páginas de hoje".
  final bool undated;

  /// v6: o progresso como a pessoa o registrou, em %. Nulo = em páginas. Cada
  /// registro guarda o seu formato: nunca é convertido depois.
  final int? percent;

  /// v6: o que a pessoa escreveu no diário neste momento da leitura.
  final String? comment;

  /// v9: o Gostômetro, como em [ReadingSessions.mood].
  final int? mood;

  /// v13: como em [ReadingSessions.quote].
  final String? quote;
  const PageMarkRow({
    required this.id,
    this.readId,
    required this.bookId,
    required this.at,
    required this.fromPage,
    required this.toPage,
    required this.undated,
    this.percent,
    this.comment,
    this.mood,
    this.quote,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    if (!nullToAbsent || readId != null) {
      map['read_id'] = Variable<int>(readId);
    }
    map['book_id'] = Variable<int>(bookId);
    map['at'] = Variable<DateTime>(at);
    map['from_page'] = Variable<int>(fromPage);
    map['to_page'] = Variable<int>(toPage);
    map['undated'] = Variable<bool>(undated);
    if (!nullToAbsent || percent != null) {
      map['percent'] = Variable<int>(percent);
    }
    if (!nullToAbsent || comment != null) {
      map['comment'] = Variable<String>(comment);
    }
    if (!nullToAbsent || mood != null) {
      map['mood'] = Variable<int>(mood);
    }
    if (!nullToAbsent || quote != null) {
      map['quote'] = Variable<String>(quote);
    }
    return map;
  }

  PageMarksCompanion toCompanion(bool nullToAbsent) {
    return PageMarksCompanion(
      id: Value(id),
      readId: readId == null && nullToAbsent
          ? const Value.absent()
          : Value(readId),
      bookId: Value(bookId),
      at: Value(at),
      fromPage: Value(fromPage),
      toPage: Value(toPage),
      undated: Value(undated),
      percent: percent == null && nullToAbsent
          ? const Value.absent()
          : Value(percent),
      comment: comment == null && nullToAbsent
          ? const Value.absent()
          : Value(comment),
      mood: mood == null && nullToAbsent ? const Value.absent() : Value(mood),
      quote: quote == null && nullToAbsent
          ? const Value.absent()
          : Value(quote),
    );
  }

  factory PageMarkRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PageMarkRow(
      id: serializer.fromJson<int>(json['id']),
      readId: serializer.fromJson<int?>(json['readId']),
      bookId: serializer.fromJson<int>(json['bookId']),
      at: serializer.fromJson<DateTime>(json['at']),
      fromPage: serializer.fromJson<int>(json['fromPage']),
      toPage: serializer.fromJson<int>(json['toPage']),
      undated: serializer.fromJson<bool>(json['undated']),
      percent: serializer.fromJson<int?>(json['percent']),
      comment: serializer.fromJson<String?>(json['comment']),
      mood: serializer.fromJson<int?>(json['mood']),
      quote: serializer.fromJson<String?>(json['quote']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'readId': serializer.toJson<int?>(readId),
      'bookId': serializer.toJson<int>(bookId),
      'at': serializer.toJson<DateTime>(at),
      'fromPage': serializer.toJson<int>(fromPage),
      'toPage': serializer.toJson<int>(toPage),
      'undated': serializer.toJson<bool>(undated),
      'percent': serializer.toJson<int?>(percent),
      'comment': serializer.toJson<String?>(comment),
      'mood': serializer.toJson<int?>(mood),
      'quote': serializer.toJson<String?>(quote),
    };
  }

  PageMarkRow copyWith({
    int? id,
    Value<int?> readId = const Value.absent(),
    int? bookId,
    DateTime? at,
    int? fromPage,
    int? toPage,
    bool? undated,
    Value<int?> percent = const Value.absent(),
    Value<String?> comment = const Value.absent(),
    Value<int?> mood = const Value.absent(),
    Value<String?> quote = const Value.absent(),
  }) => PageMarkRow(
    id: id ?? this.id,
    readId: readId.present ? readId.value : this.readId,
    bookId: bookId ?? this.bookId,
    at: at ?? this.at,
    fromPage: fromPage ?? this.fromPage,
    toPage: toPage ?? this.toPage,
    undated: undated ?? this.undated,
    percent: percent.present ? percent.value : this.percent,
    comment: comment.present ? comment.value : this.comment,
    mood: mood.present ? mood.value : this.mood,
    quote: quote.present ? quote.value : this.quote,
  );
  PageMarkRow copyWithCompanion(PageMarksCompanion data) {
    return PageMarkRow(
      id: data.id.present ? data.id.value : this.id,
      readId: data.readId.present ? data.readId.value : this.readId,
      bookId: data.bookId.present ? data.bookId.value : this.bookId,
      at: data.at.present ? data.at.value : this.at,
      fromPage: data.fromPage.present ? data.fromPage.value : this.fromPage,
      toPage: data.toPage.present ? data.toPage.value : this.toPage,
      undated: data.undated.present ? data.undated.value : this.undated,
      percent: data.percent.present ? data.percent.value : this.percent,
      comment: data.comment.present ? data.comment.value : this.comment,
      mood: data.mood.present ? data.mood.value : this.mood,
      quote: data.quote.present ? data.quote.value : this.quote,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PageMarkRow(')
          ..write('id: $id, ')
          ..write('readId: $readId, ')
          ..write('bookId: $bookId, ')
          ..write('at: $at, ')
          ..write('fromPage: $fromPage, ')
          ..write('toPage: $toPage, ')
          ..write('undated: $undated, ')
          ..write('percent: $percent, ')
          ..write('comment: $comment, ')
          ..write('mood: $mood, ')
          ..write('quote: $quote')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    readId,
    bookId,
    at,
    fromPage,
    toPage,
    undated,
    percent,
    comment,
    mood,
    quote,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PageMarkRow &&
          other.id == this.id &&
          other.readId == this.readId &&
          other.bookId == this.bookId &&
          other.at == this.at &&
          other.fromPage == this.fromPage &&
          other.toPage == this.toPage &&
          other.undated == this.undated &&
          other.percent == this.percent &&
          other.comment == this.comment &&
          other.mood == this.mood &&
          other.quote == this.quote);
}

class PageMarksCompanion extends UpdateCompanion<PageMarkRow> {
  final Value<int> id;
  final Value<int?> readId;
  final Value<int> bookId;
  final Value<DateTime> at;
  final Value<int> fromPage;
  final Value<int> toPage;
  final Value<bool> undated;
  final Value<int?> percent;
  final Value<String?> comment;
  final Value<int?> mood;
  final Value<String?> quote;
  const PageMarksCompanion({
    this.id = const Value.absent(),
    this.readId = const Value.absent(),
    this.bookId = const Value.absent(),
    this.at = const Value.absent(),
    this.fromPage = const Value.absent(),
    this.toPage = const Value.absent(),
    this.undated = const Value.absent(),
    this.percent = const Value.absent(),
    this.comment = const Value.absent(),
    this.mood = const Value.absent(),
    this.quote = const Value.absent(),
  });
  PageMarksCompanion.insert({
    this.id = const Value.absent(),
    this.readId = const Value.absent(),
    required int bookId,
    required DateTime at,
    required int fromPage,
    required int toPage,
    this.undated = const Value.absent(),
    this.percent = const Value.absent(),
    this.comment = const Value.absent(),
    this.mood = const Value.absent(),
    this.quote = const Value.absent(),
  }) : bookId = Value(bookId),
       at = Value(at),
       fromPage = Value(fromPage),
       toPage = Value(toPage);
  static Insertable<PageMarkRow> custom({
    Expression<int>? id,
    Expression<int>? readId,
    Expression<int>? bookId,
    Expression<DateTime>? at,
    Expression<int>? fromPage,
    Expression<int>? toPage,
    Expression<bool>? undated,
    Expression<int>? percent,
    Expression<String>? comment,
    Expression<int>? mood,
    Expression<String>? quote,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (readId != null) 'read_id': readId,
      if (bookId != null) 'book_id': bookId,
      if (at != null) 'at': at,
      if (fromPage != null) 'from_page': fromPage,
      if (toPage != null) 'to_page': toPage,
      if (undated != null) 'undated': undated,
      if (percent != null) 'percent': percent,
      if (comment != null) 'comment': comment,
      if (mood != null) 'mood': mood,
      if (quote != null) 'quote': quote,
    });
  }

  PageMarksCompanion copyWith({
    Value<int>? id,
    Value<int?>? readId,
    Value<int>? bookId,
    Value<DateTime>? at,
    Value<int>? fromPage,
    Value<int>? toPage,
    Value<bool>? undated,
    Value<int?>? percent,
    Value<String?>? comment,
    Value<int?>? mood,
    Value<String?>? quote,
  }) {
    return PageMarksCompanion(
      id: id ?? this.id,
      readId: readId ?? this.readId,
      bookId: bookId ?? this.bookId,
      at: at ?? this.at,
      fromPage: fromPage ?? this.fromPage,
      toPage: toPage ?? this.toPage,
      undated: undated ?? this.undated,
      percent: percent ?? this.percent,
      comment: comment ?? this.comment,
      mood: mood ?? this.mood,
      quote: quote ?? this.quote,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (readId.present) {
      map['read_id'] = Variable<int>(readId.value);
    }
    if (bookId.present) {
      map['book_id'] = Variable<int>(bookId.value);
    }
    if (at.present) {
      map['at'] = Variable<DateTime>(at.value);
    }
    if (fromPage.present) {
      map['from_page'] = Variable<int>(fromPage.value);
    }
    if (toPage.present) {
      map['to_page'] = Variable<int>(toPage.value);
    }
    if (undated.present) {
      map['undated'] = Variable<bool>(undated.value);
    }
    if (percent.present) {
      map['percent'] = Variable<int>(percent.value);
    }
    if (comment.present) {
      map['comment'] = Variable<String>(comment.value);
    }
    if (mood.present) {
      map['mood'] = Variable<int>(mood.value);
    }
    if (quote.present) {
      map['quote'] = Variable<String>(quote.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PageMarksCompanion(')
          ..write('id: $id, ')
          ..write('readId: $readId, ')
          ..write('bookId: $bookId, ')
          ..write('at: $at, ')
          ..write('fromPage: $fromPage, ')
          ..write('toPage: $toPage, ')
          ..write('undated: $undated, ')
          ..write('percent: $percent, ')
          ..write('comment: $comment, ')
          ..write('mood: $mood, ')
          ..write('quote: $quote')
          ..write(')'))
        .toString();
  }
}

class $LoansTable extends Loans with TableInfo<$LoansTable, LoanRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LoansTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _bookIdMeta = const VerificationMeta('bookId');
  @override
  late final GeneratedColumn<int> bookId = GeneratedColumn<int>(
    'book_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES books (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _personMeta = const VerificationMeta('person');
  @override
  late final GeneratedColumn<String> person = GeneratedColumn<String>(
    'person',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lentAtMeta = const VerificationMeta('lentAt');
  @override
  late final GeneratedColumn<DateTime> lentAt = GeneratedColumn<DateTime>(
    'lent_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dueAtMeta = const VerificationMeta('dueAt');
  @override
  late final GeneratedColumn<DateTime> dueAt = GeneratedColumn<DateTime>(
    'due_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _returnedAtMeta = const VerificationMeta(
    'returnedAt',
  );
  @override
  late final GeneratedColumn<DateTime> returnedAt = GeneratedColumn<DateTime>(
    'returned_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    bookId,
    person,
    lentAt,
    dueAt,
    returnedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'loans';
  @override
  VerificationContext validateIntegrity(
    Insertable<LoanRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('book_id')) {
      context.handle(
        _bookIdMeta,
        bookId.isAcceptableOrUnknown(data['book_id']!, _bookIdMeta),
      );
    } else if (isInserting) {
      context.missing(_bookIdMeta);
    }
    if (data.containsKey('person')) {
      context.handle(
        _personMeta,
        person.isAcceptableOrUnknown(data['person']!, _personMeta),
      );
    } else if (isInserting) {
      context.missing(_personMeta);
    }
    if (data.containsKey('lent_at')) {
      context.handle(
        _lentAtMeta,
        lentAt.isAcceptableOrUnknown(data['lent_at']!, _lentAtMeta),
      );
    } else if (isInserting) {
      context.missing(_lentAtMeta);
    }
    if (data.containsKey('due_at')) {
      context.handle(
        _dueAtMeta,
        dueAt.isAcceptableOrUnknown(data['due_at']!, _dueAtMeta),
      );
    }
    if (data.containsKey('returned_at')) {
      context.handle(
        _returnedAtMeta,
        returnedAt.isAcceptableOrUnknown(data['returned_at']!, _returnedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LoanRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LoanRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      bookId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}book_id'],
      )!,
      person: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}person'],
      )!,
      lentAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}lent_at'],
      )!,
      dueAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}due_at'],
      ),
      returnedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}returned_at'],
      ),
    );
  }

  @override
  $LoansTable createAlias(String alias) {
    return $LoansTable(attachedDatabase, alias);
  }
}

class LoanRow extends DataClass implements Insertable<LoanRow> {
  final int id;
  final int bookId;
  final String person;
  final DateTime lentAt;
  final DateTime? dueAt;
  final DateTime? returnedAt;
  const LoanRow({
    required this.id,
    required this.bookId,
    required this.person,
    required this.lentAt,
    this.dueAt,
    this.returnedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['book_id'] = Variable<int>(bookId);
    map['person'] = Variable<String>(person);
    map['lent_at'] = Variable<DateTime>(lentAt);
    if (!nullToAbsent || dueAt != null) {
      map['due_at'] = Variable<DateTime>(dueAt);
    }
    if (!nullToAbsent || returnedAt != null) {
      map['returned_at'] = Variable<DateTime>(returnedAt);
    }
    return map;
  }

  LoansCompanion toCompanion(bool nullToAbsent) {
    return LoansCompanion(
      id: Value(id),
      bookId: Value(bookId),
      person: Value(person),
      lentAt: Value(lentAt),
      dueAt: dueAt == null && nullToAbsent
          ? const Value.absent()
          : Value(dueAt),
      returnedAt: returnedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(returnedAt),
    );
  }

  factory LoanRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LoanRow(
      id: serializer.fromJson<int>(json['id']),
      bookId: serializer.fromJson<int>(json['bookId']),
      person: serializer.fromJson<String>(json['person']),
      lentAt: serializer.fromJson<DateTime>(json['lentAt']),
      dueAt: serializer.fromJson<DateTime?>(json['dueAt']),
      returnedAt: serializer.fromJson<DateTime?>(json['returnedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'bookId': serializer.toJson<int>(bookId),
      'person': serializer.toJson<String>(person),
      'lentAt': serializer.toJson<DateTime>(lentAt),
      'dueAt': serializer.toJson<DateTime?>(dueAt),
      'returnedAt': serializer.toJson<DateTime?>(returnedAt),
    };
  }

  LoanRow copyWith({
    int? id,
    int? bookId,
    String? person,
    DateTime? lentAt,
    Value<DateTime?> dueAt = const Value.absent(),
    Value<DateTime?> returnedAt = const Value.absent(),
  }) => LoanRow(
    id: id ?? this.id,
    bookId: bookId ?? this.bookId,
    person: person ?? this.person,
    lentAt: lentAt ?? this.lentAt,
    dueAt: dueAt.present ? dueAt.value : this.dueAt,
    returnedAt: returnedAt.present ? returnedAt.value : this.returnedAt,
  );
  LoanRow copyWithCompanion(LoansCompanion data) {
    return LoanRow(
      id: data.id.present ? data.id.value : this.id,
      bookId: data.bookId.present ? data.bookId.value : this.bookId,
      person: data.person.present ? data.person.value : this.person,
      lentAt: data.lentAt.present ? data.lentAt.value : this.lentAt,
      dueAt: data.dueAt.present ? data.dueAt.value : this.dueAt,
      returnedAt: data.returnedAt.present
          ? data.returnedAt.value
          : this.returnedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LoanRow(')
          ..write('id: $id, ')
          ..write('bookId: $bookId, ')
          ..write('person: $person, ')
          ..write('lentAt: $lentAt, ')
          ..write('dueAt: $dueAt, ')
          ..write('returnedAt: $returnedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, bookId, person, lentAt, dueAt, returnedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LoanRow &&
          other.id == this.id &&
          other.bookId == this.bookId &&
          other.person == this.person &&
          other.lentAt == this.lentAt &&
          other.dueAt == this.dueAt &&
          other.returnedAt == this.returnedAt);
}

class LoansCompanion extends UpdateCompanion<LoanRow> {
  final Value<int> id;
  final Value<int> bookId;
  final Value<String> person;
  final Value<DateTime> lentAt;
  final Value<DateTime?> dueAt;
  final Value<DateTime?> returnedAt;
  const LoansCompanion({
    this.id = const Value.absent(),
    this.bookId = const Value.absent(),
    this.person = const Value.absent(),
    this.lentAt = const Value.absent(),
    this.dueAt = const Value.absent(),
    this.returnedAt = const Value.absent(),
  });
  LoansCompanion.insert({
    this.id = const Value.absent(),
    required int bookId,
    required String person,
    required DateTime lentAt,
    this.dueAt = const Value.absent(),
    this.returnedAt = const Value.absent(),
  }) : bookId = Value(bookId),
       person = Value(person),
       lentAt = Value(lentAt);
  static Insertable<LoanRow> custom({
    Expression<int>? id,
    Expression<int>? bookId,
    Expression<String>? person,
    Expression<DateTime>? lentAt,
    Expression<DateTime>? dueAt,
    Expression<DateTime>? returnedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (bookId != null) 'book_id': bookId,
      if (person != null) 'person': person,
      if (lentAt != null) 'lent_at': lentAt,
      if (dueAt != null) 'due_at': dueAt,
      if (returnedAt != null) 'returned_at': returnedAt,
    });
  }

  LoansCompanion copyWith({
    Value<int>? id,
    Value<int>? bookId,
    Value<String>? person,
    Value<DateTime>? lentAt,
    Value<DateTime?>? dueAt,
    Value<DateTime?>? returnedAt,
  }) {
    return LoansCompanion(
      id: id ?? this.id,
      bookId: bookId ?? this.bookId,
      person: person ?? this.person,
      lentAt: lentAt ?? this.lentAt,
      dueAt: dueAt ?? this.dueAt,
      returnedAt: returnedAt ?? this.returnedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (bookId.present) {
      map['book_id'] = Variable<int>(bookId.value);
    }
    if (person.present) {
      map['person'] = Variable<String>(person.value);
    }
    if (lentAt.present) {
      map['lent_at'] = Variable<DateTime>(lentAt.value);
    }
    if (dueAt.present) {
      map['due_at'] = Variable<DateTime>(dueAt.value);
    }
    if (returnedAt.present) {
      map['returned_at'] = Variable<DateTime>(returnedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LoansCompanion(')
          ..write('id: $id, ')
          ..write('bookId: $bookId, ')
          ..write('person: $person, ')
          ..write('lentAt: $lentAt, ')
          ..write('dueAt: $dueAt, ')
          ..write('returnedAt: $returnedAt')
          ..write(')'))
        .toString();
  }
}

class $NotesTable extends Notes with TableInfo<$NotesTable, NoteRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $NotesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _bookIdMeta = const VerificationMeta('bookId');
  @override
  late final GeneratedColumn<int> bookId = GeneratedColumn<int>(
    'book_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES books (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('quote'),
  );
  static const VerificationMeta _bodyMeta = const VerificationMeta('body');
  @override
  late final GeneratedColumn<String> body = GeneratedColumn<String>(
    'body',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pageMeta = const VerificationMeta('page');
  @override
  late final GeneratedColumn<int> page = GeneratedColumn<int>(
    'page',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _likedMeta = const VerificationMeta('liked');
  @override
  late final GeneratedColumn<bool> liked = GeneratedColumn<bool>(
    'liked',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("liked" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _reviewLevelMeta = const VerificationMeta(
    'reviewLevel',
  );
  @override
  late final GeneratedColumn<int> reviewLevel = GeneratedColumn<int>(
    'review_level',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _reviewedAtMeta = const VerificationMeta(
    'reviewedAt',
  );
  @override
  late final GeneratedColumn<DateTime> reviewedAt = GeneratedColumn<DateTime>(
    'reviewed_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _nextReviewAtMeta = const VerificationMeta(
    'nextReviewAt',
  );
  @override
  late final GeneratedColumn<DateTime> nextReviewAt = GeneratedColumn<DateTime>(
    'next_review_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    bookId,
    kind,
    body,
    page,
    liked,
    createdAt,
    reviewLevel,
    reviewedAt,
    nextReviewAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'notes';
  @override
  VerificationContext validateIntegrity(
    Insertable<NoteRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('book_id')) {
      context.handle(
        _bookIdMeta,
        bookId.isAcceptableOrUnknown(data['book_id']!, _bookIdMeta),
      );
    } else if (isInserting) {
      context.missing(_bookIdMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    }
    if (data.containsKey('body')) {
      context.handle(
        _bodyMeta,
        body.isAcceptableOrUnknown(data['body']!, _bodyMeta),
      );
    } else if (isInserting) {
      context.missing(_bodyMeta);
    }
    if (data.containsKey('page')) {
      context.handle(
        _pageMeta,
        page.isAcceptableOrUnknown(data['page']!, _pageMeta),
      );
    }
    if (data.containsKey('liked')) {
      context.handle(
        _likedMeta,
        liked.isAcceptableOrUnknown(data['liked']!, _likedMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('review_level')) {
      context.handle(
        _reviewLevelMeta,
        reviewLevel.isAcceptableOrUnknown(
          data['review_level']!,
          _reviewLevelMeta,
        ),
      );
    }
    if (data.containsKey('reviewed_at')) {
      context.handle(
        _reviewedAtMeta,
        reviewedAt.isAcceptableOrUnknown(data['reviewed_at']!, _reviewedAtMeta),
      );
    }
    if (data.containsKey('next_review_at')) {
      context.handle(
        _nextReviewAtMeta,
        nextReviewAt.isAcceptableOrUnknown(
          data['next_review_at']!,
          _nextReviewAtMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  NoteRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return NoteRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      bookId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}book_id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      body: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}body'],
      )!,
      page: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}page'],
      ),
      liked: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}liked'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      reviewLevel: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}review_level'],
      )!,
      reviewedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}reviewed_at'],
      ),
      nextReviewAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}next_review_at'],
      ),
    );
  }

  @override
  $NotesTable createAlias(String alias) {
    return $NotesTable(attachedDatabase, alias);
  }
}

class NoteRow extends DataClass implements Insertable<NoteRow> {
  final int id;
  final int bookId;

  /// quote (trecho) | thought (ideia) | memory (lembrança) | summary (resumo) | question (pergunta)
  final String kind;
  final String body;
  final int? page;
  final bool liked;
  final DateTime createdAt;

  /// Degrau da revisão (0 = nunca revisada).
  final int reviewLevel;
  final DateTime? reviewedAt;
  final DateTime? nextReviewAt;
  const NoteRow({
    required this.id,
    required this.bookId,
    required this.kind,
    required this.body,
    this.page,
    required this.liked,
    required this.createdAt,
    required this.reviewLevel,
    this.reviewedAt,
    this.nextReviewAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['book_id'] = Variable<int>(bookId);
    map['kind'] = Variable<String>(kind);
    map['body'] = Variable<String>(body);
    if (!nullToAbsent || page != null) {
      map['page'] = Variable<int>(page);
    }
    map['liked'] = Variable<bool>(liked);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['review_level'] = Variable<int>(reviewLevel);
    if (!nullToAbsent || reviewedAt != null) {
      map['reviewed_at'] = Variable<DateTime>(reviewedAt);
    }
    if (!nullToAbsent || nextReviewAt != null) {
      map['next_review_at'] = Variable<DateTime>(nextReviewAt);
    }
    return map;
  }

  NotesCompanion toCompanion(bool nullToAbsent) {
    return NotesCompanion(
      id: Value(id),
      bookId: Value(bookId),
      kind: Value(kind),
      body: Value(body),
      page: page == null && nullToAbsent ? const Value.absent() : Value(page),
      liked: Value(liked),
      createdAt: Value(createdAt),
      reviewLevel: Value(reviewLevel),
      reviewedAt: reviewedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(reviewedAt),
      nextReviewAt: nextReviewAt == null && nullToAbsent
          ? const Value.absent()
          : Value(nextReviewAt),
    );
  }

  factory NoteRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return NoteRow(
      id: serializer.fromJson<int>(json['id']),
      bookId: serializer.fromJson<int>(json['bookId']),
      kind: serializer.fromJson<String>(json['kind']),
      body: serializer.fromJson<String>(json['body']),
      page: serializer.fromJson<int?>(json['page']),
      liked: serializer.fromJson<bool>(json['liked']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      reviewLevel: serializer.fromJson<int>(json['reviewLevel']),
      reviewedAt: serializer.fromJson<DateTime?>(json['reviewedAt']),
      nextReviewAt: serializer.fromJson<DateTime?>(json['nextReviewAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'bookId': serializer.toJson<int>(bookId),
      'kind': serializer.toJson<String>(kind),
      'body': serializer.toJson<String>(body),
      'page': serializer.toJson<int?>(page),
      'liked': serializer.toJson<bool>(liked),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'reviewLevel': serializer.toJson<int>(reviewLevel),
      'reviewedAt': serializer.toJson<DateTime?>(reviewedAt),
      'nextReviewAt': serializer.toJson<DateTime?>(nextReviewAt),
    };
  }

  NoteRow copyWith({
    int? id,
    int? bookId,
    String? kind,
    String? body,
    Value<int?> page = const Value.absent(),
    bool? liked,
    DateTime? createdAt,
    int? reviewLevel,
    Value<DateTime?> reviewedAt = const Value.absent(),
    Value<DateTime?> nextReviewAt = const Value.absent(),
  }) => NoteRow(
    id: id ?? this.id,
    bookId: bookId ?? this.bookId,
    kind: kind ?? this.kind,
    body: body ?? this.body,
    page: page.present ? page.value : this.page,
    liked: liked ?? this.liked,
    createdAt: createdAt ?? this.createdAt,
    reviewLevel: reviewLevel ?? this.reviewLevel,
    reviewedAt: reviewedAt.present ? reviewedAt.value : this.reviewedAt,
    nextReviewAt: nextReviewAt.present ? nextReviewAt.value : this.nextReviewAt,
  );
  NoteRow copyWithCompanion(NotesCompanion data) {
    return NoteRow(
      id: data.id.present ? data.id.value : this.id,
      bookId: data.bookId.present ? data.bookId.value : this.bookId,
      kind: data.kind.present ? data.kind.value : this.kind,
      body: data.body.present ? data.body.value : this.body,
      page: data.page.present ? data.page.value : this.page,
      liked: data.liked.present ? data.liked.value : this.liked,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      reviewLevel: data.reviewLevel.present
          ? data.reviewLevel.value
          : this.reviewLevel,
      reviewedAt: data.reviewedAt.present
          ? data.reviewedAt.value
          : this.reviewedAt,
      nextReviewAt: data.nextReviewAt.present
          ? data.nextReviewAt.value
          : this.nextReviewAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('NoteRow(')
          ..write('id: $id, ')
          ..write('bookId: $bookId, ')
          ..write('kind: $kind, ')
          ..write('body: $body, ')
          ..write('page: $page, ')
          ..write('liked: $liked, ')
          ..write('createdAt: $createdAt, ')
          ..write('reviewLevel: $reviewLevel, ')
          ..write('reviewedAt: $reviewedAt, ')
          ..write('nextReviewAt: $nextReviewAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    bookId,
    kind,
    body,
    page,
    liked,
    createdAt,
    reviewLevel,
    reviewedAt,
    nextReviewAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NoteRow &&
          other.id == this.id &&
          other.bookId == this.bookId &&
          other.kind == this.kind &&
          other.body == this.body &&
          other.page == this.page &&
          other.liked == this.liked &&
          other.createdAt == this.createdAt &&
          other.reviewLevel == this.reviewLevel &&
          other.reviewedAt == this.reviewedAt &&
          other.nextReviewAt == this.nextReviewAt);
}

class NotesCompanion extends UpdateCompanion<NoteRow> {
  final Value<int> id;
  final Value<int> bookId;
  final Value<String> kind;
  final Value<String> body;
  final Value<int?> page;
  final Value<bool> liked;
  final Value<DateTime> createdAt;
  final Value<int> reviewLevel;
  final Value<DateTime?> reviewedAt;
  final Value<DateTime?> nextReviewAt;
  const NotesCompanion({
    this.id = const Value.absent(),
    this.bookId = const Value.absent(),
    this.kind = const Value.absent(),
    this.body = const Value.absent(),
    this.page = const Value.absent(),
    this.liked = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.reviewLevel = const Value.absent(),
    this.reviewedAt = const Value.absent(),
    this.nextReviewAt = const Value.absent(),
  });
  NotesCompanion.insert({
    this.id = const Value.absent(),
    required int bookId,
    this.kind = const Value.absent(),
    required String body,
    this.page = const Value.absent(),
    this.liked = const Value.absent(),
    required DateTime createdAt,
    this.reviewLevel = const Value.absent(),
    this.reviewedAt = const Value.absent(),
    this.nextReviewAt = const Value.absent(),
  }) : bookId = Value(bookId),
       body = Value(body),
       createdAt = Value(createdAt);
  static Insertable<NoteRow> custom({
    Expression<int>? id,
    Expression<int>? bookId,
    Expression<String>? kind,
    Expression<String>? body,
    Expression<int>? page,
    Expression<bool>? liked,
    Expression<DateTime>? createdAt,
    Expression<int>? reviewLevel,
    Expression<DateTime>? reviewedAt,
    Expression<DateTime>? nextReviewAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (bookId != null) 'book_id': bookId,
      if (kind != null) 'kind': kind,
      if (body != null) 'body': body,
      if (page != null) 'page': page,
      if (liked != null) 'liked': liked,
      if (createdAt != null) 'created_at': createdAt,
      if (reviewLevel != null) 'review_level': reviewLevel,
      if (reviewedAt != null) 'reviewed_at': reviewedAt,
      if (nextReviewAt != null) 'next_review_at': nextReviewAt,
    });
  }

  NotesCompanion copyWith({
    Value<int>? id,
    Value<int>? bookId,
    Value<String>? kind,
    Value<String>? body,
    Value<int?>? page,
    Value<bool>? liked,
    Value<DateTime>? createdAt,
    Value<int>? reviewLevel,
    Value<DateTime?>? reviewedAt,
    Value<DateTime?>? nextReviewAt,
  }) {
    return NotesCompanion(
      id: id ?? this.id,
      bookId: bookId ?? this.bookId,
      kind: kind ?? this.kind,
      body: body ?? this.body,
      page: page ?? this.page,
      liked: liked ?? this.liked,
      createdAt: createdAt ?? this.createdAt,
      reviewLevel: reviewLevel ?? this.reviewLevel,
      reviewedAt: reviewedAt ?? this.reviewedAt,
      nextReviewAt: nextReviewAt ?? this.nextReviewAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (bookId.present) {
      map['book_id'] = Variable<int>(bookId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (body.present) {
      map['body'] = Variable<String>(body.value);
    }
    if (page.present) {
      map['page'] = Variable<int>(page.value);
    }
    if (liked.present) {
      map['liked'] = Variable<bool>(liked.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (reviewLevel.present) {
      map['review_level'] = Variable<int>(reviewLevel.value);
    }
    if (reviewedAt.present) {
      map['reviewed_at'] = Variable<DateTime>(reviewedAt.value);
    }
    if (nextReviewAt.present) {
      map['next_review_at'] = Variable<DateTime>(nextReviewAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('NotesCompanion(')
          ..write('id: $id, ')
          ..write('bookId: $bookId, ')
          ..write('kind: $kind, ')
          ..write('body: $body, ')
          ..write('page: $page, ')
          ..write('liked: $liked, ')
          ..write('createdAt: $createdAt, ')
          ..write('reviewLevel: $reviewLevel, ')
          ..write('reviewedAt: $reviewedAt, ')
          ..write('nextReviewAt: $nextReviewAt')
          ..write(')'))
        .toString();
  }
}

class $SkoobEntriesTable extends SkoobEntries
    with TableInfo<$SkoobEntriesTable, SkoobRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SkoobEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _bookIdMeta = const VerificationMeta('bookId');
  @override
  late final GeneratedColumn<int> bookId = GeneratedColumn<int>(
    'book_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES books (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _fileHashMeta = const VerificationMeta(
    'fileHash',
  );
  @override
  late final GeneratedColumn<String> fileHash = GeneratedColumn<String>(
    'file_hash',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _importedAtMeta = const VerificationMeta(
    'importedAt',
  );
  @override
  late final GeneratedColumn<DateTime> importedAt = GeneratedColumn<DateTime>(
    'imported_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _dayMeta = const VerificationMeta('day');
  @override
  late final GeneratedColumn<String> day = GeneratedColumn<String>(
    'day',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _timeMeta = const VerificationMeta('time');
  @override
  late final GeneratedColumn<String> time = GeneratedColumn<String>(
    'time',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _whenTextMeta = const VerificationMeta(
    'whenText',
  );
  @override
  late final GeneratedColumn<String> whenText = GeneratedColumn<String>(
    'when_text',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _pageMeta = const VerificationMeta('page');
  @override
  late final GeneratedColumn<int> page = GeneratedColumn<int>(
    'page',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _pagesMeta = const VerificationMeta('pages');
  @override
  late final GeneratedColumn<int> pages = GeneratedColumn<int>(
    'pages',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _percentMeta = const VerificationMeta(
    'percent',
  );
  @override
  late final GeneratedColumn<double> percent = GeneratedColumn<double>(
    'percent',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _reactionMeta = const VerificationMeta(
    'reaction',
  );
  @override
  late final GeneratedColumn<String> reaction = GeneratedColumn<String>(
    'reaction',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _commentMeta = const VerificationMeta(
    'comment',
  );
  @override
  late final GeneratedColumn<String> comment = GeneratedColumn<String>(
    'comment',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _partialMeta = const VerificationMeta(
    'partial',
  );
  @override
  late final GeneratedColumn<bool> partial = GeneratedColumn<bool>(
    'partial',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("partial" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
    'note',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    bookId,
    fileHash,
    importedAt,
    position,
    day,
    time,
    whenText,
    page,
    pages,
    percent,
    status,
    reaction,
    comment,
    partial,
    note,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'skoob_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<SkoobRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('book_id')) {
      context.handle(
        _bookIdMeta,
        bookId.isAcceptableOrUnknown(data['book_id']!, _bookIdMeta),
      );
    } else if (isInserting) {
      context.missing(_bookIdMeta);
    }
    if (data.containsKey('file_hash')) {
      context.handle(
        _fileHashMeta,
        fileHash.isAcceptableOrUnknown(data['file_hash']!, _fileHashMeta),
      );
    } else if (isInserting) {
      context.missing(_fileHashMeta);
    }
    if (data.containsKey('imported_at')) {
      context.handle(
        _importedAtMeta,
        importedAt.isAcceptableOrUnknown(data['imported_at']!, _importedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_importedAtMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    }
    if (data.containsKey('day')) {
      context.handle(
        _dayMeta,
        day.isAcceptableOrUnknown(data['day']!, _dayMeta),
      );
    }
    if (data.containsKey('time')) {
      context.handle(
        _timeMeta,
        time.isAcceptableOrUnknown(data['time']!, _timeMeta),
      );
    }
    if (data.containsKey('when_text')) {
      context.handle(
        _whenTextMeta,
        whenText.isAcceptableOrUnknown(data['when_text']!, _whenTextMeta),
      );
    }
    if (data.containsKey('page')) {
      context.handle(
        _pageMeta,
        page.isAcceptableOrUnknown(data['page']!, _pageMeta),
      );
    }
    if (data.containsKey('pages')) {
      context.handle(
        _pagesMeta,
        pages.isAcceptableOrUnknown(data['pages']!, _pagesMeta),
      );
    }
    if (data.containsKey('percent')) {
      context.handle(
        _percentMeta,
        percent.isAcceptableOrUnknown(data['percent']!, _percentMeta),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('reaction')) {
      context.handle(
        _reactionMeta,
        reaction.isAcceptableOrUnknown(data['reaction']!, _reactionMeta),
      );
    }
    if (data.containsKey('comment')) {
      context.handle(
        _commentMeta,
        comment.isAcceptableOrUnknown(data['comment']!, _commentMeta),
      );
    }
    if (data.containsKey('partial')) {
      context.handle(
        _partialMeta,
        partial.isAcceptableOrUnknown(data['partial']!, _partialMeta),
      );
    }
    if (data.containsKey('note')) {
      context.handle(
        _noteMeta,
        note.isAcceptableOrUnknown(data['note']!, _noteMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SkoobRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SkoobRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      bookId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}book_id'],
      )!,
      fileHash: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}file_hash'],
      )!,
      importedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}imported_at'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      day: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}day'],
      ),
      time: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}time'],
      ),
      whenText: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}when_text'],
      ),
      page: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}page'],
      ),
      pages: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}pages'],
      ),
      percent: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}percent'],
      ),
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      ),
      reaction: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}reaction'],
      ),
      comment: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}comment'],
      ),
      partial: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}partial'],
      )!,
      note: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}note'],
      ),
    );
  }

  @override
  $SkoobEntriesTable createAlias(String alias) {
    return $SkoobEntriesTable(attachedDatabase, alias);
  }
}

class SkoobRow extends DataClass implements Insertable<SkoobRow> {
  final int id;
  final int bookId;

  /// O arquivo de que veio, e quando: juntos dizem de qual importação é.
  final String fileHash;
  final DateTime importedAt;

  /// O lugar no arquivo.
  final int position;

  /// "2021-03-14", "2021-03" ou "2021". Texto, e não data: guarda só o que se sabia.
  final String? day;
  final String? time;
  final String? whenText;
  final int? page;
  final int? pages;
  final double? percent;
  final String? status;
  final String? reaction;
  final String? comment;
  final bool partial;
  final String? note;
  const SkoobRow({
    required this.id,
    required this.bookId,
    required this.fileHash,
    required this.importedAt,
    required this.position,
    this.day,
    this.time,
    this.whenText,
    this.page,
    this.pages,
    this.percent,
    this.status,
    this.reaction,
    this.comment,
    required this.partial,
    this.note,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['book_id'] = Variable<int>(bookId);
    map['file_hash'] = Variable<String>(fileHash);
    map['imported_at'] = Variable<DateTime>(importedAt);
    map['position'] = Variable<int>(position);
    if (!nullToAbsent || day != null) {
      map['day'] = Variable<String>(day);
    }
    if (!nullToAbsent || time != null) {
      map['time'] = Variable<String>(time);
    }
    if (!nullToAbsent || whenText != null) {
      map['when_text'] = Variable<String>(whenText);
    }
    if (!nullToAbsent || page != null) {
      map['page'] = Variable<int>(page);
    }
    if (!nullToAbsent || pages != null) {
      map['pages'] = Variable<int>(pages);
    }
    if (!nullToAbsent || percent != null) {
      map['percent'] = Variable<double>(percent);
    }
    if (!nullToAbsent || status != null) {
      map['status'] = Variable<String>(status);
    }
    if (!nullToAbsent || reaction != null) {
      map['reaction'] = Variable<String>(reaction);
    }
    if (!nullToAbsent || comment != null) {
      map['comment'] = Variable<String>(comment);
    }
    map['partial'] = Variable<bool>(partial);
    if (!nullToAbsent || note != null) {
      map['note'] = Variable<String>(note);
    }
    return map;
  }

  SkoobEntriesCompanion toCompanion(bool nullToAbsent) {
    return SkoobEntriesCompanion(
      id: Value(id),
      bookId: Value(bookId),
      fileHash: Value(fileHash),
      importedAt: Value(importedAt),
      position: Value(position),
      day: day == null && nullToAbsent ? const Value.absent() : Value(day),
      time: time == null && nullToAbsent ? const Value.absent() : Value(time),
      whenText: whenText == null && nullToAbsent
          ? const Value.absent()
          : Value(whenText),
      page: page == null && nullToAbsent ? const Value.absent() : Value(page),
      pages: pages == null && nullToAbsent
          ? const Value.absent()
          : Value(pages),
      percent: percent == null && nullToAbsent
          ? const Value.absent()
          : Value(percent),
      status: status == null && nullToAbsent
          ? const Value.absent()
          : Value(status),
      reaction: reaction == null && nullToAbsent
          ? const Value.absent()
          : Value(reaction),
      comment: comment == null && nullToAbsent
          ? const Value.absent()
          : Value(comment),
      partial: Value(partial),
      note: note == null && nullToAbsent ? const Value.absent() : Value(note),
    );
  }

  factory SkoobRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SkoobRow(
      id: serializer.fromJson<int>(json['id']),
      bookId: serializer.fromJson<int>(json['bookId']),
      fileHash: serializer.fromJson<String>(json['fileHash']),
      importedAt: serializer.fromJson<DateTime>(json['importedAt']),
      position: serializer.fromJson<int>(json['position']),
      day: serializer.fromJson<String?>(json['day']),
      time: serializer.fromJson<String?>(json['time']),
      whenText: serializer.fromJson<String?>(json['whenText']),
      page: serializer.fromJson<int?>(json['page']),
      pages: serializer.fromJson<int?>(json['pages']),
      percent: serializer.fromJson<double?>(json['percent']),
      status: serializer.fromJson<String?>(json['status']),
      reaction: serializer.fromJson<String?>(json['reaction']),
      comment: serializer.fromJson<String?>(json['comment']),
      partial: serializer.fromJson<bool>(json['partial']),
      note: serializer.fromJson<String?>(json['note']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'bookId': serializer.toJson<int>(bookId),
      'fileHash': serializer.toJson<String>(fileHash),
      'importedAt': serializer.toJson<DateTime>(importedAt),
      'position': serializer.toJson<int>(position),
      'day': serializer.toJson<String?>(day),
      'time': serializer.toJson<String?>(time),
      'whenText': serializer.toJson<String?>(whenText),
      'page': serializer.toJson<int?>(page),
      'pages': serializer.toJson<int?>(pages),
      'percent': serializer.toJson<double?>(percent),
      'status': serializer.toJson<String?>(status),
      'reaction': serializer.toJson<String?>(reaction),
      'comment': serializer.toJson<String?>(comment),
      'partial': serializer.toJson<bool>(partial),
      'note': serializer.toJson<String?>(note),
    };
  }

  SkoobRow copyWith({
    int? id,
    int? bookId,
    String? fileHash,
    DateTime? importedAt,
    int? position,
    Value<String?> day = const Value.absent(),
    Value<String?> time = const Value.absent(),
    Value<String?> whenText = const Value.absent(),
    Value<int?> page = const Value.absent(),
    Value<int?> pages = const Value.absent(),
    Value<double?> percent = const Value.absent(),
    Value<String?> status = const Value.absent(),
    Value<String?> reaction = const Value.absent(),
    Value<String?> comment = const Value.absent(),
    bool? partial,
    Value<String?> note = const Value.absent(),
  }) => SkoobRow(
    id: id ?? this.id,
    bookId: bookId ?? this.bookId,
    fileHash: fileHash ?? this.fileHash,
    importedAt: importedAt ?? this.importedAt,
    position: position ?? this.position,
    day: day.present ? day.value : this.day,
    time: time.present ? time.value : this.time,
    whenText: whenText.present ? whenText.value : this.whenText,
    page: page.present ? page.value : this.page,
    pages: pages.present ? pages.value : this.pages,
    percent: percent.present ? percent.value : this.percent,
    status: status.present ? status.value : this.status,
    reaction: reaction.present ? reaction.value : this.reaction,
    comment: comment.present ? comment.value : this.comment,
    partial: partial ?? this.partial,
    note: note.present ? note.value : this.note,
  );
  SkoobRow copyWithCompanion(SkoobEntriesCompanion data) {
    return SkoobRow(
      id: data.id.present ? data.id.value : this.id,
      bookId: data.bookId.present ? data.bookId.value : this.bookId,
      fileHash: data.fileHash.present ? data.fileHash.value : this.fileHash,
      importedAt: data.importedAt.present
          ? data.importedAt.value
          : this.importedAt,
      position: data.position.present ? data.position.value : this.position,
      day: data.day.present ? data.day.value : this.day,
      time: data.time.present ? data.time.value : this.time,
      whenText: data.whenText.present ? data.whenText.value : this.whenText,
      page: data.page.present ? data.page.value : this.page,
      pages: data.pages.present ? data.pages.value : this.pages,
      percent: data.percent.present ? data.percent.value : this.percent,
      status: data.status.present ? data.status.value : this.status,
      reaction: data.reaction.present ? data.reaction.value : this.reaction,
      comment: data.comment.present ? data.comment.value : this.comment,
      partial: data.partial.present ? data.partial.value : this.partial,
      note: data.note.present ? data.note.value : this.note,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SkoobRow(')
          ..write('id: $id, ')
          ..write('bookId: $bookId, ')
          ..write('fileHash: $fileHash, ')
          ..write('importedAt: $importedAt, ')
          ..write('position: $position, ')
          ..write('day: $day, ')
          ..write('time: $time, ')
          ..write('whenText: $whenText, ')
          ..write('page: $page, ')
          ..write('pages: $pages, ')
          ..write('percent: $percent, ')
          ..write('status: $status, ')
          ..write('reaction: $reaction, ')
          ..write('comment: $comment, ')
          ..write('partial: $partial, ')
          ..write('note: $note')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    bookId,
    fileHash,
    importedAt,
    position,
    day,
    time,
    whenText,
    page,
    pages,
    percent,
    status,
    reaction,
    comment,
    partial,
    note,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SkoobRow &&
          other.id == this.id &&
          other.bookId == this.bookId &&
          other.fileHash == this.fileHash &&
          other.importedAt == this.importedAt &&
          other.position == this.position &&
          other.day == this.day &&
          other.time == this.time &&
          other.whenText == this.whenText &&
          other.page == this.page &&
          other.pages == this.pages &&
          other.percent == this.percent &&
          other.status == this.status &&
          other.reaction == this.reaction &&
          other.comment == this.comment &&
          other.partial == this.partial &&
          other.note == this.note);
}

class SkoobEntriesCompanion extends UpdateCompanion<SkoobRow> {
  final Value<int> id;
  final Value<int> bookId;
  final Value<String> fileHash;
  final Value<DateTime> importedAt;
  final Value<int> position;
  final Value<String?> day;
  final Value<String?> time;
  final Value<String?> whenText;
  final Value<int?> page;
  final Value<int?> pages;
  final Value<double?> percent;
  final Value<String?> status;
  final Value<String?> reaction;
  final Value<String?> comment;
  final Value<bool> partial;
  final Value<String?> note;
  const SkoobEntriesCompanion({
    this.id = const Value.absent(),
    this.bookId = const Value.absent(),
    this.fileHash = const Value.absent(),
    this.importedAt = const Value.absent(),
    this.position = const Value.absent(),
    this.day = const Value.absent(),
    this.time = const Value.absent(),
    this.whenText = const Value.absent(),
    this.page = const Value.absent(),
    this.pages = const Value.absent(),
    this.percent = const Value.absent(),
    this.status = const Value.absent(),
    this.reaction = const Value.absent(),
    this.comment = const Value.absent(),
    this.partial = const Value.absent(),
    this.note = const Value.absent(),
  });
  SkoobEntriesCompanion.insert({
    this.id = const Value.absent(),
    required int bookId,
    required String fileHash,
    required DateTime importedAt,
    this.position = const Value.absent(),
    this.day = const Value.absent(),
    this.time = const Value.absent(),
    this.whenText = const Value.absent(),
    this.page = const Value.absent(),
    this.pages = const Value.absent(),
    this.percent = const Value.absent(),
    this.status = const Value.absent(),
    this.reaction = const Value.absent(),
    this.comment = const Value.absent(),
    this.partial = const Value.absent(),
    this.note = const Value.absent(),
  }) : bookId = Value(bookId),
       fileHash = Value(fileHash),
       importedAt = Value(importedAt);
  static Insertable<SkoobRow> custom({
    Expression<int>? id,
    Expression<int>? bookId,
    Expression<String>? fileHash,
    Expression<DateTime>? importedAt,
    Expression<int>? position,
    Expression<String>? day,
    Expression<String>? time,
    Expression<String>? whenText,
    Expression<int>? page,
    Expression<int>? pages,
    Expression<double>? percent,
    Expression<String>? status,
    Expression<String>? reaction,
    Expression<String>? comment,
    Expression<bool>? partial,
    Expression<String>? note,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (bookId != null) 'book_id': bookId,
      if (fileHash != null) 'file_hash': fileHash,
      if (importedAt != null) 'imported_at': importedAt,
      if (position != null) 'position': position,
      if (day != null) 'day': day,
      if (time != null) 'time': time,
      if (whenText != null) 'when_text': whenText,
      if (page != null) 'page': page,
      if (pages != null) 'pages': pages,
      if (percent != null) 'percent': percent,
      if (status != null) 'status': status,
      if (reaction != null) 'reaction': reaction,
      if (comment != null) 'comment': comment,
      if (partial != null) 'partial': partial,
      if (note != null) 'note': note,
    });
  }

  SkoobEntriesCompanion copyWith({
    Value<int>? id,
    Value<int>? bookId,
    Value<String>? fileHash,
    Value<DateTime>? importedAt,
    Value<int>? position,
    Value<String?>? day,
    Value<String?>? time,
    Value<String?>? whenText,
    Value<int?>? page,
    Value<int?>? pages,
    Value<double?>? percent,
    Value<String?>? status,
    Value<String?>? reaction,
    Value<String?>? comment,
    Value<bool>? partial,
    Value<String?>? note,
  }) {
    return SkoobEntriesCompanion(
      id: id ?? this.id,
      bookId: bookId ?? this.bookId,
      fileHash: fileHash ?? this.fileHash,
      importedAt: importedAt ?? this.importedAt,
      position: position ?? this.position,
      day: day ?? this.day,
      time: time ?? this.time,
      whenText: whenText ?? this.whenText,
      page: page ?? this.page,
      pages: pages ?? this.pages,
      percent: percent ?? this.percent,
      status: status ?? this.status,
      reaction: reaction ?? this.reaction,
      comment: comment ?? this.comment,
      partial: partial ?? this.partial,
      note: note ?? this.note,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (bookId.present) {
      map['book_id'] = Variable<int>(bookId.value);
    }
    if (fileHash.present) {
      map['file_hash'] = Variable<String>(fileHash.value);
    }
    if (importedAt.present) {
      map['imported_at'] = Variable<DateTime>(importedAt.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (day.present) {
      map['day'] = Variable<String>(day.value);
    }
    if (time.present) {
      map['time'] = Variable<String>(time.value);
    }
    if (whenText.present) {
      map['when_text'] = Variable<String>(whenText.value);
    }
    if (page.present) {
      map['page'] = Variable<int>(page.value);
    }
    if (pages.present) {
      map['pages'] = Variable<int>(pages.value);
    }
    if (percent.present) {
      map['percent'] = Variable<double>(percent.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (reaction.present) {
      map['reaction'] = Variable<String>(reaction.value);
    }
    if (comment.present) {
      map['comment'] = Variable<String>(comment.value);
    }
    if (partial.present) {
      map['partial'] = Variable<bool>(partial.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SkoobEntriesCompanion(')
          ..write('id: $id, ')
          ..write('bookId: $bookId, ')
          ..write('fileHash: $fileHash, ')
          ..write('importedAt: $importedAt, ')
          ..write('position: $position, ')
          ..write('day: $day, ')
          ..write('time: $time, ')
          ..write('whenText: $whenText, ')
          ..write('page: $page, ')
          ..write('pages: $pages, ')
          ..write('percent: $percent, ')
          ..write('status: $status, ')
          ..write('reaction: $reaction, ')
          ..write('comment: $comment, ')
          ..write('partial: $partial, ')
          ..write('note: $note')
          ..write(')'))
        .toString();
  }
}

class $TagsTable extends Tags with TableInfo<$TagsTable, TagRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TagsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _codeMeta = const VerificationMeta('code');
  @override
  late final GeneratedColumn<String> code = GeneratedColumn<String>(
    'code',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _categoryIdMeta = const VerificationMeta(
    'categoryId',
  );
  @override
  late final GeneratedColumn<int> categoryId = GeneratedColumn<int>(
    'category_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _broaderIdMeta = const VerificationMeta(
    'broaderId',
  );
  @override
  late final GeneratedColumn<int> broaderId = GeneratedColumn<int>(
    'broader_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _hintMeta = const VerificationMeta('hint');
  @override
  late final GeneratedColumn<String> hint = GeneratedColumn<String>(
    'hint',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _hiddenMeta = const VerificationMeta('hidden');
  @override
  late final GeneratedColumn<bool> hidden = GeneratedColumn<bool>(
    'hidden',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("hidden" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    code,
    categoryId,
    broaderId,
    hint,
    hidden,
    sortOrder,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'tags';
  @override
  VerificationContext validateIntegrity(
    Insertable<TagRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('code')) {
      context.handle(
        _codeMeta,
        code.isAcceptableOrUnknown(data['code']!, _codeMeta),
      );
    }
    if (data.containsKey('category_id')) {
      context.handle(
        _categoryIdMeta,
        categoryId.isAcceptableOrUnknown(data['category_id']!, _categoryIdMeta),
      );
    }
    if (data.containsKey('broader_id')) {
      context.handle(
        _broaderIdMeta,
        broaderId.isAcceptableOrUnknown(data['broader_id']!, _broaderIdMeta),
      );
    }
    if (data.containsKey('hint')) {
      context.handle(
        _hintMeta,
        hint.isAcceptableOrUnknown(data['hint']!, _hintMeta),
      );
    }
    if (data.containsKey('hidden')) {
      context.handle(
        _hiddenMeta,
        hidden.isAcceptableOrUnknown(data['hidden']!, _hiddenMeta),
      );
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  TagRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TagRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      code: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}code'],
      ),
      categoryId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}category_id'],
      ),
      broaderId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}broader_id'],
      ),
      hint: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}hint'],
      ),
      hidden: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}hidden'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
    );
  }

  @override
  $TagsTable createAlias(String alias) {
    return $TagsTable(attachedDatabase, alias);
  }
}

class TagRow extends DataClass implements Insertable<TagRow> {
  final int id;
  final String name;

  /// Código das que vieram com o app: continua o mesmo se a pessoa muda o nome.
  final String? code;

  /// Dimensão ou grupo. Nulo = tag livre, das que a pessoa cria como quer; com
  /// categoria, é uma classificação.
  final int? categoryId;

  /// A mais ampla de que esta faz parte (Soneto faz parte de Poesia).
  final int? broaderId;
  final String? hint;

  /// Desativada: some do app, mas os livros guardam a ligação.
  final bool hidden;
  final int sortOrder;
  const TagRow({
    required this.id,
    required this.name,
    this.code,
    this.categoryId,
    this.broaderId,
    this.hint,
    required this.hidden,
    required this.sortOrder,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || code != null) {
      map['code'] = Variable<String>(code);
    }
    if (!nullToAbsent || categoryId != null) {
      map['category_id'] = Variable<int>(categoryId);
    }
    if (!nullToAbsent || broaderId != null) {
      map['broader_id'] = Variable<int>(broaderId);
    }
    if (!nullToAbsent || hint != null) {
      map['hint'] = Variable<String>(hint);
    }
    map['hidden'] = Variable<bool>(hidden);
    map['sort_order'] = Variable<int>(sortOrder);
    return map;
  }

  TagsCompanion toCompanion(bool nullToAbsent) {
    return TagsCompanion(
      id: Value(id),
      name: Value(name),
      code: code == null && nullToAbsent ? const Value.absent() : Value(code),
      categoryId: categoryId == null && nullToAbsent
          ? const Value.absent()
          : Value(categoryId),
      broaderId: broaderId == null && nullToAbsent
          ? const Value.absent()
          : Value(broaderId),
      hint: hint == null && nullToAbsent ? const Value.absent() : Value(hint),
      hidden: Value(hidden),
      sortOrder: Value(sortOrder),
    );
  }

  factory TagRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TagRow(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      code: serializer.fromJson<String?>(json['code']),
      categoryId: serializer.fromJson<int?>(json['categoryId']),
      broaderId: serializer.fromJson<int?>(json['broaderId']),
      hint: serializer.fromJson<String?>(json['hint']),
      hidden: serializer.fromJson<bool>(json['hidden']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'code': serializer.toJson<String?>(code),
      'categoryId': serializer.toJson<int?>(categoryId),
      'broaderId': serializer.toJson<int?>(broaderId),
      'hint': serializer.toJson<String?>(hint),
      'hidden': serializer.toJson<bool>(hidden),
      'sortOrder': serializer.toJson<int>(sortOrder),
    };
  }

  TagRow copyWith({
    int? id,
    String? name,
    Value<String?> code = const Value.absent(),
    Value<int?> categoryId = const Value.absent(),
    Value<int?> broaderId = const Value.absent(),
    Value<String?> hint = const Value.absent(),
    bool? hidden,
    int? sortOrder,
  }) => TagRow(
    id: id ?? this.id,
    name: name ?? this.name,
    code: code.present ? code.value : this.code,
    categoryId: categoryId.present ? categoryId.value : this.categoryId,
    broaderId: broaderId.present ? broaderId.value : this.broaderId,
    hint: hint.present ? hint.value : this.hint,
    hidden: hidden ?? this.hidden,
    sortOrder: sortOrder ?? this.sortOrder,
  );
  TagRow copyWithCompanion(TagsCompanion data) {
    return TagRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      code: data.code.present ? data.code.value : this.code,
      categoryId: data.categoryId.present
          ? data.categoryId.value
          : this.categoryId,
      broaderId: data.broaderId.present ? data.broaderId.value : this.broaderId,
      hint: data.hint.present ? data.hint.value : this.hint,
      hidden: data.hidden.present ? data.hidden.value : this.hidden,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TagRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('code: $code, ')
          ..write('categoryId: $categoryId, ')
          ..write('broaderId: $broaderId, ')
          ..write('hint: $hint, ')
          ..write('hidden: $hidden, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    code,
    categoryId,
    broaderId,
    hint,
    hidden,
    sortOrder,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TagRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.code == this.code &&
          other.categoryId == this.categoryId &&
          other.broaderId == this.broaderId &&
          other.hint == this.hint &&
          other.hidden == this.hidden &&
          other.sortOrder == this.sortOrder);
}

class TagsCompanion extends UpdateCompanion<TagRow> {
  final Value<int> id;
  final Value<String> name;
  final Value<String?> code;
  final Value<int?> categoryId;
  final Value<int?> broaderId;
  final Value<String?> hint;
  final Value<bool> hidden;
  final Value<int> sortOrder;
  const TagsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.code = const Value.absent(),
    this.categoryId = const Value.absent(),
    this.broaderId = const Value.absent(),
    this.hint = const Value.absent(),
    this.hidden = const Value.absent(),
    this.sortOrder = const Value.absent(),
  });
  TagsCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    this.code = const Value.absent(),
    this.categoryId = const Value.absent(),
    this.broaderId = const Value.absent(),
    this.hint = const Value.absent(),
    this.hidden = const Value.absent(),
    this.sortOrder = const Value.absent(),
  }) : name = Value(name);
  static Insertable<TagRow> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<String>? code,
    Expression<int>? categoryId,
    Expression<int>? broaderId,
    Expression<String>? hint,
    Expression<bool>? hidden,
    Expression<int>? sortOrder,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (code != null) 'code': code,
      if (categoryId != null) 'category_id': categoryId,
      if (broaderId != null) 'broader_id': broaderId,
      if (hint != null) 'hint': hint,
      if (hidden != null) 'hidden': hidden,
      if (sortOrder != null) 'sort_order': sortOrder,
    });
  }

  TagsCompanion copyWith({
    Value<int>? id,
    Value<String>? name,
    Value<String?>? code,
    Value<int?>? categoryId,
    Value<int?>? broaderId,
    Value<String?>? hint,
    Value<bool>? hidden,
    Value<int>? sortOrder,
  }) {
    return TagsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      code: code ?? this.code,
      categoryId: categoryId ?? this.categoryId,
      broaderId: broaderId ?? this.broaderId,
      hint: hint ?? this.hint,
      hidden: hidden ?? this.hidden,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (code.present) {
      map['code'] = Variable<String>(code.value);
    }
    if (categoryId.present) {
      map['category_id'] = Variable<int>(categoryId.value);
    }
    if (broaderId.present) {
      map['broader_id'] = Variable<int>(broaderId.value);
    }
    if (hint.present) {
      map['hint'] = Variable<String>(hint.value);
    }
    if (hidden.present) {
      map['hidden'] = Variable<bool>(hidden.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TagsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('code: $code, ')
          ..write('categoryId: $categoryId, ')
          ..write('broaderId: $broaderId, ')
          ..write('hint: $hint, ')
          ..write('hidden: $hidden, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }
}

class $TagCategoriesTable extends TagCategories
    with TableInfo<$TagCategoriesTable, TagCategoryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TagCategoriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _codeMeta = const VerificationMeta('code');
  @override
  late final GeneratedColumn<String> code = GeneratedColumn<String>(
    'code',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _parentIdMeta = const VerificationMeta(
    'parentId',
  );
  @override
  late final GeneratedColumn<int> parentId = GeneratedColumn<int>(
    'parent_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _hiddenMeta = const VerificationMeta('hidden');
  @override
  late final GeneratedColumn<bool> hidden = GeneratedColumn<bool>(
    'hidden',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("hidden" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    code,
    name,
    parentId,
    hidden,
    sortOrder,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'tag_categories';
  @override
  VerificationContext validateIntegrity(
    Insertable<TagCategoryRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('code')) {
      context.handle(
        _codeMeta,
        code.isAcceptableOrUnknown(data['code']!, _codeMeta),
      );
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('parent_id')) {
      context.handle(
        _parentIdMeta,
        parentId.isAcceptableOrUnknown(data['parent_id']!, _parentIdMeta),
      );
    }
    if (data.containsKey('hidden')) {
      context.handle(
        _hiddenMeta,
        hidden.isAcceptableOrUnknown(data['hidden']!, _hiddenMeta),
      );
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  TagCategoryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return TagCategoryRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      code: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}code'],
      ),
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      parentId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}parent_id'],
      ),
      hidden: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}hidden'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
    );
  }

  @override
  $TagCategoriesTable createAlias(String alias) {
    return $TagCategoriesTable(attachedDatabase, alias);
  }
}

class TagCategoryRow extends DataClass implements Insertable<TagCategoryRow> {
  final int id;
  final String? code;
  final String name;
  final int? parentId;
  final bool hidden;
  final int sortOrder;
  const TagCategoryRow({
    required this.id,
    this.code,
    required this.name,
    this.parentId,
    required this.hidden,
    required this.sortOrder,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    if (!nullToAbsent || code != null) {
      map['code'] = Variable<String>(code);
    }
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || parentId != null) {
      map['parent_id'] = Variable<int>(parentId);
    }
    map['hidden'] = Variable<bool>(hidden);
    map['sort_order'] = Variable<int>(sortOrder);
    return map;
  }

  TagCategoriesCompanion toCompanion(bool nullToAbsent) {
    return TagCategoriesCompanion(
      id: Value(id),
      code: code == null && nullToAbsent ? const Value.absent() : Value(code),
      name: Value(name),
      parentId: parentId == null && nullToAbsent
          ? const Value.absent()
          : Value(parentId),
      hidden: Value(hidden),
      sortOrder: Value(sortOrder),
    );
  }

  factory TagCategoryRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return TagCategoryRow(
      id: serializer.fromJson<int>(json['id']),
      code: serializer.fromJson<String?>(json['code']),
      name: serializer.fromJson<String>(json['name']),
      parentId: serializer.fromJson<int?>(json['parentId']),
      hidden: serializer.fromJson<bool>(json['hidden']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'code': serializer.toJson<String?>(code),
      'name': serializer.toJson<String>(name),
      'parentId': serializer.toJson<int?>(parentId),
      'hidden': serializer.toJson<bool>(hidden),
      'sortOrder': serializer.toJson<int>(sortOrder),
    };
  }

  TagCategoryRow copyWith({
    int? id,
    Value<String?> code = const Value.absent(),
    String? name,
    Value<int?> parentId = const Value.absent(),
    bool? hidden,
    int? sortOrder,
  }) => TagCategoryRow(
    id: id ?? this.id,
    code: code.present ? code.value : this.code,
    name: name ?? this.name,
    parentId: parentId.present ? parentId.value : this.parentId,
    hidden: hidden ?? this.hidden,
    sortOrder: sortOrder ?? this.sortOrder,
  );
  TagCategoryRow copyWithCompanion(TagCategoriesCompanion data) {
    return TagCategoryRow(
      id: data.id.present ? data.id.value : this.id,
      code: data.code.present ? data.code.value : this.code,
      name: data.name.present ? data.name.value : this.name,
      parentId: data.parentId.present ? data.parentId.value : this.parentId,
      hidden: data.hidden.present ? data.hidden.value : this.hidden,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
    );
  }

  @override
  String toString() {
    return (StringBuffer('TagCategoryRow(')
          ..write('id: $id, ')
          ..write('code: $code, ')
          ..write('name: $name, ')
          ..write('parentId: $parentId, ')
          ..write('hidden: $hidden, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, code, name, parentId, hidden, sortOrder);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TagCategoryRow &&
          other.id == this.id &&
          other.code == this.code &&
          other.name == this.name &&
          other.parentId == this.parentId &&
          other.hidden == this.hidden &&
          other.sortOrder == this.sortOrder);
}

class TagCategoriesCompanion extends UpdateCompanion<TagCategoryRow> {
  final Value<int> id;
  final Value<String?> code;
  final Value<String> name;
  final Value<int?> parentId;
  final Value<bool> hidden;
  final Value<int> sortOrder;
  const TagCategoriesCompanion({
    this.id = const Value.absent(),
    this.code = const Value.absent(),
    this.name = const Value.absent(),
    this.parentId = const Value.absent(),
    this.hidden = const Value.absent(),
    this.sortOrder = const Value.absent(),
  });
  TagCategoriesCompanion.insert({
    this.id = const Value.absent(),
    this.code = const Value.absent(),
    required String name,
    this.parentId = const Value.absent(),
    this.hidden = const Value.absent(),
    this.sortOrder = const Value.absent(),
  }) : name = Value(name);
  static Insertable<TagCategoryRow> custom({
    Expression<int>? id,
    Expression<String>? code,
    Expression<String>? name,
    Expression<int>? parentId,
    Expression<bool>? hidden,
    Expression<int>? sortOrder,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (code != null) 'code': code,
      if (name != null) 'name': name,
      if (parentId != null) 'parent_id': parentId,
      if (hidden != null) 'hidden': hidden,
      if (sortOrder != null) 'sort_order': sortOrder,
    });
  }

  TagCategoriesCompanion copyWith({
    Value<int>? id,
    Value<String?>? code,
    Value<String>? name,
    Value<int?>? parentId,
    Value<bool>? hidden,
    Value<int>? sortOrder,
  }) {
    return TagCategoriesCompanion(
      id: id ?? this.id,
      code: code ?? this.code,
      name: name ?? this.name,
      parentId: parentId ?? this.parentId,
      hidden: hidden ?? this.hidden,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (code.present) {
      map['code'] = Variable<String>(code.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (parentId.present) {
      map['parent_id'] = Variable<int>(parentId.value);
    }
    if (hidden.present) {
      map['hidden'] = Variable<bool>(hidden.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TagCategoriesCompanion(')
          ..write('id: $id, ')
          ..write('code: $code, ')
          ..write('name: $name, ')
          ..write('parentId: $parentId, ')
          ..write('hidden: $hidden, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }
}

class $BookTagsTable extends BookTags
    with TableInfo<$BookTagsTable, BookTagRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BookTagsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _bookIdMeta = const VerificationMeta('bookId');
  @override
  late final GeneratedColumn<int> bookId = GeneratedColumn<int>(
    'book_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES books (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _tagIdMeta = const VerificationMeta('tagId');
  @override
  late final GeneratedColumn<int> tagId = GeneratedColumn<int>(
    'tag_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES tags (id) ON DELETE CASCADE',
    ),
  );
  @override
  List<GeneratedColumn> get $columns => [bookId, tagId];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'book_tags';
  @override
  VerificationContext validateIntegrity(
    Insertable<BookTagRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('book_id')) {
      context.handle(
        _bookIdMeta,
        bookId.isAcceptableOrUnknown(data['book_id']!, _bookIdMeta),
      );
    } else if (isInserting) {
      context.missing(_bookIdMeta);
    }
    if (data.containsKey('tag_id')) {
      context.handle(
        _tagIdMeta,
        tagId.isAcceptableOrUnknown(data['tag_id']!, _tagIdMeta),
      );
    } else if (isInserting) {
      context.missing(_tagIdMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {bookId, tagId};
  @override
  BookTagRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BookTagRow(
      bookId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}book_id'],
      )!,
      tagId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}tag_id'],
      )!,
    );
  }

  @override
  $BookTagsTable createAlias(String alias) {
    return $BookTagsTable(attachedDatabase, alias);
  }
}

class BookTagRow extends DataClass implements Insertable<BookTagRow> {
  final int bookId;
  final int tagId;
  const BookTagRow({required this.bookId, required this.tagId});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['book_id'] = Variable<int>(bookId);
    map['tag_id'] = Variable<int>(tagId);
    return map;
  }

  BookTagsCompanion toCompanion(bool nullToAbsent) {
    return BookTagsCompanion(bookId: Value(bookId), tagId: Value(tagId));
  }

  factory BookTagRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BookTagRow(
      bookId: serializer.fromJson<int>(json['bookId']),
      tagId: serializer.fromJson<int>(json['tagId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'bookId': serializer.toJson<int>(bookId),
      'tagId': serializer.toJson<int>(tagId),
    };
  }

  BookTagRow copyWith({int? bookId, int? tagId}) =>
      BookTagRow(bookId: bookId ?? this.bookId, tagId: tagId ?? this.tagId);
  BookTagRow copyWithCompanion(BookTagsCompanion data) {
    return BookTagRow(
      bookId: data.bookId.present ? data.bookId.value : this.bookId,
      tagId: data.tagId.present ? data.tagId.value : this.tagId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BookTagRow(')
          ..write('bookId: $bookId, ')
          ..write('tagId: $tagId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(bookId, tagId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BookTagRow &&
          other.bookId == this.bookId &&
          other.tagId == this.tagId);
}

class BookTagsCompanion extends UpdateCompanion<BookTagRow> {
  final Value<int> bookId;
  final Value<int> tagId;
  final Value<int> rowid;
  const BookTagsCompanion({
    this.bookId = const Value.absent(),
    this.tagId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  BookTagsCompanion.insert({
    required int bookId,
    required int tagId,
    this.rowid = const Value.absent(),
  }) : bookId = Value(bookId),
       tagId = Value(tagId);
  static Insertable<BookTagRow> custom({
    Expression<int>? bookId,
    Expression<int>? tagId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (bookId != null) 'book_id': bookId,
      if (tagId != null) 'tag_id': tagId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  BookTagsCompanion copyWith({
    Value<int>? bookId,
    Value<int>? tagId,
    Value<int>? rowid,
  }) {
    return BookTagsCompanion(
      bookId: bookId ?? this.bookId,
      tagId: tagId ?? this.tagId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (bookId.present) {
      map['book_id'] = Variable<int>(bookId.value);
    }
    if (tagId.present) {
      map['tag_id'] = Variable<int>(tagId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BookTagsCompanion(')
          ..write('bookId: $bookId, ')
          ..write('tagId: $tagId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CollectionsTable extends Collections
    with TableInfo<$CollectionsTable, CollectionRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CollectionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _rankedMeta = const VerificationMeta('ranked');
  @override
  late final GeneratedColumn<bool> ranked = GeneratedColumn<bool>(
    'ranked',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("ranked" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [id, name, createdAt, kind, ranked];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'collections';
  @override
  VerificationContext validateIntegrity(
    Insertable<CollectionRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    }
    if (data.containsKey('ranked')) {
      context.handle(
        _rankedMeta,
        ranked.isAcceptableOrUnknown(data['ranked']!, _rankedMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CollectionRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CollectionRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      ),
      ranked: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}ranked'],
      )!,
    );
  }

  @override
  $CollectionsTable createAlias(String alias) {
    return $CollectionsTable(attachedDatabase, alias);
  }
}

class CollectionRow extends DataClass implements Insertable<CollectionRow> {
  final int id;
  final String name;
  final DateTime createdAt;

  /// 'favorites' na que o coração enche (só uma); nulo nas outras.
  final String? kind;

  /// Mostrada como ranking: os livros valem pela posição.
  final bool ranked;
  const CollectionRow({
    required this.id,
    required this.name,
    required this.createdAt,
    this.kind,
    required this.ranked,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    map['created_at'] = Variable<DateTime>(createdAt);
    if (!nullToAbsent || kind != null) {
      map['kind'] = Variable<String>(kind);
    }
    map['ranked'] = Variable<bool>(ranked);
    return map;
  }

  CollectionsCompanion toCompanion(bool nullToAbsent) {
    return CollectionsCompanion(
      id: Value(id),
      name: Value(name),
      createdAt: Value(createdAt),
      kind: kind == null && nullToAbsent ? const Value.absent() : Value(kind),
      ranked: Value(ranked),
    );
  }

  factory CollectionRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CollectionRow(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      kind: serializer.fromJson<String?>(json['kind']),
      ranked: serializer.fromJson<bool>(json['ranked']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'kind': serializer.toJson<String?>(kind),
      'ranked': serializer.toJson<bool>(ranked),
    };
  }

  CollectionRow copyWith({
    int? id,
    String? name,
    DateTime? createdAt,
    Value<String?> kind = const Value.absent(),
    bool? ranked,
  }) => CollectionRow(
    id: id ?? this.id,
    name: name ?? this.name,
    createdAt: createdAt ?? this.createdAt,
    kind: kind.present ? kind.value : this.kind,
    ranked: ranked ?? this.ranked,
  );
  CollectionRow copyWithCompanion(CollectionsCompanion data) {
    return CollectionRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      kind: data.kind.present ? data.kind.value : this.kind,
      ranked: data.ranked.present ? data.ranked.value : this.ranked,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CollectionRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('createdAt: $createdAt, ')
          ..write('kind: $kind, ')
          ..write('ranked: $ranked')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, createdAt, kind, ranked);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CollectionRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.createdAt == this.createdAt &&
          other.kind == this.kind &&
          other.ranked == this.ranked);
}

class CollectionsCompanion extends UpdateCompanion<CollectionRow> {
  final Value<int> id;
  final Value<String> name;
  final Value<DateTime> createdAt;
  final Value<String?> kind;
  final Value<bool> ranked;
  const CollectionsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.kind = const Value.absent(),
    this.ranked = const Value.absent(),
  });
  CollectionsCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    required DateTime createdAt,
    this.kind = const Value.absent(),
    this.ranked = const Value.absent(),
  }) : name = Value(name),
       createdAt = Value(createdAt);
  static Insertable<CollectionRow> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<DateTime>? createdAt,
    Expression<String>? kind,
    Expression<bool>? ranked,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (createdAt != null) 'created_at': createdAt,
      if (kind != null) 'kind': kind,
      if (ranked != null) 'ranked': ranked,
    });
  }

  CollectionsCompanion copyWith({
    Value<int>? id,
    Value<String>? name,
    Value<DateTime>? createdAt,
    Value<String?>? kind,
    Value<bool>? ranked,
  }) {
    return CollectionsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      createdAt: createdAt ?? this.createdAt,
      kind: kind ?? this.kind,
      ranked: ranked ?? this.ranked,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (ranked.present) {
      map['ranked'] = Variable<bool>(ranked.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CollectionsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('createdAt: $createdAt, ')
          ..write('kind: $kind, ')
          ..write('ranked: $ranked')
          ..write(')'))
        .toString();
  }
}

class $CollectionBooksTable extends CollectionBooks
    with TableInfo<$CollectionBooksTable, CollectionBookRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CollectionBooksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _collectionIdMeta = const VerificationMeta(
    'collectionId',
  );
  @override
  late final GeneratedColumn<int> collectionId = GeneratedColumn<int>(
    'collection_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES collections (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _bookIdMeta = const VerificationMeta('bookId');
  @override
  late final GeneratedColumn<int> bookId = GeneratedColumn<int>(
    'book_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES books (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [collectionId, bookId, position];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'collection_books';
  @override
  VerificationContext validateIntegrity(
    Insertable<CollectionBookRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('collection_id')) {
      context.handle(
        _collectionIdMeta,
        collectionId.isAcceptableOrUnknown(
          data['collection_id']!,
          _collectionIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_collectionIdMeta);
    }
    if (data.containsKey('book_id')) {
      context.handle(
        _bookIdMeta,
        bookId.isAcceptableOrUnknown(data['book_id']!, _bookIdMeta),
      );
    } else if (isInserting) {
      context.missing(_bookIdMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {collectionId, bookId};
  @override
  CollectionBookRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CollectionBookRow(
      collectionId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}collection_id'],
      )!,
      bookId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}book_id'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
    );
  }

  @override
  $CollectionBooksTable createAlias(String alias) {
    return $CollectionBooksTable(attachedDatabase, alias);
  }
}

class CollectionBookRow extends DataClass
    implements Insertable<CollectionBookRow> {
  final int collectionId;
  final int bookId;

  /// O lugar na coleção, a partir de 0, pode ter vãos. Guardado também quando ela
  /// não está como ranking, para a ordem não se perder.
  final int position;
  const CollectionBookRow({
    required this.collectionId,
    required this.bookId,
    required this.position,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['collection_id'] = Variable<int>(collectionId);
    map['book_id'] = Variable<int>(bookId);
    map['position'] = Variable<int>(position);
    return map;
  }

  CollectionBooksCompanion toCompanion(bool nullToAbsent) {
    return CollectionBooksCompanion(
      collectionId: Value(collectionId),
      bookId: Value(bookId),
      position: Value(position),
    );
  }

  factory CollectionBookRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CollectionBookRow(
      collectionId: serializer.fromJson<int>(json['collectionId']),
      bookId: serializer.fromJson<int>(json['bookId']),
      position: serializer.fromJson<int>(json['position']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'collectionId': serializer.toJson<int>(collectionId),
      'bookId': serializer.toJson<int>(bookId),
      'position': serializer.toJson<int>(position),
    };
  }

  CollectionBookRow copyWith({int? collectionId, int? bookId, int? position}) =>
      CollectionBookRow(
        collectionId: collectionId ?? this.collectionId,
        bookId: bookId ?? this.bookId,
        position: position ?? this.position,
      );
  CollectionBookRow copyWithCompanion(CollectionBooksCompanion data) {
    return CollectionBookRow(
      collectionId: data.collectionId.present
          ? data.collectionId.value
          : this.collectionId,
      bookId: data.bookId.present ? data.bookId.value : this.bookId,
      position: data.position.present ? data.position.value : this.position,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CollectionBookRow(')
          ..write('collectionId: $collectionId, ')
          ..write('bookId: $bookId, ')
          ..write('position: $position')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(collectionId, bookId, position);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CollectionBookRow &&
          other.collectionId == this.collectionId &&
          other.bookId == this.bookId &&
          other.position == this.position);
}

class CollectionBooksCompanion extends UpdateCompanion<CollectionBookRow> {
  final Value<int> collectionId;
  final Value<int> bookId;
  final Value<int> position;
  final Value<int> rowid;
  const CollectionBooksCompanion({
    this.collectionId = const Value.absent(),
    this.bookId = const Value.absent(),
    this.position = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CollectionBooksCompanion.insert({
    required int collectionId,
    required int bookId,
    this.position = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : collectionId = Value(collectionId),
       bookId = Value(bookId);
  static Insertable<CollectionBookRow> custom({
    Expression<int>? collectionId,
    Expression<int>? bookId,
    Expression<int>? position,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (collectionId != null) 'collection_id': collectionId,
      if (bookId != null) 'book_id': bookId,
      if (position != null) 'position': position,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CollectionBooksCompanion copyWith({
    Value<int>? collectionId,
    Value<int>? bookId,
    Value<int>? position,
    Value<int>? rowid,
  }) {
    return CollectionBooksCompanion(
      collectionId: collectionId ?? this.collectionId,
      bookId: bookId ?? this.bookId,
      position: position ?? this.position,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (collectionId.present) {
      map['collection_id'] = Variable<int>(collectionId.value);
    }
    if (bookId.present) {
      map['book_id'] = Variable<int>(bookId.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CollectionBooksCompanion(')
          ..write('collectionId: $collectionId, ')
          ..write('bookId: $bookId, ')
          ..write('position: $position, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $BookcasesTable extends Bookcases
    with TableInfo<$BookcasesTable, BookcaseRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BookcasesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _codeMeta = const VerificationMeta('code');
  @override
  late final GeneratedColumn<String> code = GeneratedColumn<String>(
    'code',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [id, name, code, sortOrder];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'bookcases';
  @override
  VerificationContext validateIntegrity(
    Insertable<BookcaseRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('code')) {
      context.handle(
        _codeMeta,
        code.isAcceptableOrUnknown(data['code']!, _codeMeta),
      );
    } else if (isInserting) {
      context.missing(_codeMeta);
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  BookcaseRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return BookcaseRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      code: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}code'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
    );
  }

  @override
  $BookcasesTable createAlias(String alias) {
    return $BookcasesTable(attachedDatabase, alias);
  }
}

class BookcaseRow extends DataClass implements Insertable<BookcaseRow> {
  final int id;
  final String name;
  final String code;
  final int sortOrder;
  const BookcaseRow({
    required this.id,
    required this.name,
    required this.code,
    required this.sortOrder,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    map['code'] = Variable<String>(code);
    map['sort_order'] = Variable<int>(sortOrder);
    return map;
  }

  BookcasesCompanion toCompanion(bool nullToAbsent) {
    return BookcasesCompanion(
      id: Value(id),
      name: Value(name),
      code: Value(code),
      sortOrder: Value(sortOrder),
    );
  }

  factory BookcaseRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return BookcaseRow(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      code: serializer.fromJson<String>(json['code']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'code': serializer.toJson<String>(code),
      'sortOrder': serializer.toJson<int>(sortOrder),
    };
  }

  BookcaseRow copyWith({int? id, String? name, String? code, int? sortOrder}) =>
      BookcaseRow(
        id: id ?? this.id,
        name: name ?? this.name,
        code: code ?? this.code,
        sortOrder: sortOrder ?? this.sortOrder,
      );
  BookcaseRow copyWithCompanion(BookcasesCompanion data) {
    return BookcaseRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      code: data.code.present ? data.code.value : this.code,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
    );
  }

  @override
  String toString() {
    return (StringBuffer('BookcaseRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('code: $code, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, code, sortOrder);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is BookcaseRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.code == this.code &&
          other.sortOrder == this.sortOrder);
}

class BookcasesCompanion extends UpdateCompanion<BookcaseRow> {
  final Value<int> id;
  final Value<String> name;
  final Value<String> code;
  final Value<int> sortOrder;
  const BookcasesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.code = const Value.absent(),
    this.sortOrder = const Value.absent(),
  });
  BookcasesCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    required String code,
    this.sortOrder = const Value.absent(),
  }) : name = Value(name),
       code = Value(code);
  static Insertable<BookcaseRow> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<String>? code,
    Expression<int>? sortOrder,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (code != null) 'code': code,
      if (sortOrder != null) 'sort_order': sortOrder,
    });
  }

  BookcasesCompanion copyWith({
    Value<int>? id,
    Value<String>? name,
    Value<String>? code,
    Value<int>? sortOrder,
  }) {
    return BookcasesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      code: code ?? this.code,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (code.present) {
      map['code'] = Variable<String>(code.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BookcasesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('code: $code, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }
}

class $ShelvesTable extends Shelves with TableInfo<$ShelvesTable, ShelfRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ShelvesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _bookcaseIdMeta = const VerificationMeta(
    'bookcaseId',
  );
  @override
  late final GeneratedColumn<int> bookcaseId = GeneratedColumn<int>(
    'bookcase_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES bookcases (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _labelMeta = const VerificationMeta('label');
  @override
  late final GeneratedColumn<String> label = GeneratedColumn<String>(
    'label',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [id, bookcaseId, label, sortOrder];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'shelves';
  @override
  VerificationContext validateIntegrity(
    Insertable<ShelfRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('bookcase_id')) {
      context.handle(
        _bookcaseIdMeta,
        bookcaseId.isAcceptableOrUnknown(data['bookcase_id']!, _bookcaseIdMeta),
      );
    } else if (isInserting) {
      context.missing(_bookcaseIdMeta);
    }
    if (data.containsKey('label')) {
      context.handle(
        _labelMeta,
        label.isAcceptableOrUnknown(data['label']!, _labelMeta),
      );
    } else if (isInserting) {
      context.missing(_labelMeta);
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  List<Set<GeneratedColumn>> get uniqueKeys => [
    {bookcaseId, label},
  ];
  @override
  ShelfRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ShelfRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      bookcaseId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}bookcase_id'],
      )!,
      label: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}label'],
      )!,
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
    );
  }

  @override
  $ShelvesTable createAlias(String alias) {
    return $ShelvesTable(attachedDatabase, alias);
  }
}

class ShelfRow extends DataClass implements Insertable<ShelfRow> {
  final int id;
  final int bookcaseId;
  final String label;
  final int sortOrder;
  const ShelfRow({
    required this.id,
    required this.bookcaseId,
    required this.label,
    required this.sortOrder,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['bookcase_id'] = Variable<int>(bookcaseId);
    map['label'] = Variable<String>(label);
    map['sort_order'] = Variable<int>(sortOrder);
    return map;
  }

  ShelvesCompanion toCompanion(bool nullToAbsent) {
    return ShelvesCompanion(
      id: Value(id),
      bookcaseId: Value(bookcaseId),
      label: Value(label),
      sortOrder: Value(sortOrder),
    );
  }

  factory ShelfRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ShelfRow(
      id: serializer.fromJson<int>(json['id']),
      bookcaseId: serializer.fromJson<int>(json['bookcaseId']),
      label: serializer.fromJson<String>(json['label']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'bookcaseId': serializer.toJson<int>(bookcaseId),
      'label': serializer.toJson<String>(label),
      'sortOrder': serializer.toJson<int>(sortOrder),
    };
  }

  ShelfRow copyWith({
    int? id,
    int? bookcaseId,
    String? label,
    int? sortOrder,
  }) => ShelfRow(
    id: id ?? this.id,
    bookcaseId: bookcaseId ?? this.bookcaseId,
    label: label ?? this.label,
    sortOrder: sortOrder ?? this.sortOrder,
  );
  ShelfRow copyWithCompanion(ShelvesCompanion data) {
    return ShelfRow(
      id: data.id.present ? data.id.value : this.id,
      bookcaseId: data.bookcaseId.present
          ? data.bookcaseId.value
          : this.bookcaseId,
      label: data.label.present ? data.label.value : this.label,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ShelfRow(')
          ..write('id: $id, ')
          ..write('bookcaseId: $bookcaseId, ')
          ..write('label: $label, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, bookcaseId, label, sortOrder);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ShelfRow &&
          other.id == this.id &&
          other.bookcaseId == this.bookcaseId &&
          other.label == this.label &&
          other.sortOrder == this.sortOrder);
}

class ShelvesCompanion extends UpdateCompanion<ShelfRow> {
  final Value<int> id;
  final Value<int> bookcaseId;
  final Value<String> label;
  final Value<int> sortOrder;
  const ShelvesCompanion({
    this.id = const Value.absent(),
    this.bookcaseId = const Value.absent(),
    this.label = const Value.absent(),
    this.sortOrder = const Value.absent(),
  });
  ShelvesCompanion.insert({
    this.id = const Value.absent(),
    required int bookcaseId,
    required String label,
    this.sortOrder = const Value.absent(),
  }) : bookcaseId = Value(bookcaseId),
       label = Value(label);
  static Insertable<ShelfRow> custom({
    Expression<int>? id,
    Expression<int>? bookcaseId,
    Expression<String>? label,
    Expression<int>? sortOrder,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (bookcaseId != null) 'bookcase_id': bookcaseId,
      if (label != null) 'label': label,
      if (sortOrder != null) 'sort_order': sortOrder,
    });
  }

  ShelvesCompanion copyWith({
    Value<int>? id,
    Value<int>? bookcaseId,
    Value<String>? label,
    Value<int>? sortOrder,
  }) {
    return ShelvesCompanion(
      id: id ?? this.id,
      bookcaseId: bookcaseId ?? this.bookcaseId,
      label: label ?? this.label,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (bookcaseId.present) {
      map['bookcase_id'] = Variable<int>(bookcaseId.value);
    }
    if (label.present) {
      map['label'] = Variable<String>(label.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ShelvesCompanion(')
          ..write('id: $id, ')
          ..write('bookcaseId: $bookcaseId, ')
          ..write('label: $label, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }
}

class $BookLocationsTable extends BookLocations
    with TableInfo<$BookLocationsTable, LocationRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $BookLocationsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _bookIdMeta = const VerificationMeta('bookId');
  @override
  late final GeneratedColumn<int> bookId = GeneratedColumn<int>(
    'book_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES books (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _shelfIdMeta = const VerificationMeta(
    'shelfId',
  );
  @override
  late final GeneratedColumn<int> shelfId = GeneratedColumn<int>(
    'shelf_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES shelves (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _poseMeta = const VerificationMeta('pose');
  @override
  late final GeneratedColumn<String> pose = GeneratedColumn<String>(
    'pose',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [bookId, shelfId, position, pose];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'book_locations';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocationRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('book_id')) {
      context.handle(
        _bookIdMeta,
        bookId.isAcceptableOrUnknown(data['book_id']!, _bookIdMeta),
      );
    }
    if (data.containsKey('shelf_id')) {
      context.handle(
        _shelfIdMeta,
        shelfId.isAcceptableOrUnknown(data['shelf_id']!, _shelfIdMeta),
      );
    } else if (isInserting) {
      context.missing(_shelfIdMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    if (data.containsKey('pose')) {
      context.handle(
        _poseMeta,
        pose.isAcceptableOrUnknown(data['pose']!, _poseMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {bookId};
  @override
  LocationRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocationRow(
      bookId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}book_id'],
      )!,
      shelfId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}shelf_id'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      pose: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pose'],
      ),
    );
  }

  @override
  $BookLocationsTable createAlias(String alias) {
    return $BookLocationsTable(attachedDatabase, alias);
  }
}

class LocationRow extends DataClass implements Insertable<LocationRow> {
  final int bookId;
  final int shelfId;
  final int position;

  /// v13: como o livro está posto. Nulo = em pé, o comum; h = deitado, numa pilha ao
  /// lado dos outros; hv = deitado em cima dos que estão em pé.
  final String? pose;
  const LocationRow({
    required this.bookId,
    required this.shelfId,
    required this.position,
    this.pose,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['book_id'] = Variable<int>(bookId);
    map['shelf_id'] = Variable<int>(shelfId);
    map['position'] = Variable<int>(position);
    if (!nullToAbsent || pose != null) {
      map['pose'] = Variable<String>(pose);
    }
    return map;
  }

  BookLocationsCompanion toCompanion(bool nullToAbsent) {
    return BookLocationsCompanion(
      bookId: Value(bookId),
      shelfId: Value(shelfId),
      position: Value(position),
      pose: pose == null && nullToAbsent ? const Value.absent() : Value(pose),
    );
  }

  factory LocationRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocationRow(
      bookId: serializer.fromJson<int>(json['bookId']),
      shelfId: serializer.fromJson<int>(json['shelfId']),
      position: serializer.fromJson<int>(json['position']),
      pose: serializer.fromJson<String?>(json['pose']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'bookId': serializer.toJson<int>(bookId),
      'shelfId': serializer.toJson<int>(shelfId),
      'position': serializer.toJson<int>(position),
      'pose': serializer.toJson<String?>(pose),
    };
  }

  LocationRow copyWith({
    int? bookId,
    int? shelfId,
    int? position,
    Value<String?> pose = const Value.absent(),
  }) => LocationRow(
    bookId: bookId ?? this.bookId,
    shelfId: shelfId ?? this.shelfId,
    position: position ?? this.position,
    pose: pose.present ? pose.value : this.pose,
  );
  LocationRow copyWithCompanion(BookLocationsCompanion data) {
    return LocationRow(
      bookId: data.bookId.present ? data.bookId.value : this.bookId,
      shelfId: data.shelfId.present ? data.shelfId.value : this.shelfId,
      position: data.position.present ? data.position.value : this.position,
      pose: data.pose.present ? data.pose.value : this.pose,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocationRow(')
          ..write('bookId: $bookId, ')
          ..write('shelfId: $shelfId, ')
          ..write('position: $position, ')
          ..write('pose: $pose')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(bookId, shelfId, position, pose);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocationRow &&
          other.bookId == this.bookId &&
          other.shelfId == this.shelfId &&
          other.position == this.position &&
          other.pose == this.pose);
}

class BookLocationsCompanion extends UpdateCompanion<LocationRow> {
  final Value<int> bookId;
  final Value<int> shelfId;
  final Value<int> position;
  final Value<String?> pose;
  const BookLocationsCompanion({
    this.bookId = const Value.absent(),
    this.shelfId = const Value.absent(),
    this.position = const Value.absent(),
    this.pose = const Value.absent(),
  });
  BookLocationsCompanion.insert({
    this.bookId = const Value.absent(),
    required int shelfId,
    required int position,
    this.pose = const Value.absent(),
  }) : shelfId = Value(shelfId),
       position = Value(position);
  static Insertable<LocationRow> custom({
    Expression<int>? bookId,
    Expression<int>? shelfId,
    Expression<int>? position,
    Expression<String>? pose,
  }) {
    return RawValuesInsertable({
      if (bookId != null) 'book_id': bookId,
      if (shelfId != null) 'shelf_id': shelfId,
      if (position != null) 'position': position,
      if (pose != null) 'pose': pose,
    });
  }

  BookLocationsCompanion copyWith({
    Value<int>? bookId,
    Value<int>? shelfId,
    Value<int>? position,
    Value<String?>? pose,
  }) {
    return BookLocationsCompanion(
      bookId: bookId ?? this.bookId,
      shelfId: shelfId ?? this.shelfId,
      position: position ?? this.position,
      pose: pose ?? this.pose,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (bookId.present) {
      map['book_id'] = Variable<int>(bookId.value);
    }
    if (shelfId.present) {
      map['shelf_id'] = Variable<int>(shelfId.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (pose.present) {
      map['pose'] = Variable<String>(pose.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('BookLocationsCompanion(')
          ..write('bookId: $bookId, ')
          ..write('shelfId: $shelfId, ')
          ..write('position: $position, ')
          ..write('pose: $pose')
          ..write(')'))
        .toString();
  }
}

class $AppSettingsTable extends AppSettings
    with TableInfo<$AppSettingsTable, SettingRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AppSettingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'app_settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<SettingRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  SettingRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SettingRow(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $AppSettingsTable createAlias(String alias) {
    return $AppSettingsTable(attachedDatabase, alias);
  }
}

class SettingRow extends DataClass implements Insertable<SettingRow> {
  final String key;
  final String value;
  const SettingRow({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  AppSettingsCompanion toCompanion(bool nullToAbsent) {
    return AppSettingsCompanion(key: Value(key), value: Value(value));
  }

  factory SettingRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SettingRow(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
    };
  }

  SettingRow copyWith({String? key, String? value}) =>
      SettingRow(key: key ?? this.key, value: value ?? this.value);
  SettingRow copyWithCompanion(AppSettingsCompanion data) {
    return SettingRow(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SettingRow(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SettingRow &&
          other.key == this.key &&
          other.value == this.value);
}

class AppSettingsCompanion extends UpdateCompanion<SettingRow> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const AppSettingsCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AppSettingsCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<SettingRow> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AppSettingsCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return AppSettingsCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AppSettingsCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $BooksTable books = $BooksTable(this);
  late final $MetadataCacheTable metadataCache = $MetadataCacheTable(this);
  late final $PendingLookupsTable pendingLookups = $PendingLookupsTable(this);
  late final $ReadsTable reads = $ReadsTable(this);
  late final $ReadingSessionsTable readingSessions = $ReadingSessionsTable(
    this,
  );
  late final $PageMarksTable pageMarks = $PageMarksTable(this);
  late final $LoansTable loans = $LoansTable(this);
  late final $NotesTable notes = $NotesTable(this);
  late final $SkoobEntriesTable skoobEntries = $SkoobEntriesTable(this);
  late final $TagsTable tags = $TagsTable(this);
  late final $TagCategoriesTable tagCategories = $TagCategoriesTable(this);
  late final $BookTagsTable bookTags = $BookTagsTable(this);
  late final $CollectionsTable collections = $CollectionsTable(this);
  late final $CollectionBooksTable collectionBooks = $CollectionBooksTable(
    this,
  );
  late final $BookcasesTable bookcases = $BookcasesTable(this);
  late final $ShelvesTable shelves = $ShelvesTable(this);
  late final $BookLocationsTable bookLocations = $BookLocationsTable(this);
  late final $AppSettingsTable appSettings = $AppSettingsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    books,
    metadataCache,
    pendingLookups,
    reads,
    readingSessions,
    pageMarks,
    loans,
    notes,
    skoobEntries,
    tags,
    tagCategories,
    bookTags,
    collections,
    collectionBooks,
    bookcases,
    shelves,
    bookLocations,
    appSettings,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'books',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('reads', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'reads',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('reading_sessions', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'books',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('reading_sessions', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'reads',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('page_marks', kind: UpdateKind.update)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'books',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('page_marks', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'books',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('loans', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'books',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('notes', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'books',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('skoob_entries', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'books',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('book_tags', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'tags',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('book_tags', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'collections',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('collection_books', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'books',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('collection_books', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'bookcases',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('shelves', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'books',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('book_locations', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'shelves',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('book_locations', kind: UpdateKind.delete)],
    ),
  ]);
}

typedef $$BooksTableCreateCompanionBuilder =
    BooksCompanion Function({
      Value<int> id,
      Value<String?> isbn13,
      required String title,
      Value<String?> subtitle,
      Value<String> authors,
      Value<String?> publisher,
      Value<int?> publishedYear,
      Value<int?> pageCount,
      Value<String?> languageCode,
      Value<String?> description,
      Value<String?> coverFile,
      required String metadataStatus,
      Value<String> userEditedFields,
      required DateTime createdAt,
      required DateTime updatedAt,
      Value<double?> rating,
      Value<String?> seriesName,
      Value<double?> seriesIndex,
      Value<bool> wishlist,
      Value<String> acquisition,
      Value<double?> price,
      Value<DateTime?> acquiredAt,
      Value<DateTime?> dueAt,
      Value<String?> format,
      Value<String?> originalLanguage,
      Value<String> translators,
      Value<int?> coverColor,
      Value<String?> originCountry,
      Value<int?> originalYear,
      Value<String?> digital,
      Value<bool?> digitalBought,
      Value<double?> digitalPrice,
      Value<DateTime?> digitalAt,
      Value<int?> spineColor,
      Value<double?> pageSeconds,
      Value<int?> wholeSeconds,
      Value<String?> edition,
    });
typedef $$BooksTableUpdateCompanionBuilder =
    BooksCompanion Function({
      Value<int> id,
      Value<String?> isbn13,
      Value<String> title,
      Value<String?> subtitle,
      Value<String> authors,
      Value<String?> publisher,
      Value<int?> publishedYear,
      Value<int?> pageCount,
      Value<String?> languageCode,
      Value<String?> description,
      Value<String?> coverFile,
      Value<String> metadataStatus,
      Value<String> userEditedFields,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<double?> rating,
      Value<String?> seriesName,
      Value<double?> seriesIndex,
      Value<bool> wishlist,
      Value<String> acquisition,
      Value<double?> price,
      Value<DateTime?> acquiredAt,
      Value<DateTime?> dueAt,
      Value<String?> format,
      Value<String?> originalLanguage,
      Value<String> translators,
      Value<int?> coverColor,
      Value<String?> originCountry,
      Value<int?> originalYear,
      Value<String?> digital,
      Value<bool?> digitalBought,
      Value<double?> digitalPrice,
      Value<DateTime?> digitalAt,
      Value<int?> spineColor,
      Value<double?> pageSeconds,
      Value<int?> wholeSeconds,
      Value<String?> edition,
    });

final class $$BooksTableReferences
    extends BaseReferences<_$AppDatabase, $BooksTable, BookRow> {
  $$BooksTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$ReadsTable, List<ReadRow>> _readsRefsTable(
    _$AppDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.reads,
    aliasName: $_aliasNameGenerator(db.books.id, db.reads.bookId),
  );

  $$ReadsTableProcessedTableManager get readsRefs {
    final manager = $$ReadsTableTableManager(
      $_db,
      $_db.reads,
    ).filter((f) => f.bookId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_readsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$ReadingSessionsTable, List<SessionRow>>
  _readingSessionsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.readingSessions,
    aliasName: $_aliasNameGenerator(db.books.id, db.readingSessions.bookId),
  );

  $$ReadingSessionsTableProcessedTableManager get readingSessionsRefs {
    final manager = $$ReadingSessionsTableTableManager(
      $_db,
      $_db.readingSessions,
    ).filter((f) => f.bookId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _readingSessionsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$PageMarksTable, List<PageMarkRow>>
  _pageMarksRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.pageMarks,
    aliasName: $_aliasNameGenerator(db.books.id, db.pageMarks.bookId),
  );

  $$PageMarksTableProcessedTableManager get pageMarksRefs {
    final manager = $$PageMarksTableTableManager(
      $_db,
      $_db.pageMarks,
    ).filter((f) => f.bookId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_pageMarksRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$LoansTable, List<LoanRow>> _loansRefsTable(
    _$AppDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.loans,
    aliasName: $_aliasNameGenerator(db.books.id, db.loans.bookId),
  );

  $$LoansTableProcessedTableManager get loansRefs {
    final manager = $$LoansTableTableManager(
      $_db,
      $_db.loans,
    ).filter((f) => f.bookId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_loansRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$NotesTable, List<NoteRow>> _notesRefsTable(
    _$AppDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.notes,
    aliasName: $_aliasNameGenerator(db.books.id, db.notes.bookId),
  );

  $$NotesTableProcessedTableManager get notesRefs {
    final manager = $$NotesTableTableManager(
      $_db,
      $_db.notes,
    ).filter((f) => f.bookId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_notesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$SkoobEntriesTable, List<SkoobRow>>
  _skoobEntriesRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.skoobEntries,
    aliasName: $_aliasNameGenerator(db.books.id, db.skoobEntries.bookId),
  );

  $$SkoobEntriesTableProcessedTableManager get skoobEntriesRefs {
    final manager = $$SkoobEntriesTableTableManager(
      $_db,
      $_db.skoobEntries,
    ).filter((f) => f.bookId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_skoobEntriesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$BookTagsTable, List<BookTagRow>>
  _bookTagsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.bookTags,
    aliasName: $_aliasNameGenerator(db.books.id, db.bookTags.bookId),
  );

  $$BookTagsTableProcessedTableManager get bookTagsRefs {
    final manager = $$BookTagsTableTableManager(
      $_db,
      $_db.bookTags,
    ).filter((f) => f.bookId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_bookTagsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$CollectionBooksTable, List<CollectionBookRow>>
  _collectionBooksRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.collectionBooks,
    aliasName: $_aliasNameGenerator(db.books.id, db.collectionBooks.bookId),
  );

  $$CollectionBooksTableProcessedTableManager get collectionBooksRefs {
    final manager = $$CollectionBooksTableTableManager(
      $_db,
      $_db.collectionBooks,
    ).filter((f) => f.bookId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _collectionBooksRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$BookLocationsTable, List<LocationRow>>
  _bookLocationsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.bookLocations,
    aliasName: $_aliasNameGenerator(db.books.id, db.bookLocations.bookId),
  );

  $$BookLocationsTableProcessedTableManager get bookLocationsRefs {
    final manager = $$BookLocationsTableTableManager(
      $_db,
      $_db.bookLocations,
    ).filter((f) => f.bookId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_bookLocationsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$BooksTableFilterComposer extends Composer<_$AppDatabase, $BooksTable> {
  $$BooksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get isbn13 => $composableBuilder(
    column: $table.isbn13,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get subtitle => $composableBuilder(
    column: $table.subtitle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get authors => $composableBuilder(
    column: $table.authors,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get publisher => $composableBuilder(
    column: $table.publisher,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get publishedYear => $composableBuilder(
    column: $table.publishedYear,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get pageCount => $composableBuilder(
    column: $table.pageCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get languageCode => $composableBuilder(
    column: $table.languageCode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get coverFile => $composableBuilder(
    column: $table.coverFile,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get metadataStatus => $composableBuilder(
    column: $table.metadataStatus,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get userEditedFields => $composableBuilder(
    column: $table.userEditedFields,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get rating => $composableBuilder(
    column: $table.rating,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get seriesName => $composableBuilder(
    column: $table.seriesName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get seriesIndex => $composableBuilder(
    column: $table.seriesIndex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get wishlist => $composableBuilder(
    column: $table.wishlist,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get acquisition => $composableBuilder(
    column: $table.acquisition,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get price => $composableBuilder(
    column: $table.price,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get acquiredAt => $composableBuilder(
    column: $table.acquiredAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get dueAt => $composableBuilder(
    column: $table.dueAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get format => $composableBuilder(
    column: $table.format,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get originalLanguage => $composableBuilder(
    column: $table.originalLanguage,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get translators => $composableBuilder(
    column: $table.translators,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get coverColor => $composableBuilder(
    column: $table.coverColor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get originCountry => $composableBuilder(
    column: $table.originCountry,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get originalYear => $composableBuilder(
    column: $table.originalYear,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get digital => $composableBuilder(
    column: $table.digital,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get digitalBought => $composableBuilder(
    column: $table.digitalBought,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get digitalPrice => $composableBuilder(
    column: $table.digitalPrice,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get digitalAt => $composableBuilder(
    column: $table.digitalAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get spineColor => $composableBuilder(
    column: $table.spineColor,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get pageSeconds => $composableBuilder(
    column: $table.pageSeconds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get wholeSeconds => $composableBuilder(
    column: $table.wholeSeconds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get edition => $composableBuilder(
    column: $table.edition,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> readsRefs(
    Expression<bool> Function($$ReadsTableFilterComposer f) f,
  ) {
    final $$ReadsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.reads,
      getReferencedColumn: (t) => t.bookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ReadsTableFilterComposer(
            $db: $db,
            $table: $db.reads,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> readingSessionsRefs(
    Expression<bool> Function($$ReadingSessionsTableFilterComposer f) f,
  ) {
    final $$ReadingSessionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.readingSessions,
      getReferencedColumn: (t) => t.bookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ReadingSessionsTableFilterComposer(
            $db: $db,
            $table: $db.readingSessions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> pageMarksRefs(
    Expression<bool> Function($$PageMarksTableFilterComposer f) f,
  ) {
    final $$PageMarksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.pageMarks,
      getReferencedColumn: (t) => t.bookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PageMarksTableFilterComposer(
            $db: $db,
            $table: $db.pageMarks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> loansRefs(
    Expression<bool> Function($$LoansTableFilterComposer f) f,
  ) {
    final $$LoansTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.loans,
      getReferencedColumn: (t) => t.bookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LoansTableFilterComposer(
            $db: $db,
            $table: $db.loans,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> notesRefs(
    Expression<bool> Function($$NotesTableFilterComposer f) f,
  ) {
    final $$NotesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.notes,
      getReferencedColumn: (t) => t.bookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NotesTableFilterComposer(
            $db: $db,
            $table: $db.notes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> skoobEntriesRefs(
    Expression<bool> Function($$SkoobEntriesTableFilterComposer f) f,
  ) {
    final $$SkoobEntriesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.skoobEntries,
      getReferencedColumn: (t) => t.bookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SkoobEntriesTableFilterComposer(
            $db: $db,
            $table: $db.skoobEntries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> bookTagsRefs(
    Expression<bool> Function($$BookTagsTableFilterComposer f) f,
  ) {
    final $$BookTagsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.bookTags,
      getReferencedColumn: (t) => t.bookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BookTagsTableFilterComposer(
            $db: $db,
            $table: $db.bookTags,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> collectionBooksRefs(
    Expression<bool> Function($$CollectionBooksTableFilterComposer f) f,
  ) {
    final $$CollectionBooksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.collectionBooks,
      getReferencedColumn: (t) => t.bookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CollectionBooksTableFilterComposer(
            $db: $db,
            $table: $db.collectionBooks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> bookLocationsRefs(
    Expression<bool> Function($$BookLocationsTableFilterComposer f) f,
  ) {
    final $$BookLocationsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.bookLocations,
      getReferencedColumn: (t) => t.bookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BookLocationsTableFilterComposer(
            $db: $db,
            $table: $db.bookLocations,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$BooksTableOrderingComposer
    extends Composer<_$AppDatabase, $BooksTable> {
  $$BooksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get isbn13 => $composableBuilder(
    column: $table.isbn13,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get subtitle => $composableBuilder(
    column: $table.subtitle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get authors => $composableBuilder(
    column: $table.authors,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get publisher => $composableBuilder(
    column: $table.publisher,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get publishedYear => $composableBuilder(
    column: $table.publishedYear,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get pageCount => $composableBuilder(
    column: $table.pageCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get languageCode => $composableBuilder(
    column: $table.languageCode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get coverFile => $composableBuilder(
    column: $table.coverFile,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get metadataStatus => $composableBuilder(
    column: $table.metadataStatus,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get userEditedFields => $composableBuilder(
    column: $table.userEditedFields,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get rating => $composableBuilder(
    column: $table.rating,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get seriesName => $composableBuilder(
    column: $table.seriesName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get seriesIndex => $composableBuilder(
    column: $table.seriesIndex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get wishlist => $composableBuilder(
    column: $table.wishlist,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get acquisition => $composableBuilder(
    column: $table.acquisition,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get price => $composableBuilder(
    column: $table.price,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get acquiredAt => $composableBuilder(
    column: $table.acquiredAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get dueAt => $composableBuilder(
    column: $table.dueAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get format => $composableBuilder(
    column: $table.format,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get originalLanguage => $composableBuilder(
    column: $table.originalLanguage,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get translators => $composableBuilder(
    column: $table.translators,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get coverColor => $composableBuilder(
    column: $table.coverColor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get originCountry => $composableBuilder(
    column: $table.originCountry,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get originalYear => $composableBuilder(
    column: $table.originalYear,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get digital => $composableBuilder(
    column: $table.digital,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get digitalBought => $composableBuilder(
    column: $table.digitalBought,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get digitalPrice => $composableBuilder(
    column: $table.digitalPrice,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get digitalAt => $composableBuilder(
    column: $table.digitalAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get spineColor => $composableBuilder(
    column: $table.spineColor,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get pageSeconds => $composableBuilder(
    column: $table.pageSeconds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get wholeSeconds => $composableBuilder(
    column: $table.wholeSeconds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get edition => $composableBuilder(
    column: $table.edition,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BooksTableAnnotationComposer
    extends Composer<_$AppDatabase, $BooksTable> {
  $$BooksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get isbn13 =>
      $composableBuilder(column: $table.isbn13, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get subtitle =>
      $composableBuilder(column: $table.subtitle, builder: (column) => column);

  GeneratedColumn<String> get authors =>
      $composableBuilder(column: $table.authors, builder: (column) => column);

  GeneratedColumn<String> get publisher =>
      $composableBuilder(column: $table.publisher, builder: (column) => column);

  GeneratedColumn<int> get publishedYear => $composableBuilder(
    column: $table.publishedYear,
    builder: (column) => column,
  );

  GeneratedColumn<int> get pageCount =>
      $composableBuilder(column: $table.pageCount, builder: (column) => column);

  GeneratedColumn<String> get languageCode => $composableBuilder(
    column: $table.languageCode,
    builder: (column) => column,
  );

  GeneratedColumn<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => column,
  );

  GeneratedColumn<String> get coverFile =>
      $composableBuilder(column: $table.coverFile, builder: (column) => column);

  GeneratedColumn<String> get metadataStatus => $composableBuilder(
    column: $table.metadataStatus,
    builder: (column) => column,
  );

  GeneratedColumn<String> get userEditedFields => $composableBuilder(
    column: $table.userEditedFields,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<double> get rating =>
      $composableBuilder(column: $table.rating, builder: (column) => column);

  GeneratedColumn<String> get seriesName => $composableBuilder(
    column: $table.seriesName,
    builder: (column) => column,
  );

  GeneratedColumn<double> get seriesIndex => $composableBuilder(
    column: $table.seriesIndex,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get wishlist =>
      $composableBuilder(column: $table.wishlist, builder: (column) => column);

  GeneratedColumn<String> get acquisition => $composableBuilder(
    column: $table.acquisition,
    builder: (column) => column,
  );

  GeneratedColumn<double> get price =>
      $composableBuilder(column: $table.price, builder: (column) => column);

  GeneratedColumn<DateTime> get acquiredAt => $composableBuilder(
    column: $table.acquiredAt,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get dueAt =>
      $composableBuilder(column: $table.dueAt, builder: (column) => column);

  GeneratedColumn<String> get format =>
      $composableBuilder(column: $table.format, builder: (column) => column);

  GeneratedColumn<String> get originalLanguage => $composableBuilder(
    column: $table.originalLanguage,
    builder: (column) => column,
  );

  GeneratedColumn<String> get translators => $composableBuilder(
    column: $table.translators,
    builder: (column) => column,
  );

  GeneratedColumn<int> get coverColor => $composableBuilder(
    column: $table.coverColor,
    builder: (column) => column,
  );

  GeneratedColumn<String> get originCountry => $composableBuilder(
    column: $table.originCountry,
    builder: (column) => column,
  );

  GeneratedColumn<int> get originalYear => $composableBuilder(
    column: $table.originalYear,
    builder: (column) => column,
  );

  GeneratedColumn<String> get digital =>
      $composableBuilder(column: $table.digital, builder: (column) => column);

  GeneratedColumn<bool> get digitalBought => $composableBuilder(
    column: $table.digitalBought,
    builder: (column) => column,
  );

  GeneratedColumn<double> get digitalPrice => $composableBuilder(
    column: $table.digitalPrice,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get digitalAt =>
      $composableBuilder(column: $table.digitalAt, builder: (column) => column);

  GeneratedColumn<int> get spineColor => $composableBuilder(
    column: $table.spineColor,
    builder: (column) => column,
  );

  GeneratedColumn<double> get pageSeconds => $composableBuilder(
    column: $table.pageSeconds,
    builder: (column) => column,
  );

  GeneratedColumn<int> get wholeSeconds => $composableBuilder(
    column: $table.wholeSeconds,
    builder: (column) => column,
  );

  GeneratedColumn<String> get edition =>
      $composableBuilder(column: $table.edition, builder: (column) => column);

  Expression<T> readsRefs<T extends Object>(
    Expression<T> Function($$ReadsTableAnnotationComposer a) f,
  ) {
    final $$ReadsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.reads,
      getReferencedColumn: (t) => t.bookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ReadsTableAnnotationComposer(
            $db: $db,
            $table: $db.reads,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> readingSessionsRefs<T extends Object>(
    Expression<T> Function($$ReadingSessionsTableAnnotationComposer a) f,
  ) {
    final $$ReadingSessionsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.readingSessions,
      getReferencedColumn: (t) => t.bookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ReadingSessionsTableAnnotationComposer(
            $db: $db,
            $table: $db.readingSessions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> pageMarksRefs<T extends Object>(
    Expression<T> Function($$PageMarksTableAnnotationComposer a) f,
  ) {
    final $$PageMarksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.pageMarks,
      getReferencedColumn: (t) => t.bookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PageMarksTableAnnotationComposer(
            $db: $db,
            $table: $db.pageMarks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> loansRefs<T extends Object>(
    Expression<T> Function($$LoansTableAnnotationComposer a) f,
  ) {
    final $$LoansTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.loans,
      getReferencedColumn: (t) => t.bookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$LoansTableAnnotationComposer(
            $db: $db,
            $table: $db.loans,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> notesRefs<T extends Object>(
    Expression<T> Function($$NotesTableAnnotationComposer a) f,
  ) {
    final $$NotesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.notes,
      getReferencedColumn: (t) => t.bookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$NotesTableAnnotationComposer(
            $db: $db,
            $table: $db.notes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> skoobEntriesRefs<T extends Object>(
    Expression<T> Function($$SkoobEntriesTableAnnotationComposer a) f,
  ) {
    final $$SkoobEntriesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.skoobEntries,
      getReferencedColumn: (t) => t.bookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$SkoobEntriesTableAnnotationComposer(
            $db: $db,
            $table: $db.skoobEntries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> bookTagsRefs<T extends Object>(
    Expression<T> Function($$BookTagsTableAnnotationComposer a) f,
  ) {
    final $$BookTagsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.bookTags,
      getReferencedColumn: (t) => t.bookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BookTagsTableAnnotationComposer(
            $db: $db,
            $table: $db.bookTags,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> collectionBooksRefs<T extends Object>(
    Expression<T> Function($$CollectionBooksTableAnnotationComposer a) f,
  ) {
    final $$CollectionBooksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.collectionBooks,
      getReferencedColumn: (t) => t.bookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CollectionBooksTableAnnotationComposer(
            $db: $db,
            $table: $db.collectionBooks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> bookLocationsRefs<T extends Object>(
    Expression<T> Function($$BookLocationsTableAnnotationComposer a) f,
  ) {
    final $$BookLocationsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.bookLocations,
      getReferencedColumn: (t) => t.bookId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BookLocationsTableAnnotationComposer(
            $db: $db,
            $table: $db.bookLocations,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$BooksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $BooksTable,
          BookRow,
          $$BooksTableFilterComposer,
          $$BooksTableOrderingComposer,
          $$BooksTableAnnotationComposer,
          $$BooksTableCreateCompanionBuilder,
          $$BooksTableUpdateCompanionBuilder,
          (BookRow, $$BooksTableReferences),
          BookRow,
          PrefetchHooks Function({
            bool readsRefs,
            bool readingSessionsRefs,
            bool pageMarksRefs,
            bool loansRefs,
            bool notesRefs,
            bool skoobEntriesRefs,
            bool bookTagsRefs,
            bool collectionBooksRefs,
            bool bookLocationsRefs,
          })
        > {
  $$BooksTableTableManager(_$AppDatabase db, $BooksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BooksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BooksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BooksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String?> isbn13 = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String?> subtitle = const Value.absent(),
                Value<String> authors = const Value.absent(),
                Value<String?> publisher = const Value.absent(),
                Value<int?> publishedYear = const Value.absent(),
                Value<int?> pageCount = const Value.absent(),
                Value<String?> languageCode = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<String?> coverFile = const Value.absent(),
                Value<String> metadataStatus = const Value.absent(),
                Value<String> userEditedFields = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<double?> rating = const Value.absent(),
                Value<String?> seriesName = const Value.absent(),
                Value<double?> seriesIndex = const Value.absent(),
                Value<bool> wishlist = const Value.absent(),
                Value<String> acquisition = const Value.absent(),
                Value<double?> price = const Value.absent(),
                Value<DateTime?> acquiredAt = const Value.absent(),
                Value<DateTime?> dueAt = const Value.absent(),
                Value<String?> format = const Value.absent(),
                Value<String?> originalLanguage = const Value.absent(),
                Value<String> translators = const Value.absent(),
                Value<int?> coverColor = const Value.absent(),
                Value<String?> originCountry = const Value.absent(),
                Value<int?> originalYear = const Value.absent(),
                Value<String?> digital = const Value.absent(),
                Value<bool?> digitalBought = const Value.absent(),
                Value<double?> digitalPrice = const Value.absent(),
                Value<DateTime?> digitalAt = const Value.absent(),
                Value<int?> spineColor = const Value.absent(),
                Value<double?> pageSeconds = const Value.absent(),
                Value<int?> wholeSeconds = const Value.absent(),
                Value<String?> edition = const Value.absent(),
              }) => BooksCompanion(
                id: id,
                isbn13: isbn13,
                title: title,
                subtitle: subtitle,
                authors: authors,
                publisher: publisher,
                publishedYear: publishedYear,
                pageCount: pageCount,
                languageCode: languageCode,
                description: description,
                coverFile: coverFile,
                metadataStatus: metadataStatus,
                userEditedFields: userEditedFields,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rating: rating,
                seriesName: seriesName,
                seriesIndex: seriesIndex,
                wishlist: wishlist,
                acquisition: acquisition,
                price: price,
                acquiredAt: acquiredAt,
                dueAt: dueAt,
                format: format,
                originalLanguage: originalLanguage,
                translators: translators,
                coverColor: coverColor,
                originCountry: originCountry,
                originalYear: originalYear,
                digital: digital,
                digitalBought: digitalBought,
                digitalPrice: digitalPrice,
                digitalAt: digitalAt,
                spineColor: spineColor,
                pageSeconds: pageSeconds,
                wholeSeconds: wholeSeconds,
                edition: edition,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String?> isbn13 = const Value.absent(),
                required String title,
                Value<String?> subtitle = const Value.absent(),
                Value<String> authors = const Value.absent(),
                Value<String?> publisher = const Value.absent(),
                Value<int?> publishedYear = const Value.absent(),
                Value<int?> pageCount = const Value.absent(),
                Value<String?> languageCode = const Value.absent(),
                Value<String?> description = const Value.absent(),
                Value<String?> coverFile = const Value.absent(),
                required String metadataStatus,
                Value<String> userEditedFields = const Value.absent(),
                required DateTime createdAt,
                required DateTime updatedAt,
                Value<double?> rating = const Value.absent(),
                Value<String?> seriesName = const Value.absent(),
                Value<double?> seriesIndex = const Value.absent(),
                Value<bool> wishlist = const Value.absent(),
                Value<String> acquisition = const Value.absent(),
                Value<double?> price = const Value.absent(),
                Value<DateTime?> acquiredAt = const Value.absent(),
                Value<DateTime?> dueAt = const Value.absent(),
                Value<String?> format = const Value.absent(),
                Value<String?> originalLanguage = const Value.absent(),
                Value<String> translators = const Value.absent(),
                Value<int?> coverColor = const Value.absent(),
                Value<String?> originCountry = const Value.absent(),
                Value<int?> originalYear = const Value.absent(),
                Value<String?> digital = const Value.absent(),
                Value<bool?> digitalBought = const Value.absent(),
                Value<double?> digitalPrice = const Value.absent(),
                Value<DateTime?> digitalAt = const Value.absent(),
                Value<int?> spineColor = const Value.absent(),
                Value<double?> pageSeconds = const Value.absent(),
                Value<int?> wholeSeconds = const Value.absent(),
                Value<String?> edition = const Value.absent(),
              }) => BooksCompanion.insert(
                id: id,
                isbn13: isbn13,
                title: title,
                subtitle: subtitle,
                authors: authors,
                publisher: publisher,
                publishedYear: publishedYear,
                pageCount: pageCount,
                languageCode: languageCode,
                description: description,
                coverFile: coverFile,
                metadataStatus: metadataStatus,
                userEditedFields: userEditedFields,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rating: rating,
                seriesName: seriesName,
                seriesIndex: seriesIndex,
                wishlist: wishlist,
                acquisition: acquisition,
                price: price,
                acquiredAt: acquiredAt,
                dueAt: dueAt,
                format: format,
                originalLanguage: originalLanguage,
                translators: translators,
                coverColor: coverColor,
                originCountry: originCountry,
                originalYear: originalYear,
                digital: digital,
                digitalBought: digitalBought,
                digitalPrice: digitalPrice,
                digitalAt: digitalAt,
                spineColor: spineColor,
                pageSeconds: pageSeconds,
                wholeSeconds: wholeSeconds,
                edition: edition,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) =>
                    (e.readTable(table), $$BooksTableReferences(db, table, e)),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                readsRefs = false,
                readingSessionsRefs = false,
                pageMarksRefs = false,
                loansRefs = false,
                notesRefs = false,
                skoobEntriesRefs = false,
                bookTagsRefs = false,
                collectionBooksRefs = false,
                bookLocationsRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (readsRefs) db.reads,
                    if (readingSessionsRefs) db.readingSessions,
                    if (pageMarksRefs) db.pageMarks,
                    if (loansRefs) db.loans,
                    if (notesRefs) db.notes,
                    if (skoobEntriesRefs) db.skoobEntries,
                    if (bookTagsRefs) db.bookTags,
                    if (collectionBooksRefs) db.collectionBooks,
                    if (bookLocationsRefs) db.bookLocations,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (readsRefs)
                        await $_getPrefetchedData<
                          BookRow,
                          $BooksTable,
                          ReadRow
                        >(
                          currentTable: table,
                          referencedTable: $$BooksTableReferences
                              ._readsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$BooksTableReferences(db, table, p0).readsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.bookId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (readingSessionsRefs)
                        await $_getPrefetchedData<
                          BookRow,
                          $BooksTable,
                          SessionRow
                        >(
                          currentTable: table,
                          referencedTable: $$BooksTableReferences
                              ._readingSessionsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$BooksTableReferences(
                                db,
                                table,
                                p0,
                              ).readingSessionsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.bookId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (pageMarksRefs)
                        await $_getPrefetchedData<
                          BookRow,
                          $BooksTable,
                          PageMarkRow
                        >(
                          currentTable: table,
                          referencedTable: $$BooksTableReferences
                              ._pageMarksRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$BooksTableReferences(
                                db,
                                table,
                                p0,
                              ).pageMarksRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.bookId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (loansRefs)
                        await $_getPrefetchedData<
                          BookRow,
                          $BooksTable,
                          LoanRow
                        >(
                          currentTable: table,
                          referencedTable: $$BooksTableReferences
                              ._loansRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$BooksTableReferences(db, table, p0).loansRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.bookId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (notesRefs)
                        await $_getPrefetchedData<
                          BookRow,
                          $BooksTable,
                          NoteRow
                        >(
                          currentTable: table,
                          referencedTable: $$BooksTableReferences
                              ._notesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$BooksTableReferences(db, table, p0).notesRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.bookId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (skoobEntriesRefs)
                        await $_getPrefetchedData<
                          BookRow,
                          $BooksTable,
                          SkoobRow
                        >(
                          currentTable: table,
                          referencedTable: $$BooksTableReferences
                              ._skoobEntriesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$BooksTableReferences(
                                db,
                                table,
                                p0,
                              ).skoobEntriesRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.bookId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (bookTagsRefs)
                        await $_getPrefetchedData<
                          BookRow,
                          $BooksTable,
                          BookTagRow
                        >(
                          currentTable: table,
                          referencedTable: $$BooksTableReferences
                              ._bookTagsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$BooksTableReferences(
                                db,
                                table,
                                p0,
                              ).bookTagsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.bookId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (collectionBooksRefs)
                        await $_getPrefetchedData<
                          BookRow,
                          $BooksTable,
                          CollectionBookRow
                        >(
                          currentTable: table,
                          referencedTable: $$BooksTableReferences
                              ._collectionBooksRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$BooksTableReferences(
                                db,
                                table,
                                p0,
                              ).collectionBooksRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.bookId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (bookLocationsRefs)
                        await $_getPrefetchedData<
                          BookRow,
                          $BooksTable,
                          LocationRow
                        >(
                          currentTable: table,
                          referencedTable: $$BooksTableReferences
                              ._bookLocationsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$BooksTableReferences(
                                db,
                                table,
                                p0,
                              ).bookLocationsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.bookId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$BooksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $BooksTable,
      BookRow,
      $$BooksTableFilterComposer,
      $$BooksTableOrderingComposer,
      $$BooksTableAnnotationComposer,
      $$BooksTableCreateCompanionBuilder,
      $$BooksTableUpdateCompanionBuilder,
      (BookRow, $$BooksTableReferences),
      BookRow,
      PrefetchHooks Function({
        bool readsRefs,
        bool readingSessionsRefs,
        bool pageMarksRefs,
        bool loansRefs,
        bool notesRefs,
        bool skoobEntriesRefs,
        bool bookTagsRefs,
        bool collectionBooksRefs,
        bool bookLocationsRefs,
      })
    >;
typedef $$MetadataCacheTableCreateCompanionBuilder =
    MetadataCacheCompanion Function({
      required String isbn13,
      required String providerId,
      required String payload,
      required DateTime fetchedAt,
      Value<int> rowid,
    });
typedef $$MetadataCacheTableUpdateCompanionBuilder =
    MetadataCacheCompanion Function({
      Value<String> isbn13,
      Value<String> providerId,
      Value<String> payload,
      Value<DateTime> fetchedAt,
      Value<int> rowid,
    });

class $$MetadataCacheTableFilterComposer
    extends Composer<_$AppDatabase, $MetadataCacheTable> {
  $$MetadataCacheTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get isbn13 => $composableBuilder(
    column: $table.isbn13,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get providerId => $composableBuilder(
    column: $table.providerId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get fetchedAt => $composableBuilder(
    column: $table.fetchedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$MetadataCacheTableOrderingComposer
    extends Composer<_$AppDatabase, $MetadataCacheTable> {
  $$MetadataCacheTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get isbn13 => $composableBuilder(
    column: $table.isbn13,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get providerId => $composableBuilder(
    column: $table.providerId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payload => $composableBuilder(
    column: $table.payload,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get fetchedAt => $composableBuilder(
    column: $table.fetchedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$MetadataCacheTableAnnotationComposer
    extends Composer<_$AppDatabase, $MetadataCacheTable> {
  $$MetadataCacheTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get isbn13 =>
      $composableBuilder(column: $table.isbn13, builder: (column) => column);

  GeneratedColumn<String> get providerId => $composableBuilder(
    column: $table.providerId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => column);

  GeneratedColumn<DateTime> get fetchedAt =>
      $composableBuilder(column: $table.fetchedAt, builder: (column) => column);
}

class $$MetadataCacheTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $MetadataCacheTable,
          CacheRow,
          $$MetadataCacheTableFilterComposer,
          $$MetadataCacheTableOrderingComposer,
          $$MetadataCacheTableAnnotationComposer,
          $$MetadataCacheTableCreateCompanionBuilder,
          $$MetadataCacheTableUpdateCompanionBuilder,
          (
            CacheRow,
            BaseReferences<_$AppDatabase, $MetadataCacheTable, CacheRow>,
          ),
          CacheRow,
          PrefetchHooks Function()
        > {
  $$MetadataCacheTableTableManager(_$AppDatabase db, $MetadataCacheTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MetadataCacheTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MetadataCacheTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MetadataCacheTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> isbn13 = const Value.absent(),
                Value<String> providerId = const Value.absent(),
                Value<String> payload = const Value.absent(),
                Value<DateTime> fetchedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MetadataCacheCompanion(
                isbn13: isbn13,
                providerId: providerId,
                payload: payload,
                fetchedAt: fetchedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String isbn13,
                required String providerId,
                required String payload,
                required DateTime fetchedAt,
                Value<int> rowid = const Value.absent(),
              }) => MetadataCacheCompanion.insert(
                isbn13: isbn13,
                providerId: providerId,
                payload: payload,
                fetchedAt: fetchedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$MetadataCacheTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $MetadataCacheTable,
      CacheRow,
      $$MetadataCacheTableFilterComposer,
      $$MetadataCacheTableOrderingComposer,
      $$MetadataCacheTableAnnotationComposer,
      $$MetadataCacheTableCreateCompanionBuilder,
      $$MetadataCacheTableUpdateCompanionBuilder,
      (CacheRow, BaseReferences<_$AppDatabase, $MetadataCacheTable, CacheRow>),
      CacheRow,
      PrefetchHooks Function()
    >;
typedef $$PendingLookupsTableCreateCompanionBuilder =
    PendingLookupsCompanion Function({
      required String isbn13,
      Value<int> attempts,
      Value<String?> lastError,
      required DateTime nextTryAt,
      Value<int> rowid,
    });
typedef $$PendingLookupsTableUpdateCompanionBuilder =
    PendingLookupsCompanion Function({
      Value<String> isbn13,
      Value<int> attempts,
      Value<String?> lastError,
      Value<DateTime> nextTryAt,
      Value<int> rowid,
    });

class $$PendingLookupsTableFilterComposer
    extends Composer<_$AppDatabase, $PendingLookupsTable> {
  $$PendingLookupsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get isbn13 => $composableBuilder(
    column: $table.isbn13,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get attempts => $composableBuilder(
    column: $table.attempts,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lastError => $composableBuilder(
    column: $table.lastError,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get nextTryAt => $composableBuilder(
    column: $table.nextTryAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PendingLookupsTableOrderingComposer
    extends Composer<_$AppDatabase, $PendingLookupsTable> {
  $$PendingLookupsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get isbn13 => $composableBuilder(
    column: $table.isbn13,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get attempts => $composableBuilder(
    column: $table.attempts,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lastError => $composableBuilder(
    column: $table.lastError,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get nextTryAt => $composableBuilder(
    column: $table.nextTryAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PendingLookupsTableAnnotationComposer
    extends Composer<_$AppDatabase, $PendingLookupsTable> {
  $$PendingLookupsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get isbn13 =>
      $composableBuilder(column: $table.isbn13, builder: (column) => column);

  GeneratedColumn<int> get attempts =>
      $composableBuilder(column: $table.attempts, builder: (column) => column);

  GeneratedColumn<String> get lastError =>
      $composableBuilder(column: $table.lastError, builder: (column) => column);

  GeneratedColumn<DateTime> get nextTryAt =>
      $composableBuilder(column: $table.nextTryAt, builder: (column) => column);
}

class $$PendingLookupsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PendingLookupsTable,
          PendingRow,
          $$PendingLookupsTableFilterComposer,
          $$PendingLookupsTableOrderingComposer,
          $$PendingLookupsTableAnnotationComposer,
          $$PendingLookupsTableCreateCompanionBuilder,
          $$PendingLookupsTableUpdateCompanionBuilder,
          (
            PendingRow,
            BaseReferences<_$AppDatabase, $PendingLookupsTable, PendingRow>,
          ),
          PendingRow,
          PrefetchHooks Function()
        > {
  $$PendingLookupsTableTableManager(
    _$AppDatabase db,
    $PendingLookupsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PendingLookupsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PendingLookupsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PendingLookupsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> isbn13 = const Value.absent(),
                Value<int> attempts = const Value.absent(),
                Value<String?> lastError = const Value.absent(),
                Value<DateTime> nextTryAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PendingLookupsCompanion(
                isbn13: isbn13,
                attempts: attempts,
                lastError: lastError,
                nextTryAt: nextTryAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String isbn13,
                Value<int> attempts = const Value.absent(),
                Value<String?> lastError = const Value.absent(),
                required DateTime nextTryAt,
                Value<int> rowid = const Value.absent(),
              }) => PendingLookupsCompanion.insert(
                isbn13: isbn13,
                attempts: attempts,
                lastError: lastError,
                nextTryAt: nextTryAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PendingLookupsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PendingLookupsTable,
      PendingRow,
      $$PendingLookupsTableFilterComposer,
      $$PendingLookupsTableOrderingComposer,
      $$PendingLookupsTableAnnotationComposer,
      $$PendingLookupsTableCreateCompanionBuilder,
      $$PendingLookupsTableUpdateCompanionBuilder,
      (
        PendingRow,
        BaseReferences<_$AppDatabase, $PendingLookupsTable, PendingRow>,
      ),
      PendingRow,
      PrefetchHooks Function()
    >;
typedef $$ReadsTableCreateCompanionBuilder =
    ReadsCompanion Function({
      Value<int> id,
      required int bookId,
      required String status,
      required DateTime startedAt,
      Value<DateTime?> finishedAt,
      Value<int> currentPage,
      Value<bool> yearOnly,
      Value<bool> startKnown,
      Value<double?> rating,
      Value<String?> medium,
    });
typedef $$ReadsTableUpdateCompanionBuilder =
    ReadsCompanion Function({
      Value<int> id,
      Value<int> bookId,
      Value<String> status,
      Value<DateTime> startedAt,
      Value<DateTime?> finishedAt,
      Value<int> currentPage,
      Value<bool> yearOnly,
      Value<bool> startKnown,
      Value<double?> rating,
      Value<String?> medium,
    });

final class $$ReadsTableReferences
    extends BaseReferences<_$AppDatabase, $ReadsTable, ReadRow> {
  $$ReadsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $BooksTable _bookIdTable(_$AppDatabase db) =>
      db.books.createAlias($_aliasNameGenerator(db.reads.bookId, db.books.id));

  $$BooksTableProcessedTableManager get bookId {
    final $_column = $_itemColumn<int>('book_id')!;

    final manager = $$BooksTableTableManager(
      $_db,
      $_db.books,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_bookIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$ReadingSessionsTable, List<SessionRow>>
  _readingSessionsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.readingSessions,
    aliasName: $_aliasNameGenerator(db.reads.id, db.readingSessions.readId),
  );

  $$ReadingSessionsTableProcessedTableManager get readingSessionsRefs {
    final manager = $$ReadingSessionsTableTableManager(
      $_db,
      $_db.readingSessions,
    ).filter((f) => f.readId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _readingSessionsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$PageMarksTable, List<PageMarkRow>>
  _pageMarksRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.pageMarks,
    aliasName: $_aliasNameGenerator(db.reads.id, db.pageMarks.readId),
  );

  $$PageMarksTableProcessedTableManager get pageMarksRefs {
    final manager = $$PageMarksTableTableManager(
      $_db,
      $_db.pageMarks,
    ).filter((f) => f.readId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_pageMarksRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$ReadsTableFilterComposer extends Composer<_$AppDatabase, $ReadsTable> {
  $$ReadsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get finishedAt => $composableBuilder(
    column: $table.finishedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get currentPage => $composableBuilder(
    column: $table.currentPage,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get yearOnly => $composableBuilder(
    column: $table.yearOnly,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get startKnown => $composableBuilder(
    column: $table.startKnown,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get rating => $composableBuilder(
    column: $table.rating,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get medium => $composableBuilder(
    column: $table.medium,
    builder: (column) => ColumnFilters(column),
  );

  $$BooksTableFilterComposer get bookId {
    final $$BooksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookId,
      referencedTable: $db.books,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BooksTableFilterComposer(
            $db: $db,
            $table: $db.books,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> readingSessionsRefs(
    Expression<bool> Function($$ReadingSessionsTableFilterComposer f) f,
  ) {
    final $$ReadingSessionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.readingSessions,
      getReferencedColumn: (t) => t.readId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ReadingSessionsTableFilterComposer(
            $db: $db,
            $table: $db.readingSessions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> pageMarksRefs(
    Expression<bool> Function($$PageMarksTableFilterComposer f) f,
  ) {
    final $$PageMarksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.pageMarks,
      getReferencedColumn: (t) => t.readId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PageMarksTableFilterComposer(
            $db: $db,
            $table: $db.pageMarks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ReadsTableOrderingComposer
    extends Composer<_$AppDatabase, $ReadsTable> {
  $$ReadsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get finishedAt => $composableBuilder(
    column: $table.finishedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get currentPage => $composableBuilder(
    column: $table.currentPage,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get yearOnly => $composableBuilder(
    column: $table.yearOnly,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get startKnown => $composableBuilder(
    column: $table.startKnown,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get rating => $composableBuilder(
    column: $table.rating,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get medium => $composableBuilder(
    column: $table.medium,
    builder: (column) => ColumnOrderings(column),
  );

  $$BooksTableOrderingComposer get bookId {
    final $$BooksTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookId,
      referencedTable: $db.books,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BooksTableOrderingComposer(
            $db: $db,
            $table: $db.books,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ReadsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ReadsTable> {
  $$ReadsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<DateTime> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get finishedAt => $composableBuilder(
    column: $table.finishedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get currentPage => $composableBuilder(
    column: $table.currentPage,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get yearOnly =>
      $composableBuilder(column: $table.yearOnly, builder: (column) => column);

  GeneratedColumn<bool> get startKnown => $composableBuilder(
    column: $table.startKnown,
    builder: (column) => column,
  );

  GeneratedColumn<double> get rating =>
      $composableBuilder(column: $table.rating, builder: (column) => column);

  GeneratedColumn<String> get medium =>
      $composableBuilder(column: $table.medium, builder: (column) => column);

  $$BooksTableAnnotationComposer get bookId {
    final $$BooksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookId,
      referencedTable: $db.books,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BooksTableAnnotationComposer(
            $db: $db,
            $table: $db.books,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> readingSessionsRefs<T extends Object>(
    Expression<T> Function($$ReadingSessionsTableAnnotationComposer a) f,
  ) {
    final $$ReadingSessionsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.readingSessions,
      getReferencedColumn: (t) => t.readId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ReadingSessionsTableAnnotationComposer(
            $db: $db,
            $table: $db.readingSessions,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> pageMarksRefs<T extends Object>(
    Expression<T> Function($$PageMarksTableAnnotationComposer a) f,
  ) {
    final $$PageMarksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.pageMarks,
      getReferencedColumn: (t) => t.readId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$PageMarksTableAnnotationComposer(
            $db: $db,
            $table: $db.pageMarks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ReadsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ReadsTable,
          ReadRow,
          $$ReadsTableFilterComposer,
          $$ReadsTableOrderingComposer,
          $$ReadsTableAnnotationComposer,
          $$ReadsTableCreateCompanionBuilder,
          $$ReadsTableUpdateCompanionBuilder,
          (ReadRow, $$ReadsTableReferences),
          ReadRow,
          PrefetchHooks Function({
            bool bookId,
            bool readingSessionsRefs,
            bool pageMarksRefs,
          })
        > {
  $$ReadsTableTableManager(_$AppDatabase db, $ReadsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ReadsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ReadsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ReadsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> bookId = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<DateTime> startedAt = const Value.absent(),
                Value<DateTime?> finishedAt = const Value.absent(),
                Value<int> currentPage = const Value.absent(),
                Value<bool> yearOnly = const Value.absent(),
                Value<bool> startKnown = const Value.absent(),
                Value<double?> rating = const Value.absent(),
                Value<String?> medium = const Value.absent(),
              }) => ReadsCompanion(
                id: id,
                bookId: bookId,
                status: status,
                startedAt: startedAt,
                finishedAt: finishedAt,
                currentPage: currentPage,
                yearOnly: yearOnly,
                startKnown: startKnown,
                rating: rating,
                medium: medium,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int bookId,
                required String status,
                required DateTime startedAt,
                Value<DateTime?> finishedAt = const Value.absent(),
                Value<int> currentPage = const Value.absent(),
                Value<bool> yearOnly = const Value.absent(),
                Value<bool> startKnown = const Value.absent(),
                Value<double?> rating = const Value.absent(),
                Value<String?> medium = const Value.absent(),
              }) => ReadsCompanion.insert(
                id: id,
                bookId: bookId,
                status: status,
                startedAt: startedAt,
                finishedAt: finishedAt,
                currentPage: currentPage,
                yearOnly: yearOnly,
                startKnown: startKnown,
                rating: rating,
                medium: medium,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) =>
                    (e.readTable(table), $$ReadsTableReferences(db, table, e)),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                bookId = false,
                readingSessionsRefs = false,
                pageMarksRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (readingSessionsRefs) db.readingSessions,
                    if (pageMarksRefs) db.pageMarks,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (bookId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.bookId,
                                    referencedTable: $$ReadsTableReferences
                                        ._bookIdTable(db),
                                    referencedColumn: $$ReadsTableReferences
                                        ._bookIdTable(db)
                                        .id,
                                  )
                                  as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (readingSessionsRefs)
                        await $_getPrefetchedData<
                          ReadRow,
                          $ReadsTable,
                          SessionRow
                        >(
                          currentTable: table,
                          referencedTable: $$ReadsTableReferences
                              ._readingSessionsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ReadsTableReferences(
                                db,
                                table,
                                p0,
                              ).readingSessionsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.readId == item.id,
                              ),
                          typedResults: items,
                        ),
                      if (pageMarksRefs)
                        await $_getPrefetchedData<
                          ReadRow,
                          $ReadsTable,
                          PageMarkRow
                        >(
                          currentTable: table,
                          referencedTable: $$ReadsTableReferences
                              ._pageMarksRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ReadsTableReferences(
                                db,
                                table,
                                p0,
                              ).pageMarksRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.readId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$ReadsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ReadsTable,
      ReadRow,
      $$ReadsTableFilterComposer,
      $$ReadsTableOrderingComposer,
      $$ReadsTableAnnotationComposer,
      $$ReadsTableCreateCompanionBuilder,
      $$ReadsTableUpdateCompanionBuilder,
      (ReadRow, $$ReadsTableReferences),
      ReadRow,
      PrefetchHooks Function({
        bool bookId,
        bool readingSessionsRefs,
        bool pageMarksRefs,
      })
    >;
typedef $$ReadingSessionsTableCreateCompanionBuilder =
    ReadingSessionsCompanion Function({
      Value<int> id,
      required int readId,
      required int bookId,
      required DateTime startedAt,
      required int seconds,
      Value<int> startPage,
      Value<int> endPage,
      Value<int?> percent,
      Value<String?> comment,
      Value<int?> mood,
      Value<String?> quote,
    });
typedef $$ReadingSessionsTableUpdateCompanionBuilder =
    ReadingSessionsCompanion Function({
      Value<int> id,
      Value<int> readId,
      Value<int> bookId,
      Value<DateTime> startedAt,
      Value<int> seconds,
      Value<int> startPage,
      Value<int> endPage,
      Value<int?> percent,
      Value<String?> comment,
      Value<int?> mood,
      Value<String?> quote,
    });

final class $$ReadingSessionsTableReferences
    extends BaseReferences<_$AppDatabase, $ReadingSessionsTable, SessionRow> {
  $$ReadingSessionsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $ReadsTable _readIdTable(_$AppDatabase db) => db.reads.createAlias(
    $_aliasNameGenerator(db.readingSessions.readId, db.reads.id),
  );

  $$ReadsTableProcessedTableManager get readId {
    final $_column = $_itemColumn<int>('read_id')!;

    final manager = $$ReadsTableTableManager(
      $_db,
      $_db.reads,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_readIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $BooksTable _bookIdTable(_$AppDatabase db) => db.books.createAlias(
    $_aliasNameGenerator(db.readingSessions.bookId, db.books.id),
  );

  $$BooksTableProcessedTableManager get bookId {
    final $_column = $_itemColumn<int>('book_id')!;

    final manager = $$BooksTableTableManager(
      $_db,
      $_db.books,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_bookIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$ReadingSessionsTableFilterComposer
    extends Composer<_$AppDatabase, $ReadingSessionsTable> {
  $$ReadingSessionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get seconds => $composableBuilder(
    column: $table.seconds,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get startPage => $composableBuilder(
    column: $table.startPage,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get endPage => $composableBuilder(
    column: $table.endPage,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get percent => $composableBuilder(
    column: $table.percent,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get comment => $composableBuilder(
    column: $table.comment,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get mood => $composableBuilder(
    column: $table.mood,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get quote => $composableBuilder(
    column: $table.quote,
    builder: (column) => ColumnFilters(column),
  );

  $$ReadsTableFilterComposer get readId {
    final $$ReadsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.readId,
      referencedTable: $db.reads,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ReadsTableFilterComposer(
            $db: $db,
            $table: $db.reads,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$BooksTableFilterComposer get bookId {
    final $$BooksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookId,
      referencedTable: $db.books,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BooksTableFilterComposer(
            $db: $db,
            $table: $db.books,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ReadingSessionsTableOrderingComposer
    extends Composer<_$AppDatabase, $ReadingSessionsTable> {
  $$ReadingSessionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get seconds => $composableBuilder(
    column: $table.seconds,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get startPage => $composableBuilder(
    column: $table.startPage,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get endPage => $composableBuilder(
    column: $table.endPage,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get percent => $composableBuilder(
    column: $table.percent,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get comment => $composableBuilder(
    column: $table.comment,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get mood => $composableBuilder(
    column: $table.mood,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get quote => $composableBuilder(
    column: $table.quote,
    builder: (column) => ColumnOrderings(column),
  );

  $$ReadsTableOrderingComposer get readId {
    final $$ReadsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.readId,
      referencedTable: $db.reads,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ReadsTableOrderingComposer(
            $db: $db,
            $table: $db.reads,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$BooksTableOrderingComposer get bookId {
    final $$BooksTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookId,
      referencedTable: $db.books,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BooksTableOrderingComposer(
            $db: $db,
            $table: $db.books,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ReadingSessionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ReadingSessionsTable> {
  $$ReadingSessionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<int> get seconds =>
      $composableBuilder(column: $table.seconds, builder: (column) => column);

  GeneratedColumn<int> get startPage =>
      $composableBuilder(column: $table.startPage, builder: (column) => column);

  GeneratedColumn<int> get endPage =>
      $composableBuilder(column: $table.endPage, builder: (column) => column);

  GeneratedColumn<int> get percent =>
      $composableBuilder(column: $table.percent, builder: (column) => column);

  GeneratedColumn<String> get comment =>
      $composableBuilder(column: $table.comment, builder: (column) => column);

  GeneratedColumn<int> get mood =>
      $composableBuilder(column: $table.mood, builder: (column) => column);

  GeneratedColumn<String> get quote =>
      $composableBuilder(column: $table.quote, builder: (column) => column);

  $$ReadsTableAnnotationComposer get readId {
    final $$ReadsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.readId,
      referencedTable: $db.reads,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ReadsTableAnnotationComposer(
            $db: $db,
            $table: $db.reads,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$BooksTableAnnotationComposer get bookId {
    final $$BooksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookId,
      referencedTable: $db.books,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BooksTableAnnotationComposer(
            $db: $db,
            $table: $db.books,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ReadingSessionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ReadingSessionsTable,
          SessionRow,
          $$ReadingSessionsTableFilterComposer,
          $$ReadingSessionsTableOrderingComposer,
          $$ReadingSessionsTableAnnotationComposer,
          $$ReadingSessionsTableCreateCompanionBuilder,
          $$ReadingSessionsTableUpdateCompanionBuilder,
          (SessionRow, $$ReadingSessionsTableReferences),
          SessionRow,
          PrefetchHooks Function({bool readId, bool bookId})
        > {
  $$ReadingSessionsTableTableManager(
    _$AppDatabase db,
    $ReadingSessionsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ReadingSessionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ReadingSessionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ReadingSessionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> readId = const Value.absent(),
                Value<int> bookId = const Value.absent(),
                Value<DateTime> startedAt = const Value.absent(),
                Value<int> seconds = const Value.absent(),
                Value<int> startPage = const Value.absent(),
                Value<int> endPage = const Value.absent(),
                Value<int?> percent = const Value.absent(),
                Value<String?> comment = const Value.absent(),
                Value<int?> mood = const Value.absent(),
                Value<String?> quote = const Value.absent(),
              }) => ReadingSessionsCompanion(
                id: id,
                readId: readId,
                bookId: bookId,
                startedAt: startedAt,
                seconds: seconds,
                startPage: startPage,
                endPage: endPage,
                percent: percent,
                comment: comment,
                mood: mood,
                quote: quote,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int readId,
                required int bookId,
                required DateTime startedAt,
                required int seconds,
                Value<int> startPage = const Value.absent(),
                Value<int> endPage = const Value.absent(),
                Value<int?> percent = const Value.absent(),
                Value<String?> comment = const Value.absent(),
                Value<int?> mood = const Value.absent(),
                Value<String?> quote = const Value.absent(),
              }) => ReadingSessionsCompanion.insert(
                id: id,
                readId: readId,
                bookId: bookId,
                startedAt: startedAt,
                seconds: seconds,
                startPage: startPage,
                endPage: endPage,
                percent: percent,
                comment: comment,
                mood: mood,
                quote: quote,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$ReadingSessionsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({readId = false, bookId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (readId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.readId,
                                referencedTable:
                                    $$ReadingSessionsTableReferences
                                        ._readIdTable(db),
                                referencedColumn:
                                    $$ReadingSessionsTableReferences
                                        ._readIdTable(db)
                                        .id,
                              )
                              as T;
                    }
                    if (bookId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.bookId,
                                referencedTable:
                                    $$ReadingSessionsTableReferences
                                        ._bookIdTable(db),
                                referencedColumn:
                                    $$ReadingSessionsTableReferences
                                        ._bookIdTable(db)
                                        .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$ReadingSessionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ReadingSessionsTable,
      SessionRow,
      $$ReadingSessionsTableFilterComposer,
      $$ReadingSessionsTableOrderingComposer,
      $$ReadingSessionsTableAnnotationComposer,
      $$ReadingSessionsTableCreateCompanionBuilder,
      $$ReadingSessionsTableUpdateCompanionBuilder,
      (SessionRow, $$ReadingSessionsTableReferences),
      SessionRow,
      PrefetchHooks Function({bool readId, bool bookId})
    >;
typedef $$PageMarksTableCreateCompanionBuilder =
    PageMarksCompanion Function({
      Value<int> id,
      Value<int?> readId,
      required int bookId,
      required DateTime at,
      required int fromPage,
      required int toPage,
      Value<bool> undated,
      Value<int?> percent,
      Value<String?> comment,
      Value<int?> mood,
      Value<String?> quote,
    });
typedef $$PageMarksTableUpdateCompanionBuilder =
    PageMarksCompanion Function({
      Value<int> id,
      Value<int?> readId,
      Value<int> bookId,
      Value<DateTime> at,
      Value<int> fromPage,
      Value<int> toPage,
      Value<bool> undated,
      Value<int?> percent,
      Value<String?> comment,
      Value<int?> mood,
      Value<String?> quote,
    });

final class $$PageMarksTableReferences
    extends BaseReferences<_$AppDatabase, $PageMarksTable, PageMarkRow> {
  $$PageMarksTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $ReadsTable _readIdTable(_$AppDatabase db) => db.reads.createAlias(
    $_aliasNameGenerator(db.pageMarks.readId, db.reads.id),
  );

  $$ReadsTableProcessedTableManager? get readId {
    final $_column = $_itemColumn<int>('read_id');
    if ($_column == null) return null;
    final manager = $$ReadsTableTableManager(
      $_db,
      $_db.reads,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_readIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $BooksTable _bookIdTable(_$AppDatabase db) => db.books.createAlias(
    $_aliasNameGenerator(db.pageMarks.bookId, db.books.id),
  );

  $$BooksTableProcessedTableManager get bookId {
    final $_column = $_itemColumn<int>('book_id')!;

    final manager = $$BooksTableTableManager(
      $_db,
      $_db.books,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_bookIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$PageMarksTableFilterComposer
    extends Composer<_$AppDatabase, $PageMarksTable> {
  $$PageMarksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get at => $composableBuilder(
    column: $table.at,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get fromPage => $composableBuilder(
    column: $table.fromPage,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get toPage => $composableBuilder(
    column: $table.toPage,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get undated => $composableBuilder(
    column: $table.undated,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get percent => $composableBuilder(
    column: $table.percent,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get comment => $composableBuilder(
    column: $table.comment,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get mood => $composableBuilder(
    column: $table.mood,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get quote => $composableBuilder(
    column: $table.quote,
    builder: (column) => ColumnFilters(column),
  );

  $$ReadsTableFilterComposer get readId {
    final $$ReadsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.readId,
      referencedTable: $db.reads,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ReadsTableFilterComposer(
            $db: $db,
            $table: $db.reads,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$BooksTableFilterComposer get bookId {
    final $$BooksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookId,
      referencedTable: $db.books,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BooksTableFilterComposer(
            $db: $db,
            $table: $db.books,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PageMarksTableOrderingComposer
    extends Composer<_$AppDatabase, $PageMarksTable> {
  $$PageMarksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get at => $composableBuilder(
    column: $table.at,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get fromPage => $composableBuilder(
    column: $table.fromPage,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get toPage => $composableBuilder(
    column: $table.toPage,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get undated => $composableBuilder(
    column: $table.undated,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get percent => $composableBuilder(
    column: $table.percent,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get comment => $composableBuilder(
    column: $table.comment,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get mood => $composableBuilder(
    column: $table.mood,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get quote => $composableBuilder(
    column: $table.quote,
    builder: (column) => ColumnOrderings(column),
  );

  $$ReadsTableOrderingComposer get readId {
    final $$ReadsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.readId,
      referencedTable: $db.reads,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ReadsTableOrderingComposer(
            $db: $db,
            $table: $db.reads,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$BooksTableOrderingComposer get bookId {
    final $$BooksTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookId,
      referencedTable: $db.books,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BooksTableOrderingComposer(
            $db: $db,
            $table: $db.books,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PageMarksTableAnnotationComposer
    extends Composer<_$AppDatabase, $PageMarksTable> {
  $$PageMarksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get at =>
      $composableBuilder(column: $table.at, builder: (column) => column);

  GeneratedColumn<int> get fromPage =>
      $composableBuilder(column: $table.fromPage, builder: (column) => column);

  GeneratedColumn<int> get toPage =>
      $composableBuilder(column: $table.toPage, builder: (column) => column);

  GeneratedColumn<bool> get undated =>
      $composableBuilder(column: $table.undated, builder: (column) => column);

  GeneratedColumn<int> get percent =>
      $composableBuilder(column: $table.percent, builder: (column) => column);

  GeneratedColumn<String> get comment =>
      $composableBuilder(column: $table.comment, builder: (column) => column);

  GeneratedColumn<int> get mood =>
      $composableBuilder(column: $table.mood, builder: (column) => column);

  GeneratedColumn<String> get quote =>
      $composableBuilder(column: $table.quote, builder: (column) => column);

  $$ReadsTableAnnotationComposer get readId {
    final $$ReadsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.readId,
      referencedTable: $db.reads,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ReadsTableAnnotationComposer(
            $db: $db,
            $table: $db.reads,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$BooksTableAnnotationComposer get bookId {
    final $$BooksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookId,
      referencedTable: $db.books,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BooksTableAnnotationComposer(
            $db: $db,
            $table: $db.books,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$PageMarksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PageMarksTable,
          PageMarkRow,
          $$PageMarksTableFilterComposer,
          $$PageMarksTableOrderingComposer,
          $$PageMarksTableAnnotationComposer,
          $$PageMarksTableCreateCompanionBuilder,
          $$PageMarksTableUpdateCompanionBuilder,
          (PageMarkRow, $$PageMarksTableReferences),
          PageMarkRow,
          PrefetchHooks Function({bool readId, bool bookId})
        > {
  $$PageMarksTableTableManager(_$AppDatabase db, $PageMarksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PageMarksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PageMarksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PageMarksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int?> readId = const Value.absent(),
                Value<int> bookId = const Value.absent(),
                Value<DateTime> at = const Value.absent(),
                Value<int> fromPage = const Value.absent(),
                Value<int> toPage = const Value.absent(),
                Value<bool> undated = const Value.absent(),
                Value<int?> percent = const Value.absent(),
                Value<String?> comment = const Value.absent(),
                Value<int?> mood = const Value.absent(),
                Value<String?> quote = const Value.absent(),
              }) => PageMarksCompanion(
                id: id,
                readId: readId,
                bookId: bookId,
                at: at,
                fromPage: fromPage,
                toPage: toPage,
                undated: undated,
                percent: percent,
                comment: comment,
                mood: mood,
                quote: quote,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int?> readId = const Value.absent(),
                required int bookId,
                required DateTime at,
                required int fromPage,
                required int toPage,
                Value<bool> undated = const Value.absent(),
                Value<int?> percent = const Value.absent(),
                Value<String?> comment = const Value.absent(),
                Value<int?> mood = const Value.absent(),
                Value<String?> quote = const Value.absent(),
              }) => PageMarksCompanion.insert(
                id: id,
                readId: readId,
                bookId: bookId,
                at: at,
                fromPage: fromPage,
                toPage: toPage,
                undated: undated,
                percent: percent,
                comment: comment,
                mood: mood,
                quote: quote,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$PageMarksTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({readId = false, bookId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (readId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.readId,
                                referencedTable: $$PageMarksTableReferences
                                    ._readIdTable(db),
                                referencedColumn: $$PageMarksTableReferences
                                    ._readIdTable(db)
                                    .id,
                              )
                              as T;
                    }
                    if (bookId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.bookId,
                                referencedTable: $$PageMarksTableReferences
                                    ._bookIdTable(db),
                                referencedColumn: $$PageMarksTableReferences
                                    ._bookIdTable(db)
                                    .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$PageMarksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PageMarksTable,
      PageMarkRow,
      $$PageMarksTableFilterComposer,
      $$PageMarksTableOrderingComposer,
      $$PageMarksTableAnnotationComposer,
      $$PageMarksTableCreateCompanionBuilder,
      $$PageMarksTableUpdateCompanionBuilder,
      (PageMarkRow, $$PageMarksTableReferences),
      PageMarkRow,
      PrefetchHooks Function({bool readId, bool bookId})
    >;
typedef $$LoansTableCreateCompanionBuilder =
    LoansCompanion Function({
      Value<int> id,
      required int bookId,
      required String person,
      required DateTime lentAt,
      Value<DateTime?> dueAt,
      Value<DateTime?> returnedAt,
    });
typedef $$LoansTableUpdateCompanionBuilder =
    LoansCompanion Function({
      Value<int> id,
      Value<int> bookId,
      Value<String> person,
      Value<DateTime> lentAt,
      Value<DateTime?> dueAt,
      Value<DateTime?> returnedAt,
    });

final class $$LoansTableReferences
    extends BaseReferences<_$AppDatabase, $LoansTable, LoanRow> {
  $$LoansTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $BooksTable _bookIdTable(_$AppDatabase db) =>
      db.books.createAlias($_aliasNameGenerator(db.loans.bookId, db.books.id));

  $$BooksTableProcessedTableManager get bookId {
    final $_column = $_itemColumn<int>('book_id')!;

    final manager = $$BooksTableTableManager(
      $_db,
      $_db.books,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_bookIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$LoansTableFilterComposer extends Composer<_$AppDatabase, $LoansTable> {
  $$LoansTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get person => $composableBuilder(
    column: $table.person,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get lentAt => $composableBuilder(
    column: $table.lentAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get dueAt => $composableBuilder(
    column: $table.dueAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get returnedAt => $composableBuilder(
    column: $table.returnedAt,
    builder: (column) => ColumnFilters(column),
  );

  $$BooksTableFilterComposer get bookId {
    final $$BooksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookId,
      referencedTable: $db.books,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BooksTableFilterComposer(
            $db: $db,
            $table: $db.books,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$LoansTableOrderingComposer
    extends Composer<_$AppDatabase, $LoansTable> {
  $$LoansTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get person => $composableBuilder(
    column: $table.person,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get lentAt => $composableBuilder(
    column: $table.lentAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get dueAt => $composableBuilder(
    column: $table.dueAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get returnedAt => $composableBuilder(
    column: $table.returnedAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$BooksTableOrderingComposer get bookId {
    final $$BooksTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookId,
      referencedTable: $db.books,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BooksTableOrderingComposer(
            $db: $db,
            $table: $db.books,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$LoansTableAnnotationComposer
    extends Composer<_$AppDatabase, $LoansTable> {
  $$LoansTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get person =>
      $composableBuilder(column: $table.person, builder: (column) => column);

  GeneratedColumn<DateTime> get lentAt =>
      $composableBuilder(column: $table.lentAt, builder: (column) => column);

  GeneratedColumn<DateTime> get dueAt =>
      $composableBuilder(column: $table.dueAt, builder: (column) => column);

  GeneratedColumn<DateTime> get returnedAt => $composableBuilder(
    column: $table.returnedAt,
    builder: (column) => column,
  );

  $$BooksTableAnnotationComposer get bookId {
    final $$BooksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookId,
      referencedTable: $db.books,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BooksTableAnnotationComposer(
            $db: $db,
            $table: $db.books,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$LoansTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LoansTable,
          LoanRow,
          $$LoansTableFilterComposer,
          $$LoansTableOrderingComposer,
          $$LoansTableAnnotationComposer,
          $$LoansTableCreateCompanionBuilder,
          $$LoansTableUpdateCompanionBuilder,
          (LoanRow, $$LoansTableReferences),
          LoanRow,
          PrefetchHooks Function({bool bookId})
        > {
  $$LoansTableTableManager(_$AppDatabase db, $LoansTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LoansTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LoansTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LoansTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> bookId = const Value.absent(),
                Value<String> person = const Value.absent(),
                Value<DateTime> lentAt = const Value.absent(),
                Value<DateTime?> dueAt = const Value.absent(),
                Value<DateTime?> returnedAt = const Value.absent(),
              }) => LoansCompanion(
                id: id,
                bookId: bookId,
                person: person,
                lentAt: lentAt,
                dueAt: dueAt,
                returnedAt: returnedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int bookId,
                required String person,
                required DateTime lentAt,
                Value<DateTime?> dueAt = const Value.absent(),
                Value<DateTime?> returnedAt = const Value.absent(),
              }) => LoansCompanion.insert(
                id: id,
                bookId: bookId,
                person: person,
                lentAt: lentAt,
                dueAt: dueAt,
                returnedAt: returnedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) =>
                    (e.readTable(table), $$LoansTableReferences(db, table, e)),
              )
              .toList(),
          prefetchHooksCallback: ({bookId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (bookId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.bookId,
                                referencedTable: $$LoansTableReferences
                                    ._bookIdTable(db),
                                referencedColumn: $$LoansTableReferences
                                    ._bookIdTable(db)
                                    .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$LoansTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LoansTable,
      LoanRow,
      $$LoansTableFilterComposer,
      $$LoansTableOrderingComposer,
      $$LoansTableAnnotationComposer,
      $$LoansTableCreateCompanionBuilder,
      $$LoansTableUpdateCompanionBuilder,
      (LoanRow, $$LoansTableReferences),
      LoanRow,
      PrefetchHooks Function({bool bookId})
    >;
typedef $$NotesTableCreateCompanionBuilder =
    NotesCompanion Function({
      Value<int> id,
      required int bookId,
      Value<String> kind,
      required String body,
      Value<int?> page,
      Value<bool> liked,
      required DateTime createdAt,
      Value<int> reviewLevel,
      Value<DateTime?> reviewedAt,
      Value<DateTime?> nextReviewAt,
    });
typedef $$NotesTableUpdateCompanionBuilder =
    NotesCompanion Function({
      Value<int> id,
      Value<int> bookId,
      Value<String> kind,
      Value<String> body,
      Value<int?> page,
      Value<bool> liked,
      Value<DateTime> createdAt,
      Value<int> reviewLevel,
      Value<DateTime?> reviewedAt,
      Value<DateTime?> nextReviewAt,
    });

final class $$NotesTableReferences
    extends BaseReferences<_$AppDatabase, $NotesTable, NoteRow> {
  $$NotesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $BooksTable _bookIdTable(_$AppDatabase db) =>
      db.books.createAlias($_aliasNameGenerator(db.notes.bookId, db.books.id));

  $$BooksTableProcessedTableManager get bookId {
    final $_column = $_itemColumn<int>('book_id')!;

    final manager = $$BooksTableTableManager(
      $_db,
      $_db.books,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_bookIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$NotesTableFilterComposer extends Composer<_$AppDatabase, $NotesTable> {
  $$NotesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get page => $composableBuilder(
    column: $table.page,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get liked => $composableBuilder(
    column: $table.liked,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get reviewLevel => $composableBuilder(
    column: $table.reviewLevel,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get reviewedAt => $composableBuilder(
    column: $table.reviewedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get nextReviewAt => $composableBuilder(
    column: $table.nextReviewAt,
    builder: (column) => ColumnFilters(column),
  );

  $$BooksTableFilterComposer get bookId {
    final $$BooksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookId,
      referencedTable: $db.books,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BooksTableFilterComposer(
            $db: $db,
            $table: $db.books,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$NotesTableOrderingComposer
    extends Composer<_$AppDatabase, $NotesTable> {
  $$NotesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get body => $composableBuilder(
    column: $table.body,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get page => $composableBuilder(
    column: $table.page,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get liked => $composableBuilder(
    column: $table.liked,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get reviewLevel => $composableBuilder(
    column: $table.reviewLevel,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get reviewedAt => $composableBuilder(
    column: $table.reviewedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get nextReviewAt => $composableBuilder(
    column: $table.nextReviewAt,
    builder: (column) => ColumnOrderings(column),
  );

  $$BooksTableOrderingComposer get bookId {
    final $$BooksTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookId,
      referencedTable: $db.books,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BooksTableOrderingComposer(
            $db: $db,
            $table: $db.books,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$NotesTableAnnotationComposer
    extends Composer<_$AppDatabase, $NotesTable> {
  $$NotesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get body =>
      $composableBuilder(column: $table.body, builder: (column) => column);

  GeneratedColumn<int> get page =>
      $composableBuilder(column: $table.page, builder: (column) => column);

  GeneratedColumn<bool> get liked =>
      $composableBuilder(column: $table.liked, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<int> get reviewLevel => $composableBuilder(
    column: $table.reviewLevel,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get reviewedAt => $composableBuilder(
    column: $table.reviewedAt,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get nextReviewAt => $composableBuilder(
    column: $table.nextReviewAt,
    builder: (column) => column,
  );

  $$BooksTableAnnotationComposer get bookId {
    final $$BooksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookId,
      referencedTable: $db.books,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BooksTableAnnotationComposer(
            $db: $db,
            $table: $db.books,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$NotesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $NotesTable,
          NoteRow,
          $$NotesTableFilterComposer,
          $$NotesTableOrderingComposer,
          $$NotesTableAnnotationComposer,
          $$NotesTableCreateCompanionBuilder,
          $$NotesTableUpdateCompanionBuilder,
          (NoteRow, $$NotesTableReferences),
          NoteRow,
          PrefetchHooks Function({bool bookId})
        > {
  $$NotesTableTableManager(_$AppDatabase db, $NotesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$NotesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$NotesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$NotesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> bookId = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> body = const Value.absent(),
                Value<int?> page = const Value.absent(),
                Value<bool> liked = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<int> reviewLevel = const Value.absent(),
                Value<DateTime?> reviewedAt = const Value.absent(),
                Value<DateTime?> nextReviewAt = const Value.absent(),
              }) => NotesCompanion(
                id: id,
                bookId: bookId,
                kind: kind,
                body: body,
                page: page,
                liked: liked,
                createdAt: createdAt,
                reviewLevel: reviewLevel,
                reviewedAt: reviewedAt,
                nextReviewAt: nextReviewAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int bookId,
                Value<String> kind = const Value.absent(),
                required String body,
                Value<int?> page = const Value.absent(),
                Value<bool> liked = const Value.absent(),
                required DateTime createdAt,
                Value<int> reviewLevel = const Value.absent(),
                Value<DateTime?> reviewedAt = const Value.absent(),
                Value<DateTime?> nextReviewAt = const Value.absent(),
              }) => NotesCompanion.insert(
                id: id,
                bookId: bookId,
                kind: kind,
                body: body,
                page: page,
                liked: liked,
                createdAt: createdAt,
                reviewLevel: reviewLevel,
                reviewedAt: reviewedAt,
                nextReviewAt: nextReviewAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) =>
                    (e.readTable(table), $$NotesTableReferences(db, table, e)),
              )
              .toList(),
          prefetchHooksCallback: ({bookId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (bookId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.bookId,
                                referencedTable: $$NotesTableReferences
                                    ._bookIdTable(db),
                                referencedColumn: $$NotesTableReferences
                                    ._bookIdTable(db)
                                    .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$NotesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $NotesTable,
      NoteRow,
      $$NotesTableFilterComposer,
      $$NotesTableOrderingComposer,
      $$NotesTableAnnotationComposer,
      $$NotesTableCreateCompanionBuilder,
      $$NotesTableUpdateCompanionBuilder,
      (NoteRow, $$NotesTableReferences),
      NoteRow,
      PrefetchHooks Function({bool bookId})
    >;
typedef $$SkoobEntriesTableCreateCompanionBuilder =
    SkoobEntriesCompanion Function({
      Value<int> id,
      required int bookId,
      required String fileHash,
      required DateTime importedAt,
      Value<int> position,
      Value<String?> day,
      Value<String?> time,
      Value<String?> whenText,
      Value<int?> page,
      Value<int?> pages,
      Value<double?> percent,
      Value<String?> status,
      Value<String?> reaction,
      Value<String?> comment,
      Value<bool> partial,
      Value<String?> note,
    });
typedef $$SkoobEntriesTableUpdateCompanionBuilder =
    SkoobEntriesCompanion Function({
      Value<int> id,
      Value<int> bookId,
      Value<String> fileHash,
      Value<DateTime> importedAt,
      Value<int> position,
      Value<String?> day,
      Value<String?> time,
      Value<String?> whenText,
      Value<int?> page,
      Value<int?> pages,
      Value<double?> percent,
      Value<String?> status,
      Value<String?> reaction,
      Value<String?> comment,
      Value<bool> partial,
      Value<String?> note,
    });

final class $$SkoobEntriesTableReferences
    extends BaseReferences<_$AppDatabase, $SkoobEntriesTable, SkoobRow> {
  $$SkoobEntriesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $BooksTable _bookIdTable(_$AppDatabase db) => db.books.createAlias(
    $_aliasNameGenerator(db.skoobEntries.bookId, db.books.id),
  );

  $$BooksTableProcessedTableManager get bookId {
    final $_column = $_itemColumn<int>('book_id')!;

    final manager = $$BooksTableTableManager(
      $_db,
      $_db.books,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_bookIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$SkoobEntriesTableFilterComposer
    extends Composer<_$AppDatabase, $SkoobEntriesTable> {
  $$SkoobEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fileHash => $composableBuilder(
    column: $table.fileHash,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get importedAt => $composableBuilder(
    column: $table.importedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get time => $composableBuilder(
    column: $table.time,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get whenText => $composableBuilder(
    column: $table.whenText,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get page => $composableBuilder(
    column: $table.page,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get pages => $composableBuilder(
    column: $table.pages,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get percent => $composableBuilder(
    column: $table.percent,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get reaction => $composableBuilder(
    column: $table.reaction,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get comment => $composableBuilder(
    column: $table.comment,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get partial => $composableBuilder(
    column: $table.partial,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnFilters(column),
  );

  $$BooksTableFilterComposer get bookId {
    final $$BooksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookId,
      referencedTable: $db.books,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BooksTableFilterComposer(
            $db: $db,
            $table: $db.books,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SkoobEntriesTableOrderingComposer
    extends Composer<_$AppDatabase, $SkoobEntriesTable> {
  $$SkoobEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fileHash => $composableBuilder(
    column: $table.fileHash,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get importedAt => $composableBuilder(
    column: $table.importedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get time => $composableBuilder(
    column: $table.time,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get whenText => $composableBuilder(
    column: $table.whenText,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get page => $composableBuilder(
    column: $table.page,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get pages => $composableBuilder(
    column: $table.pages,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get percent => $composableBuilder(
    column: $table.percent,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get reaction => $composableBuilder(
    column: $table.reaction,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get comment => $composableBuilder(
    column: $table.comment,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get partial => $composableBuilder(
    column: $table.partial,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get note => $composableBuilder(
    column: $table.note,
    builder: (column) => ColumnOrderings(column),
  );

  $$BooksTableOrderingComposer get bookId {
    final $$BooksTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookId,
      referencedTable: $db.books,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BooksTableOrderingComposer(
            $db: $db,
            $table: $db.books,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SkoobEntriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $SkoobEntriesTable> {
  $$SkoobEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get fileHash =>
      $composableBuilder(column: $table.fileHash, builder: (column) => column);

  GeneratedColumn<DateTime> get importedAt => $composableBuilder(
    column: $table.importedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<String> get day =>
      $composableBuilder(column: $table.day, builder: (column) => column);

  GeneratedColumn<String> get time =>
      $composableBuilder(column: $table.time, builder: (column) => column);

  GeneratedColumn<String> get whenText =>
      $composableBuilder(column: $table.whenText, builder: (column) => column);

  GeneratedColumn<int> get page =>
      $composableBuilder(column: $table.page, builder: (column) => column);

  GeneratedColumn<int> get pages =>
      $composableBuilder(column: $table.pages, builder: (column) => column);

  GeneratedColumn<double> get percent =>
      $composableBuilder(column: $table.percent, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get reaction =>
      $composableBuilder(column: $table.reaction, builder: (column) => column);

  GeneratedColumn<String> get comment =>
      $composableBuilder(column: $table.comment, builder: (column) => column);

  GeneratedColumn<bool> get partial =>
      $composableBuilder(column: $table.partial, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  $$BooksTableAnnotationComposer get bookId {
    final $$BooksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookId,
      referencedTable: $db.books,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BooksTableAnnotationComposer(
            $db: $db,
            $table: $db.books,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$SkoobEntriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SkoobEntriesTable,
          SkoobRow,
          $$SkoobEntriesTableFilterComposer,
          $$SkoobEntriesTableOrderingComposer,
          $$SkoobEntriesTableAnnotationComposer,
          $$SkoobEntriesTableCreateCompanionBuilder,
          $$SkoobEntriesTableUpdateCompanionBuilder,
          (SkoobRow, $$SkoobEntriesTableReferences),
          SkoobRow,
          PrefetchHooks Function({bool bookId})
        > {
  $$SkoobEntriesTableTableManager(_$AppDatabase db, $SkoobEntriesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SkoobEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SkoobEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SkoobEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> bookId = const Value.absent(),
                Value<String> fileHash = const Value.absent(),
                Value<DateTime> importedAt = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<String?> day = const Value.absent(),
                Value<String?> time = const Value.absent(),
                Value<String?> whenText = const Value.absent(),
                Value<int?> page = const Value.absent(),
                Value<int?> pages = const Value.absent(),
                Value<double?> percent = const Value.absent(),
                Value<String?> status = const Value.absent(),
                Value<String?> reaction = const Value.absent(),
                Value<String?> comment = const Value.absent(),
                Value<bool> partial = const Value.absent(),
                Value<String?> note = const Value.absent(),
              }) => SkoobEntriesCompanion(
                id: id,
                bookId: bookId,
                fileHash: fileHash,
                importedAt: importedAt,
                position: position,
                day: day,
                time: time,
                whenText: whenText,
                page: page,
                pages: pages,
                percent: percent,
                status: status,
                reaction: reaction,
                comment: comment,
                partial: partial,
                note: note,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int bookId,
                required String fileHash,
                required DateTime importedAt,
                Value<int> position = const Value.absent(),
                Value<String?> day = const Value.absent(),
                Value<String?> time = const Value.absent(),
                Value<String?> whenText = const Value.absent(),
                Value<int?> page = const Value.absent(),
                Value<int?> pages = const Value.absent(),
                Value<double?> percent = const Value.absent(),
                Value<String?> status = const Value.absent(),
                Value<String?> reaction = const Value.absent(),
                Value<String?> comment = const Value.absent(),
                Value<bool> partial = const Value.absent(),
                Value<String?> note = const Value.absent(),
              }) => SkoobEntriesCompanion.insert(
                id: id,
                bookId: bookId,
                fileHash: fileHash,
                importedAt: importedAt,
                position: position,
                day: day,
                time: time,
                whenText: whenText,
                page: page,
                pages: pages,
                percent: percent,
                status: status,
                reaction: reaction,
                comment: comment,
                partial: partial,
                note: note,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$SkoobEntriesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({bookId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (bookId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.bookId,
                                referencedTable: $$SkoobEntriesTableReferences
                                    ._bookIdTable(db),
                                referencedColumn: $$SkoobEntriesTableReferences
                                    ._bookIdTable(db)
                                    .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$SkoobEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SkoobEntriesTable,
      SkoobRow,
      $$SkoobEntriesTableFilterComposer,
      $$SkoobEntriesTableOrderingComposer,
      $$SkoobEntriesTableAnnotationComposer,
      $$SkoobEntriesTableCreateCompanionBuilder,
      $$SkoobEntriesTableUpdateCompanionBuilder,
      (SkoobRow, $$SkoobEntriesTableReferences),
      SkoobRow,
      PrefetchHooks Function({bool bookId})
    >;
typedef $$TagsTableCreateCompanionBuilder =
    TagsCompanion Function({
      Value<int> id,
      required String name,
      Value<String?> code,
      Value<int?> categoryId,
      Value<int?> broaderId,
      Value<String?> hint,
      Value<bool> hidden,
      Value<int> sortOrder,
    });
typedef $$TagsTableUpdateCompanionBuilder =
    TagsCompanion Function({
      Value<int> id,
      Value<String> name,
      Value<String?> code,
      Value<int?> categoryId,
      Value<int?> broaderId,
      Value<String?> hint,
      Value<bool> hidden,
      Value<int> sortOrder,
    });

final class $$TagsTableReferences
    extends BaseReferences<_$AppDatabase, $TagsTable, TagRow> {
  $$TagsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$BookTagsTable, List<BookTagRow>>
  _bookTagsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.bookTags,
    aliasName: $_aliasNameGenerator(db.tags.id, db.bookTags.tagId),
  );

  $$BookTagsTableProcessedTableManager get bookTagsRefs {
    final manager = $$BookTagsTableTableManager(
      $_db,
      $_db.bookTags,
    ).filter((f) => f.tagId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_bookTagsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$TagsTableFilterComposer extends Composer<_$AppDatabase, $TagsTable> {
  $$TagsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get categoryId => $composableBuilder(
    column: $table.categoryId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get broaderId => $composableBuilder(
    column: $table.broaderId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get hint => $composableBuilder(
    column: $table.hint,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get hidden => $composableBuilder(
    column: $table.hidden,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> bookTagsRefs(
    Expression<bool> Function($$BookTagsTableFilterComposer f) f,
  ) {
    final $$BookTagsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.bookTags,
      getReferencedColumn: (t) => t.tagId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BookTagsTableFilterComposer(
            $db: $db,
            $table: $db.bookTags,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$TagsTableOrderingComposer extends Composer<_$AppDatabase, $TagsTable> {
  $$TagsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get categoryId => $composableBuilder(
    column: $table.categoryId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get broaderId => $composableBuilder(
    column: $table.broaderId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get hint => $composableBuilder(
    column: $table.hint,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get hidden => $composableBuilder(
    column: $table.hidden,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TagsTableAnnotationComposer
    extends Composer<_$AppDatabase, $TagsTable> {
  $$TagsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get code =>
      $composableBuilder(column: $table.code, builder: (column) => column);

  GeneratedColumn<int> get categoryId => $composableBuilder(
    column: $table.categoryId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get broaderId =>
      $composableBuilder(column: $table.broaderId, builder: (column) => column);

  GeneratedColumn<String> get hint =>
      $composableBuilder(column: $table.hint, builder: (column) => column);

  GeneratedColumn<bool> get hidden =>
      $composableBuilder(column: $table.hidden, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  Expression<T> bookTagsRefs<T extends Object>(
    Expression<T> Function($$BookTagsTableAnnotationComposer a) f,
  ) {
    final $$BookTagsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.bookTags,
      getReferencedColumn: (t) => t.tagId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BookTagsTableAnnotationComposer(
            $db: $db,
            $table: $db.bookTags,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$TagsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TagsTable,
          TagRow,
          $$TagsTableFilterComposer,
          $$TagsTableOrderingComposer,
          $$TagsTableAnnotationComposer,
          $$TagsTableCreateCompanionBuilder,
          $$TagsTableUpdateCompanionBuilder,
          (TagRow, $$TagsTableReferences),
          TagRow,
          PrefetchHooks Function({bool bookTagsRefs})
        > {
  $$TagsTableTableManager(_$AppDatabase db, $TagsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TagsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TagsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TagsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> code = const Value.absent(),
                Value<int?> categoryId = const Value.absent(),
                Value<int?> broaderId = const Value.absent(),
                Value<String?> hint = const Value.absent(),
                Value<bool> hidden = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
              }) => TagsCompanion(
                id: id,
                name: name,
                code: code,
                categoryId: categoryId,
                broaderId: broaderId,
                hint: hint,
                hidden: hidden,
                sortOrder: sortOrder,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String name,
                Value<String?> code = const Value.absent(),
                Value<int?> categoryId = const Value.absent(),
                Value<int?> broaderId = const Value.absent(),
                Value<String?> hint = const Value.absent(),
                Value<bool> hidden = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
              }) => TagsCompanion.insert(
                id: id,
                name: name,
                code: code,
                categoryId: categoryId,
                broaderId: broaderId,
                hint: hint,
                hidden: hidden,
                sortOrder: sortOrder,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) =>
                    (e.readTable(table), $$TagsTableReferences(db, table, e)),
              )
              .toList(),
          prefetchHooksCallback: ({bookTagsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (bookTagsRefs) db.bookTags],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (bookTagsRefs)
                    await $_getPrefetchedData<TagRow, $TagsTable, BookTagRow>(
                      currentTable: table,
                      referencedTable: $$TagsTableReferences._bookTagsRefsTable(
                        db,
                      ),
                      managerFromTypedResult: (p0) =>
                          $$TagsTableReferences(db, table, p0).bookTagsRefs,
                      referencedItemsForCurrentItem: (item, referencedItems) =>
                          referencedItems.where((e) => e.tagId == item.id),
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$TagsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TagsTable,
      TagRow,
      $$TagsTableFilterComposer,
      $$TagsTableOrderingComposer,
      $$TagsTableAnnotationComposer,
      $$TagsTableCreateCompanionBuilder,
      $$TagsTableUpdateCompanionBuilder,
      (TagRow, $$TagsTableReferences),
      TagRow,
      PrefetchHooks Function({bool bookTagsRefs})
    >;
typedef $$TagCategoriesTableCreateCompanionBuilder =
    TagCategoriesCompanion Function({
      Value<int> id,
      Value<String?> code,
      required String name,
      Value<int?> parentId,
      Value<bool> hidden,
      Value<int> sortOrder,
    });
typedef $$TagCategoriesTableUpdateCompanionBuilder =
    TagCategoriesCompanion Function({
      Value<int> id,
      Value<String?> code,
      Value<String> name,
      Value<int?> parentId,
      Value<bool> hidden,
      Value<int> sortOrder,
    });

class $$TagCategoriesTableFilterComposer
    extends Composer<_$AppDatabase, $TagCategoriesTable> {
  $$TagCategoriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get parentId => $composableBuilder(
    column: $table.parentId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get hidden => $composableBuilder(
    column: $table.hidden,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TagCategoriesTableOrderingComposer
    extends Composer<_$AppDatabase, $TagCategoriesTable> {
  $$TagCategoriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get parentId => $composableBuilder(
    column: $table.parentId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get hidden => $composableBuilder(
    column: $table.hidden,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TagCategoriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $TagCategoriesTable> {
  $$TagCategoriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get code =>
      $composableBuilder(column: $table.code, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get parentId =>
      $composableBuilder(column: $table.parentId, builder: (column) => column);

  GeneratedColumn<bool> get hidden =>
      $composableBuilder(column: $table.hidden, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);
}

class $$TagCategoriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TagCategoriesTable,
          TagCategoryRow,
          $$TagCategoriesTableFilterComposer,
          $$TagCategoriesTableOrderingComposer,
          $$TagCategoriesTableAnnotationComposer,
          $$TagCategoriesTableCreateCompanionBuilder,
          $$TagCategoriesTableUpdateCompanionBuilder,
          (
            TagCategoryRow,
            BaseReferences<_$AppDatabase, $TagCategoriesTable, TagCategoryRow>,
          ),
          TagCategoryRow,
          PrefetchHooks Function()
        > {
  $$TagCategoriesTableTableManager(_$AppDatabase db, $TagCategoriesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TagCategoriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TagCategoriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TagCategoriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String?> code = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<int?> parentId = const Value.absent(),
                Value<bool> hidden = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
              }) => TagCategoriesCompanion(
                id: id,
                code: code,
                name: name,
                parentId: parentId,
                hidden: hidden,
                sortOrder: sortOrder,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String?> code = const Value.absent(),
                required String name,
                Value<int?> parentId = const Value.absent(),
                Value<bool> hidden = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
              }) => TagCategoriesCompanion.insert(
                id: id,
                code: code,
                name: name,
                parentId: parentId,
                hidden: hidden,
                sortOrder: sortOrder,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$TagCategoriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TagCategoriesTable,
      TagCategoryRow,
      $$TagCategoriesTableFilterComposer,
      $$TagCategoriesTableOrderingComposer,
      $$TagCategoriesTableAnnotationComposer,
      $$TagCategoriesTableCreateCompanionBuilder,
      $$TagCategoriesTableUpdateCompanionBuilder,
      (
        TagCategoryRow,
        BaseReferences<_$AppDatabase, $TagCategoriesTable, TagCategoryRow>,
      ),
      TagCategoryRow,
      PrefetchHooks Function()
    >;
typedef $$BookTagsTableCreateCompanionBuilder =
    BookTagsCompanion Function({
      required int bookId,
      required int tagId,
      Value<int> rowid,
    });
typedef $$BookTagsTableUpdateCompanionBuilder =
    BookTagsCompanion Function({
      Value<int> bookId,
      Value<int> tagId,
      Value<int> rowid,
    });

final class $$BookTagsTableReferences
    extends BaseReferences<_$AppDatabase, $BookTagsTable, BookTagRow> {
  $$BookTagsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $BooksTable _bookIdTable(_$AppDatabase db) => db.books.createAlias(
    $_aliasNameGenerator(db.bookTags.bookId, db.books.id),
  );

  $$BooksTableProcessedTableManager get bookId {
    final $_column = $_itemColumn<int>('book_id')!;

    final manager = $$BooksTableTableManager(
      $_db,
      $_db.books,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_bookIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $TagsTable _tagIdTable(_$AppDatabase db) =>
      db.tags.createAlias($_aliasNameGenerator(db.bookTags.tagId, db.tags.id));

  $$TagsTableProcessedTableManager get tagId {
    final $_column = $_itemColumn<int>('tag_id')!;

    final manager = $$TagsTableTableManager(
      $_db,
      $_db.tags,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_tagIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$BookTagsTableFilterComposer
    extends Composer<_$AppDatabase, $BookTagsTable> {
  $$BookTagsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  $$BooksTableFilterComposer get bookId {
    final $$BooksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookId,
      referencedTable: $db.books,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BooksTableFilterComposer(
            $db: $db,
            $table: $db.books,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$TagsTableFilterComposer get tagId {
    final $$TagsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.tagId,
      referencedTable: $db.tags,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TagsTableFilterComposer(
            $db: $db,
            $table: $db.tags,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$BookTagsTableOrderingComposer
    extends Composer<_$AppDatabase, $BookTagsTable> {
  $$BookTagsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  $$BooksTableOrderingComposer get bookId {
    final $$BooksTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookId,
      referencedTable: $db.books,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BooksTableOrderingComposer(
            $db: $db,
            $table: $db.books,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$TagsTableOrderingComposer get tagId {
    final $$TagsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.tagId,
      referencedTable: $db.tags,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TagsTableOrderingComposer(
            $db: $db,
            $table: $db.tags,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$BookTagsTableAnnotationComposer
    extends Composer<_$AppDatabase, $BookTagsTable> {
  $$BookTagsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  $$BooksTableAnnotationComposer get bookId {
    final $$BooksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookId,
      referencedTable: $db.books,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BooksTableAnnotationComposer(
            $db: $db,
            $table: $db.books,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$TagsTableAnnotationComposer get tagId {
    final $$TagsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.tagId,
      referencedTable: $db.tags,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TagsTableAnnotationComposer(
            $db: $db,
            $table: $db.tags,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$BookTagsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $BookTagsTable,
          BookTagRow,
          $$BookTagsTableFilterComposer,
          $$BookTagsTableOrderingComposer,
          $$BookTagsTableAnnotationComposer,
          $$BookTagsTableCreateCompanionBuilder,
          $$BookTagsTableUpdateCompanionBuilder,
          (BookTagRow, $$BookTagsTableReferences),
          BookTagRow,
          PrefetchHooks Function({bool bookId, bool tagId})
        > {
  $$BookTagsTableTableManager(_$AppDatabase db, $BookTagsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BookTagsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BookTagsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BookTagsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> bookId = const Value.absent(),
                Value<int> tagId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) =>
                  BookTagsCompanion(bookId: bookId, tagId: tagId, rowid: rowid),
          createCompanionCallback:
              ({
                required int bookId,
                required int tagId,
                Value<int> rowid = const Value.absent(),
              }) => BookTagsCompanion.insert(
                bookId: bookId,
                tagId: tagId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$BookTagsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({bookId = false, tagId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (bookId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.bookId,
                                referencedTable: $$BookTagsTableReferences
                                    ._bookIdTable(db),
                                referencedColumn: $$BookTagsTableReferences
                                    ._bookIdTable(db)
                                    .id,
                              )
                              as T;
                    }
                    if (tagId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.tagId,
                                referencedTable: $$BookTagsTableReferences
                                    ._tagIdTable(db),
                                referencedColumn: $$BookTagsTableReferences
                                    ._tagIdTable(db)
                                    .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$BookTagsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $BookTagsTable,
      BookTagRow,
      $$BookTagsTableFilterComposer,
      $$BookTagsTableOrderingComposer,
      $$BookTagsTableAnnotationComposer,
      $$BookTagsTableCreateCompanionBuilder,
      $$BookTagsTableUpdateCompanionBuilder,
      (BookTagRow, $$BookTagsTableReferences),
      BookTagRow,
      PrefetchHooks Function({bool bookId, bool tagId})
    >;
typedef $$CollectionsTableCreateCompanionBuilder =
    CollectionsCompanion Function({
      Value<int> id,
      required String name,
      required DateTime createdAt,
      Value<String?> kind,
      Value<bool> ranked,
    });
typedef $$CollectionsTableUpdateCompanionBuilder =
    CollectionsCompanion Function({
      Value<int> id,
      Value<String> name,
      Value<DateTime> createdAt,
      Value<String?> kind,
      Value<bool> ranked,
    });

final class $$CollectionsTableReferences
    extends BaseReferences<_$AppDatabase, $CollectionsTable, CollectionRow> {
  $$CollectionsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$CollectionBooksTable, List<CollectionBookRow>>
  _collectionBooksRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.collectionBooks,
    aliasName: $_aliasNameGenerator(
      db.collections.id,
      db.collectionBooks.collectionId,
    ),
  );

  $$CollectionBooksTableProcessedTableManager get collectionBooksRefs {
    final manager = $$CollectionBooksTableTableManager(
      $_db,
      $_db.collectionBooks,
    ).filter((f) => f.collectionId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _collectionBooksRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$CollectionsTableFilterComposer
    extends Composer<_$AppDatabase, $CollectionsTable> {
  $$CollectionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get ranked => $composableBuilder(
    column: $table.ranked,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> collectionBooksRefs(
    Expression<bool> Function($$CollectionBooksTableFilterComposer f) f,
  ) {
    final $$CollectionBooksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.collectionBooks,
      getReferencedColumn: (t) => t.collectionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CollectionBooksTableFilterComposer(
            $db: $db,
            $table: $db.collectionBooks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$CollectionsTableOrderingComposer
    extends Composer<_$AppDatabase, $CollectionsTable> {
  $$CollectionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get ranked => $composableBuilder(
    column: $table.ranked,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CollectionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $CollectionsTable> {
  $$CollectionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<bool> get ranked =>
      $composableBuilder(column: $table.ranked, builder: (column) => column);

  Expression<T> collectionBooksRefs<T extends Object>(
    Expression<T> Function($$CollectionBooksTableAnnotationComposer a) f,
  ) {
    final $$CollectionBooksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.collectionBooks,
      getReferencedColumn: (t) => t.collectionId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CollectionBooksTableAnnotationComposer(
            $db: $db,
            $table: $db.collectionBooks,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$CollectionsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CollectionsTable,
          CollectionRow,
          $$CollectionsTableFilterComposer,
          $$CollectionsTableOrderingComposer,
          $$CollectionsTableAnnotationComposer,
          $$CollectionsTableCreateCompanionBuilder,
          $$CollectionsTableUpdateCompanionBuilder,
          (CollectionRow, $$CollectionsTableReferences),
          CollectionRow,
          PrefetchHooks Function({bool collectionBooksRefs})
        > {
  $$CollectionsTableTableManager(_$AppDatabase db, $CollectionsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CollectionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CollectionsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CollectionsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<String?> kind = const Value.absent(),
                Value<bool> ranked = const Value.absent(),
              }) => CollectionsCompanion(
                id: id,
                name: name,
                createdAt: createdAt,
                kind: kind,
                ranked: ranked,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String name,
                required DateTime createdAt,
                Value<String?> kind = const Value.absent(),
                Value<bool> ranked = const Value.absent(),
              }) => CollectionsCompanion.insert(
                id: id,
                name: name,
                createdAt: createdAt,
                kind: kind,
                ranked: ranked,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$CollectionsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({collectionBooksRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (collectionBooksRefs) db.collectionBooks,
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (collectionBooksRefs)
                    await $_getPrefetchedData<
                      CollectionRow,
                      $CollectionsTable,
                      CollectionBookRow
                    >(
                      currentTable: table,
                      referencedTable: $$CollectionsTableReferences
                          ._collectionBooksRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$CollectionsTableReferences(
                            db,
                            table,
                            p0,
                          ).collectionBooksRefs,
                      referencedItemsForCurrentItem: (item, referencedItems) =>
                          referencedItems.where(
                            (e) => e.collectionId == item.id,
                          ),
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$CollectionsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CollectionsTable,
      CollectionRow,
      $$CollectionsTableFilterComposer,
      $$CollectionsTableOrderingComposer,
      $$CollectionsTableAnnotationComposer,
      $$CollectionsTableCreateCompanionBuilder,
      $$CollectionsTableUpdateCompanionBuilder,
      (CollectionRow, $$CollectionsTableReferences),
      CollectionRow,
      PrefetchHooks Function({bool collectionBooksRefs})
    >;
typedef $$CollectionBooksTableCreateCompanionBuilder =
    CollectionBooksCompanion Function({
      required int collectionId,
      required int bookId,
      Value<int> position,
      Value<int> rowid,
    });
typedef $$CollectionBooksTableUpdateCompanionBuilder =
    CollectionBooksCompanion Function({
      Value<int> collectionId,
      Value<int> bookId,
      Value<int> position,
      Value<int> rowid,
    });

final class $$CollectionBooksTableReferences
    extends
        BaseReferences<
          _$AppDatabase,
          $CollectionBooksTable,
          CollectionBookRow
        > {
  $$CollectionBooksTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $CollectionsTable _collectionIdTable(_$AppDatabase db) =>
      db.collections.createAlias(
        $_aliasNameGenerator(
          db.collectionBooks.collectionId,
          db.collections.id,
        ),
      );

  $$CollectionsTableProcessedTableManager get collectionId {
    final $_column = $_itemColumn<int>('collection_id')!;

    final manager = $$CollectionsTableTableManager(
      $_db,
      $_db.collections,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_collectionIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $BooksTable _bookIdTable(_$AppDatabase db) => db.books.createAlias(
    $_aliasNameGenerator(db.collectionBooks.bookId, db.books.id),
  );

  $$BooksTableProcessedTableManager get bookId {
    final $_column = $_itemColumn<int>('book_id')!;

    final manager = $$BooksTableTableManager(
      $_db,
      $_db.books,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_bookIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$CollectionBooksTableFilterComposer
    extends Composer<_$AppDatabase, $CollectionBooksTable> {
  $$CollectionBooksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  $$CollectionsTableFilterComposer get collectionId {
    final $$CollectionsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.collectionId,
      referencedTable: $db.collections,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CollectionsTableFilterComposer(
            $db: $db,
            $table: $db.collections,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$BooksTableFilterComposer get bookId {
    final $$BooksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookId,
      referencedTable: $db.books,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BooksTableFilterComposer(
            $db: $db,
            $table: $db.books,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$CollectionBooksTableOrderingComposer
    extends Composer<_$AppDatabase, $CollectionBooksTable> {
  $$CollectionBooksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  $$CollectionsTableOrderingComposer get collectionId {
    final $$CollectionsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.collectionId,
      referencedTable: $db.collections,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CollectionsTableOrderingComposer(
            $db: $db,
            $table: $db.collections,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$BooksTableOrderingComposer get bookId {
    final $$BooksTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookId,
      referencedTable: $db.books,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BooksTableOrderingComposer(
            $db: $db,
            $table: $db.books,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$CollectionBooksTableAnnotationComposer
    extends Composer<_$AppDatabase, $CollectionBooksTable> {
  $$CollectionBooksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  $$CollectionsTableAnnotationComposer get collectionId {
    final $$CollectionsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.collectionId,
      referencedTable: $db.collections,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$CollectionsTableAnnotationComposer(
            $db: $db,
            $table: $db.collections,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$BooksTableAnnotationComposer get bookId {
    final $$BooksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookId,
      referencedTable: $db.books,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BooksTableAnnotationComposer(
            $db: $db,
            $table: $db.books,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$CollectionBooksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CollectionBooksTable,
          CollectionBookRow,
          $$CollectionBooksTableFilterComposer,
          $$CollectionBooksTableOrderingComposer,
          $$CollectionBooksTableAnnotationComposer,
          $$CollectionBooksTableCreateCompanionBuilder,
          $$CollectionBooksTableUpdateCompanionBuilder,
          (CollectionBookRow, $$CollectionBooksTableReferences),
          CollectionBookRow,
          PrefetchHooks Function({bool collectionId, bool bookId})
        > {
  $$CollectionBooksTableTableManager(
    _$AppDatabase db,
    $CollectionBooksTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CollectionBooksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CollectionBooksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CollectionBooksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> collectionId = const Value.absent(),
                Value<int> bookId = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CollectionBooksCompanion(
                collectionId: collectionId,
                bookId: bookId,
                position: position,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int collectionId,
                required int bookId,
                Value<int> position = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CollectionBooksCompanion.insert(
                collectionId: collectionId,
                bookId: bookId,
                position: position,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$CollectionBooksTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({collectionId = false, bookId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (collectionId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.collectionId,
                                referencedTable:
                                    $$CollectionBooksTableReferences
                                        ._collectionIdTable(db),
                                referencedColumn:
                                    $$CollectionBooksTableReferences
                                        ._collectionIdTable(db)
                                        .id,
                              )
                              as T;
                    }
                    if (bookId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.bookId,
                                referencedTable:
                                    $$CollectionBooksTableReferences
                                        ._bookIdTable(db),
                                referencedColumn:
                                    $$CollectionBooksTableReferences
                                        ._bookIdTable(db)
                                        .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$CollectionBooksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CollectionBooksTable,
      CollectionBookRow,
      $$CollectionBooksTableFilterComposer,
      $$CollectionBooksTableOrderingComposer,
      $$CollectionBooksTableAnnotationComposer,
      $$CollectionBooksTableCreateCompanionBuilder,
      $$CollectionBooksTableUpdateCompanionBuilder,
      (CollectionBookRow, $$CollectionBooksTableReferences),
      CollectionBookRow,
      PrefetchHooks Function({bool collectionId, bool bookId})
    >;
typedef $$BookcasesTableCreateCompanionBuilder =
    BookcasesCompanion Function({
      Value<int> id,
      required String name,
      required String code,
      Value<int> sortOrder,
    });
typedef $$BookcasesTableUpdateCompanionBuilder =
    BookcasesCompanion Function({
      Value<int> id,
      Value<String> name,
      Value<String> code,
      Value<int> sortOrder,
    });

final class $$BookcasesTableReferences
    extends BaseReferences<_$AppDatabase, $BookcasesTable, BookcaseRow> {
  $$BookcasesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$ShelvesTable, List<ShelfRow>> _shelvesRefsTable(
    _$AppDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.shelves,
    aliasName: $_aliasNameGenerator(db.bookcases.id, db.shelves.bookcaseId),
  );

  $$ShelvesTableProcessedTableManager get shelvesRefs {
    final manager = $$ShelvesTableTableManager(
      $_db,
      $_db.shelves,
    ).filter((f) => f.bookcaseId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_shelvesRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$BookcasesTableFilterComposer
    extends Composer<_$AppDatabase, $BookcasesTable> {
  $$BookcasesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> shelvesRefs(
    Expression<bool> Function($$ShelvesTableFilterComposer f) f,
  ) {
    final $$ShelvesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.shelves,
      getReferencedColumn: (t) => t.bookcaseId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ShelvesTableFilterComposer(
            $db: $db,
            $table: $db.shelves,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$BookcasesTableOrderingComposer
    extends Composer<_$AppDatabase, $BookcasesTable> {
  $$BookcasesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get code => $composableBuilder(
    column: $table.code,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$BookcasesTableAnnotationComposer
    extends Composer<_$AppDatabase, $BookcasesTable> {
  $$BookcasesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get code =>
      $composableBuilder(column: $table.code, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  Expression<T> shelvesRefs<T extends Object>(
    Expression<T> Function($$ShelvesTableAnnotationComposer a) f,
  ) {
    final $$ShelvesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.shelves,
      getReferencedColumn: (t) => t.bookcaseId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ShelvesTableAnnotationComposer(
            $db: $db,
            $table: $db.shelves,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$BookcasesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $BookcasesTable,
          BookcaseRow,
          $$BookcasesTableFilterComposer,
          $$BookcasesTableOrderingComposer,
          $$BookcasesTableAnnotationComposer,
          $$BookcasesTableCreateCompanionBuilder,
          $$BookcasesTableUpdateCompanionBuilder,
          (BookcaseRow, $$BookcasesTableReferences),
          BookcaseRow,
          PrefetchHooks Function({bool shelvesRefs})
        > {
  $$BookcasesTableTableManager(_$AppDatabase db, $BookcasesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BookcasesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BookcasesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BookcasesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> code = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
              }) => BookcasesCompanion(
                id: id,
                name: name,
                code: code,
                sortOrder: sortOrder,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String name,
                required String code,
                Value<int> sortOrder = const Value.absent(),
              }) => BookcasesCompanion.insert(
                id: id,
                name: name,
                code: code,
                sortOrder: sortOrder,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$BookcasesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({shelvesRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (shelvesRefs) db.shelves],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (shelvesRefs)
                    await $_getPrefetchedData<
                      BookcaseRow,
                      $BookcasesTable,
                      ShelfRow
                    >(
                      currentTable: table,
                      referencedTable: $$BookcasesTableReferences
                          ._shelvesRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$BookcasesTableReferences(db, table, p0).shelvesRefs,
                      referencedItemsForCurrentItem: (item, referencedItems) =>
                          referencedItems.where((e) => e.bookcaseId == item.id),
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$BookcasesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $BookcasesTable,
      BookcaseRow,
      $$BookcasesTableFilterComposer,
      $$BookcasesTableOrderingComposer,
      $$BookcasesTableAnnotationComposer,
      $$BookcasesTableCreateCompanionBuilder,
      $$BookcasesTableUpdateCompanionBuilder,
      (BookcaseRow, $$BookcasesTableReferences),
      BookcaseRow,
      PrefetchHooks Function({bool shelvesRefs})
    >;
typedef $$ShelvesTableCreateCompanionBuilder =
    ShelvesCompanion Function({
      Value<int> id,
      required int bookcaseId,
      required String label,
      Value<int> sortOrder,
    });
typedef $$ShelvesTableUpdateCompanionBuilder =
    ShelvesCompanion Function({
      Value<int> id,
      Value<int> bookcaseId,
      Value<String> label,
      Value<int> sortOrder,
    });

final class $$ShelvesTableReferences
    extends BaseReferences<_$AppDatabase, $ShelvesTable, ShelfRow> {
  $$ShelvesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $BookcasesTable _bookcaseIdTable(_$AppDatabase db) =>
      db.bookcases.createAlias(
        $_aliasNameGenerator(db.shelves.bookcaseId, db.bookcases.id),
      );

  $$BookcasesTableProcessedTableManager get bookcaseId {
    final $_column = $_itemColumn<int>('bookcase_id')!;

    final manager = $$BookcasesTableTableManager(
      $_db,
      $_db.bookcases,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_bookcaseIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static MultiTypedResultKey<$BookLocationsTable, List<LocationRow>>
  _bookLocationsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.bookLocations,
    aliasName: $_aliasNameGenerator(db.shelves.id, db.bookLocations.shelfId),
  );

  $$BookLocationsTableProcessedTableManager get bookLocationsRefs {
    final manager = $$BookLocationsTableTableManager(
      $_db,
      $_db.bookLocations,
    ).filter((f) => f.shelfId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_bookLocationsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$ShelvesTableFilterComposer
    extends Composer<_$AppDatabase, $ShelvesTable> {
  $$ShelvesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get label => $composableBuilder(
    column: $table.label,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  $$BookcasesTableFilterComposer get bookcaseId {
    final $$BookcasesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookcaseId,
      referencedTable: $db.bookcases,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BookcasesTableFilterComposer(
            $db: $db,
            $table: $db.bookcases,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<bool> bookLocationsRefs(
    Expression<bool> Function($$BookLocationsTableFilterComposer f) f,
  ) {
    final $$BookLocationsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.bookLocations,
      getReferencedColumn: (t) => t.shelfId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BookLocationsTableFilterComposer(
            $db: $db,
            $table: $db.bookLocations,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ShelvesTableOrderingComposer
    extends Composer<_$AppDatabase, $ShelvesTable> {
  $$ShelvesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get label => $composableBuilder(
    column: $table.label,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  $$BookcasesTableOrderingComposer get bookcaseId {
    final $$BookcasesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookcaseId,
      referencedTable: $db.bookcases,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BookcasesTableOrderingComposer(
            $db: $db,
            $table: $db.bookcases,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ShelvesTableAnnotationComposer
    extends Composer<_$AppDatabase, $ShelvesTable> {
  $$ShelvesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get label =>
      $composableBuilder(column: $table.label, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  $$BookcasesTableAnnotationComposer get bookcaseId {
    final $$BookcasesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookcaseId,
      referencedTable: $db.bookcases,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BookcasesTableAnnotationComposer(
            $db: $db,
            $table: $db.bookcases,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  Expression<T> bookLocationsRefs<T extends Object>(
    Expression<T> Function($$BookLocationsTableAnnotationComposer a) f,
  ) {
    final $$BookLocationsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.bookLocations,
      getReferencedColumn: (t) => t.shelfId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BookLocationsTableAnnotationComposer(
            $db: $db,
            $table: $db.bookLocations,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ShelvesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ShelvesTable,
          ShelfRow,
          $$ShelvesTableFilterComposer,
          $$ShelvesTableOrderingComposer,
          $$ShelvesTableAnnotationComposer,
          $$ShelvesTableCreateCompanionBuilder,
          $$ShelvesTableUpdateCompanionBuilder,
          (ShelfRow, $$ShelvesTableReferences),
          ShelfRow,
          PrefetchHooks Function({bool bookcaseId, bool bookLocationsRefs})
        > {
  $$ShelvesTableTableManager(_$AppDatabase db, $ShelvesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ShelvesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ShelvesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ShelvesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> bookcaseId = const Value.absent(),
                Value<String> label = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
              }) => ShelvesCompanion(
                id: id,
                bookcaseId: bookcaseId,
                label: label,
                sortOrder: sortOrder,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int bookcaseId,
                required String label,
                Value<int> sortOrder = const Value.absent(),
              }) => ShelvesCompanion.insert(
                id: id,
                bookcaseId: bookcaseId,
                label: label,
                sortOrder: sortOrder,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$ShelvesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({bookcaseId = false, bookLocationsRefs = false}) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (bookLocationsRefs) db.bookLocations,
                  ],
                  addJoins:
                      <
                        T extends TableManagerState<
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic,
                          dynamic
                        >
                      >(state) {
                        if (bookcaseId) {
                          state =
                              state.withJoin(
                                    currentTable: table,
                                    currentColumn: table.bookcaseId,
                                    referencedTable: $$ShelvesTableReferences
                                        ._bookcaseIdTable(db),
                                    referencedColumn: $$ShelvesTableReferences
                                        ._bookcaseIdTable(db)
                                        .id,
                                  )
                                  as T;
                        }

                        return state;
                      },
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (bookLocationsRefs)
                        await $_getPrefetchedData<
                          ShelfRow,
                          $ShelvesTable,
                          LocationRow
                        >(
                          currentTable: table,
                          referencedTable: $$ShelvesTableReferences
                              ._bookLocationsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ShelvesTableReferences(
                                db,
                                table,
                                p0,
                              ).bookLocationsRefs,
                          referencedItemsForCurrentItem:
                              (item, referencedItems) => referencedItems.where(
                                (e) => e.shelfId == item.id,
                              ),
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$ShelvesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ShelvesTable,
      ShelfRow,
      $$ShelvesTableFilterComposer,
      $$ShelvesTableOrderingComposer,
      $$ShelvesTableAnnotationComposer,
      $$ShelvesTableCreateCompanionBuilder,
      $$ShelvesTableUpdateCompanionBuilder,
      (ShelfRow, $$ShelvesTableReferences),
      ShelfRow,
      PrefetchHooks Function({bool bookcaseId, bool bookLocationsRefs})
    >;
typedef $$BookLocationsTableCreateCompanionBuilder =
    BookLocationsCompanion Function({
      Value<int> bookId,
      required int shelfId,
      required int position,
      Value<String?> pose,
    });
typedef $$BookLocationsTableUpdateCompanionBuilder =
    BookLocationsCompanion Function({
      Value<int> bookId,
      Value<int> shelfId,
      Value<int> position,
      Value<String?> pose,
    });

final class $$BookLocationsTableReferences
    extends BaseReferences<_$AppDatabase, $BookLocationsTable, LocationRow> {
  $$BookLocationsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $BooksTable _bookIdTable(_$AppDatabase db) => db.books.createAlias(
    $_aliasNameGenerator(db.bookLocations.bookId, db.books.id),
  );

  $$BooksTableProcessedTableManager get bookId {
    final $_column = $_itemColumn<int>('book_id')!;

    final manager = $$BooksTableTableManager(
      $_db,
      $_db.books,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_bookIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $ShelvesTable _shelfIdTable(_$AppDatabase db) =>
      db.shelves.createAlias(
        $_aliasNameGenerator(db.bookLocations.shelfId, db.shelves.id),
      );

  $$ShelvesTableProcessedTableManager get shelfId {
    final $_column = $_itemColumn<int>('shelf_id')!;

    final manager = $$ShelvesTableTableManager(
      $_db,
      $_db.shelves,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_shelfIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$BookLocationsTableFilterComposer
    extends Composer<_$AppDatabase, $BookLocationsTable> {
  $$BookLocationsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get pose => $composableBuilder(
    column: $table.pose,
    builder: (column) => ColumnFilters(column),
  );

  $$BooksTableFilterComposer get bookId {
    final $$BooksTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookId,
      referencedTable: $db.books,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BooksTableFilterComposer(
            $db: $db,
            $table: $db.books,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ShelvesTableFilterComposer get shelfId {
    final $$ShelvesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.shelfId,
      referencedTable: $db.shelves,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ShelvesTableFilterComposer(
            $db: $db,
            $table: $db.shelves,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$BookLocationsTableOrderingComposer
    extends Composer<_$AppDatabase, $BookLocationsTable> {
  $$BookLocationsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pose => $composableBuilder(
    column: $table.pose,
    builder: (column) => ColumnOrderings(column),
  );

  $$BooksTableOrderingComposer get bookId {
    final $$BooksTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookId,
      referencedTable: $db.books,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BooksTableOrderingComposer(
            $db: $db,
            $table: $db.books,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ShelvesTableOrderingComposer get shelfId {
    final $$ShelvesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.shelfId,
      referencedTable: $db.shelves,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ShelvesTableOrderingComposer(
            $db: $db,
            $table: $db.shelves,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$BookLocationsTableAnnotationComposer
    extends Composer<_$AppDatabase, $BookLocationsTable> {
  $$BookLocationsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<String> get pose =>
      $composableBuilder(column: $table.pose, builder: (column) => column);

  $$BooksTableAnnotationComposer get bookId {
    final $$BooksTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.bookId,
      referencedTable: $db.books,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$BooksTableAnnotationComposer(
            $db: $db,
            $table: $db.books,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$ShelvesTableAnnotationComposer get shelfId {
    final $$ShelvesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.shelfId,
      referencedTable: $db.shelves,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ShelvesTableAnnotationComposer(
            $db: $db,
            $table: $db.shelves,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$BookLocationsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $BookLocationsTable,
          LocationRow,
          $$BookLocationsTableFilterComposer,
          $$BookLocationsTableOrderingComposer,
          $$BookLocationsTableAnnotationComposer,
          $$BookLocationsTableCreateCompanionBuilder,
          $$BookLocationsTableUpdateCompanionBuilder,
          (LocationRow, $$BookLocationsTableReferences),
          LocationRow,
          PrefetchHooks Function({bool bookId, bool shelfId})
        > {
  $$BookLocationsTableTableManager(_$AppDatabase db, $BookLocationsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$BookLocationsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$BookLocationsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$BookLocationsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> bookId = const Value.absent(),
                Value<int> shelfId = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<String?> pose = const Value.absent(),
              }) => BookLocationsCompanion(
                bookId: bookId,
                shelfId: shelfId,
                position: position,
                pose: pose,
              ),
          createCompanionCallback:
              ({
                Value<int> bookId = const Value.absent(),
                required int shelfId,
                required int position,
                Value<String?> pose = const Value.absent(),
              }) => BookLocationsCompanion.insert(
                bookId: bookId,
                shelfId: shelfId,
                position: position,
                pose: pose,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable(table),
                  $$BookLocationsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({bookId = false, shelfId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (bookId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.bookId,
                                referencedTable: $$BookLocationsTableReferences
                                    ._bookIdTable(db),
                                referencedColumn: $$BookLocationsTableReferences
                                    ._bookIdTable(db)
                                    .id,
                              )
                              as T;
                    }
                    if (shelfId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.shelfId,
                                referencedTable: $$BookLocationsTableReferences
                                    ._shelfIdTable(db),
                                referencedColumn: $$BookLocationsTableReferences
                                    ._shelfIdTable(db)
                                    .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$BookLocationsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $BookLocationsTable,
      LocationRow,
      $$BookLocationsTableFilterComposer,
      $$BookLocationsTableOrderingComposer,
      $$BookLocationsTableAnnotationComposer,
      $$BookLocationsTableCreateCompanionBuilder,
      $$BookLocationsTableUpdateCompanionBuilder,
      (LocationRow, $$BookLocationsTableReferences),
      LocationRow,
      PrefetchHooks Function({bool bookId, bool shelfId})
    >;
typedef $$AppSettingsTableCreateCompanionBuilder =
    AppSettingsCompanion Function({
      required String key,
      required String value,
      Value<int> rowid,
    });
typedef $$AppSettingsTableUpdateCompanionBuilder =
    AppSettingsCompanion Function({
      Value<String> key,
      Value<String> value,
      Value<int> rowid,
    });

class $$AppSettingsTableFilterComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AppSettingsTableOrderingComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AppSettingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AppSettingsTable> {
  $$AppSettingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$AppSettingsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AppSettingsTable,
          SettingRow,
          $$AppSettingsTableFilterComposer,
          $$AppSettingsTableOrderingComposer,
          $$AppSettingsTableAnnotationComposer,
          $$AppSettingsTableCreateCompanionBuilder,
          $$AppSettingsTableUpdateCompanionBuilder,
          (
            SettingRow,
            BaseReferences<_$AppDatabase, $AppSettingsTable, SettingRow>,
          ),
          SettingRow,
          PrefetchHooks Function()
        > {
  $$AppSettingsTableTableManager(_$AppDatabase db, $AppSettingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AppSettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AppSettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AppSettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<String> value = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AppSettingsCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback:
              ({
                required String key,
                required String value,
                Value<int> rowid = const Value.absent(),
              }) => AppSettingsCompanion.insert(
                key: key,
                value: value,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AppSettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AppSettingsTable,
      SettingRow,
      $$AppSettingsTableFilterComposer,
      $$AppSettingsTableOrderingComposer,
      $$AppSettingsTableAnnotationComposer,
      $$AppSettingsTableCreateCompanionBuilder,
      $$AppSettingsTableUpdateCompanionBuilder,
      (
        SettingRow,
        BaseReferences<_$AppDatabase, $AppSettingsTable, SettingRow>,
      ),
      SettingRow,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$BooksTableTableManager get books =>
      $$BooksTableTableManager(_db, _db.books);
  $$MetadataCacheTableTableManager get metadataCache =>
      $$MetadataCacheTableTableManager(_db, _db.metadataCache);
  $$PendingLookupsTableTableManager get pendingLookups =>
      $$PendingLookupsTableTableManager(_db, _db.pendingLookups);
  $$ReadsTableTableManager get reads =>
      $$ReadsTableTableManager(_db, _db.reads);
  $$ReadingSessionsTableTableManager get readingSessions =>
      $$ReadingSessionsTableTableManager(_db, _db.readingSessions);
  $$PageMarksTableTableManager get pageMarks =>
      $$PageMarksTableTableManager(_db, _db.pageMarks);
  $$LoansTableTableManager get loans =>
      $$LoansTableTableManager(_db, _db.loans);
  $$NotesTableTableManager get notes =>
      $$NotesTableTableManager(_db, _db.notes);
  $$SkoobEntriesTableTableManager get skoobEntries =>
      $$SkoobEntriesTableTableManager(_db, _db.skoobEntries);
  $$TagsTableTableManager get tags => $$TagsTableTableManager(_db, _db.tags);
  $$TagCategoriesTableTableManager get tagCategories =>
      $$TagCategoriesTableTableManager(_db, _db.tagCategories);
  $$BookTagsTableTableManager get bookTags =>
      $$BookTagsTableTableManager(_db, _db.bookTags);
  $$CollectionsTableTableManager get collections =>
      $$CollectionsTableTableManager(_db, _db.collections);
  $$CollectionBooksTableTableManager get collectionBooks =>
      $$CollectionBooksTableTableManager(_db, _db.collectionBooks);
  $$BookcasesTableTableManager get bookcases =>
      $$BookcasesTableTableManager(_db, _db.bookcases);
  $$ShelvesTableTableManager get shelves =>
      $$ShelvesTableTableManager(_db, _db.shelves);
  $$BookLocationsTableTableManager get bookLocations =>
      $$BookLocationsTableTableManager(_db, _db.bookLocations);
  $$AppSettingsTableTableManager get appSettings =>
      $$AppSettingsTableTableManager(_db, _db.appSettings);
}
