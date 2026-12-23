import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' show DateFormat, NumberFormat;

/// Os textos do Flutter em português do Brasil. A semana começa na segunda nos
/// seletores de data também, como no calendário do app.
const appTexts = <LocalizationsDelegate<dynamic>>[_MondayDelegate(), ...GlobalMaterialLocalizations.delegates];

class _Monday extends MaterialLocalizationPt {
  _Monday(String l)
      : super(
          localeName: l,
          fullYearFormat: DateFormat.y(l),
          compactDateFormat: DateFormat.yMd(l),
          shortDateFormat: DateFormat.yMMMd(l),
          mediumDateFormat: DateFormat.MMMEd(l),
          longDateFormat: DateFormat.yMMMMEEEEd(l),
          yearMonthFormat: DateFormat.yMMMM(l),
          shortMonthDayFormat: DateFormat.MMMd(l),
          decimalFormat: NumberFormat.decimalPattern(l),
          twoDigitZeroPaddedFormat: NumberFormat('00', l),
        );

  @override
  int get firstDayOfWeekIndex => DateTime.monday;
}

class _MondayDelegate extends LocalizationsDelegate<MaterialLocalizations> {
  const _MondayDelegate();
  @override
  bool isSupported(Locale locale) => locale.languageCode == 'pt';
  @override
  // O original carrega antes os nomes de dias e meses.
  Future<MaterialLocalizations> load(Locale locale) => GlobalMaterialLocalizations.delegate.load(locale).then((_) => _Monday('pt_BR'));

  @override
  bool shouldReload(_MondayDelegate old) => false;
}
