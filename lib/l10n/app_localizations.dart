import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';
import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_it.dart';
import 'app_localizations_nl.dart';
import 'app_localizations_pt.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('de'),
    Locale('en'),
    Locale('es'),
    Locale('fr'),
    Locale('it'),
    Locale('nl'),
    Locale('pt'),
    Locale('pt', 'BR'),
  ];

  /// No description provided for @liveTv.
  ///
  /// In pt, this message translates to:
  /// **'TV em direto'**
  String get liveTv;

  /// No description provided for @movies.
  ///
  /// In pt, this message translates to:
  /// **'Filmes'**
  String get movies;

  /// No description provided for @series.
  ///
  /// In pt, this message translates to:
  /// **'Séries'**
  String get series;

  /// No description provided for @reload.
  ///
  /// In pt, this message translates to:
  /// **'Recarregar'**
  String get reload;

  /// No description provided for @account.
  ///
  /// In pt, this message translates to:
  /// **'Conta'**
  String get account;

  /// No description provided for @exit.
  ///
  /// In pt, this message translates to:
  /// **'Sair'**
  String get exit;

  /// No description provided for @home.
  ///
  /// In pt, this message translates to:
  /// **'Início'**
  String get home;

  /// No description provided for @categories.
  ///
  /// In pt, this message translates to:
  /// **'Categorias'**
  String get categories;

  /// No description provided for @favorites.
  ///
  /// In pt, this message translates to:
  /// **'Favoritos'**
  String get favorites;

  /// No description provided for @search.
  ///
  /// In pt, this message translates to:
  /// **'Pesquisar'**
  String get search;

  /// No description provided for @allChannels.
  ///
  /// In pt, this message translates to:
  /// **'Todos os canais'**
  String get allChannels;

  /// No description provided for @allMovies.
  ///
  /// In pt, this message translates to:
  /// **'Todos os filmes'**
  String get allMovies;

  /// No description provided for @allSeries.
  ///
  /// In pt, this message translates to:
  /// **'Todas as séries'**
  String get allSeries;

  /// No description provided for @previous.
  ///
  /// In pt, this message translates to:
  /// **'Anterior'**
  String get previous;

  /// No description provided for @next.
  ///
  /// In pt, this message translates to:
  /// **'Seguinte'**
  String get next;

  /// No description provided for @copyMac.
  ///
  /// In pt, this message translates to:
  /// **'Copiar MAC'**
  String get copyMac;

  /// No description provided for @deviceMac.
  ///
  /// In pt, this message translates to:
  /// **'MAC do aparelho'**
  String get deviceMac;

  /// No description provided for @expiry.
  ///
  /// In pt, this message translates to:
  /// **'Validade da subscrição'**
  String get expiry;

  /// No description provided for @activated.
  ///
  /// In pt, this message translates to:
  /// **'Aparelho ativado'**
  String get activated;

  /// No description provided for @activationPending.
  ///
  /// In pt, this message translates to:
  /// **'Aparelho aguarda ativação ou renovação'**
  String get activationPending;

  /// No description provided for @enter.
  ///
  /// In pt, this message translates to:
  /// **'Entrar'**
  String get enter;

  /// No description provided for @language.
  ///
  /// In pt, this message translates to:
  /// **'Idioma'**
  String get language;

  /// No description provided for @cancel.
  ///
  /// In pt, this message translates to:
  /// **'Cancelar'**
  String get cancel;

  /// No description provided for @retry.
  ///
  /// In pt, this message translates to:
  /// **'Tentar novamente'**
  String get retry;

  /// No description provided for @loading.
  ///
  /// In pt, this message translates to:
  /// **'A carregar…'**
  String get loading;

  /// No description provided for @pause.
  ///
  /// In pt, this message translates to:
  /// **'Pausa'**
  String get pause;

  /// No description provided for @play.
  ///
  /// In pt, this message translates to:
  /// **'Reproduzir'**
  String get play;

  /// No description provided for @volume.
  ///
  /// In pt, this message translates to:
  /// **'Volume'**
  String get volume;

  /// No description provided for @fullscreen.
  ///
  /// In pt, this message translates to:
  /// **'Ecrã inteiro'**
  String get fullscreen;

  /// No description provided for @back.
  ///
  /// In pt, this message translates to:
  /// **'Voltar'**
  String get back;

  /// No description provided for @error.
  ///
  /// In pt, this message translates to:
  /// **'Erro'**
  String get error;

  /// No description provided for @connectionError.
  ///
  /// In pt, this message translates to:
  /// **'Erro de ligação'**
  String get connectionError;

  /// No description provided for @myAccount.
  ///
  /// In pt, this message translates to:
  /// **'A minha conta'**
  String get myAccount;

  /// No description provided for @copySuccess.
  ///
  /// In pt, this message translates to:
  /// **'MAC copiado com sucesso'**
  String get copySuccess;

  /// No description provided for @exitConfirm.
  ///
  /// In pt, this message translates to:
  /// **'Sair da aplicação?'**
  String get exitConfirm;

  /// No description provided for @sendMac.
  ///
  /// In pt, this message translates to:
  /// **'Envia o MAC ao administrador.'**
  String get sendMac;

  /// No description provided for @audioTrack.
  ///
  /// In pt, this message translates to:
  /// **'Áudio'**
  String get audioTrack;

  /// No description provided for @subtitleTrack.
  ///
  /// In pt, this message translates to:
  /// **'Legendas'**
  String get subtitleTrack;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>[
    'de',
    'en',
    'es',
    'fr',
    'it',
    'nl',
    'pt',
  ].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when language+country codes are specified.
  switch (locale.languageCode) {
    case 'pt':
      {
        switch (locale.countryCode) {
          case 'BR':
            return AppLocalizationsPtBr();
        }
        break;
      }
  }

  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'fr':
      return AppLocalizationsFr();
    case 'it':
      return AppLocalizationsIt();
    case 'nl':
      return AppLocalizationsNl();
    case 'pt':
      return AppLocalizationsPt();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
