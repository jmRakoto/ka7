import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_fr.dart';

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
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('fr'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In fr, this message translates to:
  /// **'Ka7'**
  String get appTitle;

  /// No description provided for @kindVideo.
  ///
  /// In fr, this message translates to:
  /// **'Vidéo'**
  String get kindVideo;

  /// No description provided for @kindPlaylist.
  ///
  /// In fr, this message translates to:
  /// **'Playlist'**
  String get kindPlaylist;

  /// No description provided for @kindMix.
  ///
  /// In fr, this message translates to:
  /// **'Mix · {count} max'**
  String kindMix(int count);

  /// No description provided for @kindVideoInPlaylist.
  ///
  /// In fr, this message translates to:
  /// **'Vidéo + playlist'**
  String get kindVideoInPlaylist;

  /// No description provided for @kindChannel.
  ///
  /// In fr, this message translates to:
  /// **'Chaîne'**
  String get kindChannel;

  /// No description provided for @kindDuplicate.
  ///
  /// In fr, this message translates to:
  /// **'Doublon'**
  String get kindDuplicate;

  /// No description provided for @kindInvalid.
  ///
  /// In fr, this message translates to:
  /// **'Ignorée'**
  String get kindInvalid;

  /// No description provided for @reasonNotYouTube.
  ///
  /// In fr, this message translates to:
  /// **'Seul YouTube est pris en charge'**
  String get reasonNotYouTube;

  /// No description provided for @reasonNoVideoOrPlaylist.
  ///
  /// In fr, this message translates to:
  /// **'Lien YouTube sans vidéo ni playlist'**
  String get reasonNoVideoOrPlaylist;

  /// No description provided for @reasonFreeText.
  ///
  /// In fr, this message translates to:
  /// **'Pas un lien : pour chercher, passe par « Recherche YouTube »'**
  String get reasonFreeText;

  /// No description provided for @detailDuplicate.
  ///
  /// In fr, this message translates to:
  /// **'Déjà présent plus haut'**
  String get detailDuplicate;

  /// No description provided for @detailVideoInPlaylist.
  ///
  /// In fr, this message translates to:
  /// **'Choix à l\'aperçu : cette vidéo ou toute la playlist'**
  String get detailVideoInPlaylist;

  /// No description provided for @summaryNone.
  ///
  /// In fr, this message translates to:
  /// **'Aucune entrée reconnue'**
  String get summaryNone;

  /// No description provided for @summaryRecognized.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, one{{count} entrée reconnue} other{{count} entrées reconnues}}'**
  String summaryRecognized(int count);

  /// No description provided for @summarySkipped.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, one{{count} ignorée} other{{count} ignorées}}'**
  String summarySkipped(int count);

  /// No description provided for @previewButton.
  ///
  /// In fr, this message translates to:
  /// **'Voir l\'aperçu'**
  String get previewButton;

  /// No description provided for @itemPrivate.
  ///
  /// In fr, this message translates to:
  /// **'Vidéo privée'**
  String get itemPrivate;

  /// No description provided for @itemDeleted.
  ///
  /// In fr, this message translates to:
  /// **'Vidéo supprimée'**
  String get itemDeleted;

  /// No description provided for @itemUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'Vidéo indisponible'**
  String get itemUnavailable;

  /// No description provided for @trackCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, one{{count} titre} other{{count} titres}}'**
  String trackCount(int count);

  /// No description provided for @probePrivate.
  ///
  /// In fr, this message translates to:
  /// **'Vidéo privée'**
  String get probePrivate;

  /// No description provided for @probeUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'Vidéo indisponible'**
  String get probeUnavailable;

  /// No description provided for @probeNetwork.
  ///
  /// In fr, this message translates to:
  /// **'Pas de connexion à YouTube'**
  String get probeNetwork;

  /// No description provided for @probeUnknown.
  ///
  /// In fr, this message translates to:
  /// **'Lecture impossible'**
  String get probeUnknown;

  /// No description provided for @probeEngineOutdated.
  ///
  /// In fr, this message translates to:
  /// **'Le moteur doit être mis à jour : vérifie ta connexion, puis réessaie'**
  String get probeEngineOutdated;

  /// No description provided for @downloadButton.
  ///
  /// In fr, this message translates to:
  /// **'Télécharger'**
  String get downloadButton;

  /// No description provided for @probeEngineMissing.
  ///
  /// In fr, this message translates to:
  /// **'yt-dlp n\'est pas installé'**
  String get probeEngineMissing;

  /// No description provided for @runTitle.
  ///
  /// In fr, this message translates to:
  /// **'File d\'attente'**
  String get runTitle;

  /// No description provided for @runActive.
  ///
  /// In fr, this message translates to:
  /// **'Téléchargement en cours'**
  String get runActive;

  /// No description provided for @runRunning.
  ///
  /// In fr, this message translates to:
  /// **'En cours'**
  String get runRunning;

  /// No description provided for @runWaiting.
  ///
  /// In fr, this message translates to:
  /// **'En attente'**
  String get runWaiting;

  /// No description provided for @runFinished.
  ///
  /// In fr, this message translates to:
  /// **'Traités'**
  String get runFinished;

  /// No description provided for @runCount.
  ///
  /// In fr, this message translates to:
  /// **'{done} / {total}'**
  String runCount(int done, int total);

  /// No description provided for @percent.
  ///
  /// In fr, this message translates to:
  /// **'{value} %'**
  String percent(int value);

  /// No description provided for @speed.
  ///
  /// In fr, this message translates to:
  /// **'{value} Mo/s'**
  String speed(String value);

  /// No description provided for @cancelAll.
  ///
  /// In fr, this message translates to:
  /// **'Tout annuler'**
  String get cancelAll;

  /// No description provided for @runDone.
  ///
  /// In fr, this message translates to:
  /// **'Terminé'**
  String get runDone;

  /// No description provided for @statusSucceeded.
  ///
  /// In fr, this message translates to:
  /// **'Réussi'**
  String get statusSucceeded;

  /// No description provided for @statusSkipped.
  ///
  /// In fr, this message translates to:
  /// **'Déjà là'**
  String get statusSkipped;

  /// No description provided for @statusQueued.
  ///
  /// In fr, this message translates to:
  /// **'Dans la file'**
  String get statusQueued;

  /// No description provided for @statusFailed.
  ///
  /// In fr, this message translates to:
  /// **'Échoué'**
  String get statusFailed;

  /// No description provided for @statusCancelled.
  ///
  /// In fr, this message translates to:
  /// **'Annulé'**
  String get statusCancelled;

  /// No description provided for @countSucceeded.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, one{{count} réussi} other{{count} réussis}}'**
  String countSucceeded(int count);

  /// No description provided for @countSkipped.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, one{{count} déjà là} other{{count} déjà là}}'**
  String countSkipped(int count);

  /// No description provided for @countFailed.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, one{{count} échoué} other{{count} échoués}}'**
  String countFailed(int count);

  /// No description provided for @countCancelled.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, one{{count} annulé} other{{count} annulés}}'**
  String countCancelled(int count);

  /// No description provided for @retryButton.
  ///
  /// In fr, this message translates to:
  /// **'Réessayer'**
  String get retryButton;

  /// No description provided for @retryOne.
  ///
  /// In fr, this message translates to:
  /// **'Réessayer ce titre'**
  String get retryOne;

  /// No description provided for @retryAll.
  ///
  /// In fr, this message translates to:
  /// **'Tout réessayer'**
  String get retryAll;

  /// No description provided for @retryCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, one{{count} titre n\'a pas abouti} other{{count} titres n\'ont pas abouti}}'**
  String retryCount(int count);

  /// No description provided for @copyFailed.
  ///
  /// In fr, this message translates to:
  /// **'Copier les liens échoués'**
  String get copyFailed;

  /// No description provided for @copiedFailed.
  ///
  /// In fr, this message translates to:
  /// **'Liens copiés : colle-les dans Ajouter pour réessayer plus tard.'**
  String get copiedFailed;

  /// No description provided for @formatMp3.
  ///
  /// In fr, this message translates to:
  /// **'MP3 · audio'**
  String get formatMp3;

  /// No description provided for @formatMp4.
  ///
  /// In fr, this message translates to:
  /// **'MP4 · vidéo'**
  String get formatMp4;

  /// No description provided for @engineMissingTitle.
  ///
  /// In fr, this message translates to:
  /// **'Une dernière étape'**
  String get engineMissingTitle;

  /// No description provided for @engineMissingBody.
  ///
  /// In fr, this message translates to:
  /// **'Ka7 a besoin de quelques compléments pour lire YouTube et créer tes MP3. Il les télécharge et les range dans son propre dossier.'**
  String get engineMissingBody;

  /// No description provided for @engineInstall.
  ///
  /// In fr, this message translates to:
  /// **'Installer'**
  String get engineInstall;

  /// No description provided for @engineInstalling.
  ///
  /// In fr, this message translates to:
  /// **'Téléchargement des compléments… {percent}'**
  String engineInstalling(String percent);

  /// No description provided for @engineFailed.
  ///
  /// In fr, this message translates to:
  /// **'Installation impossible. Vérifie ta connexion, puis réessaie.'**
  String get engineFailed;

  /// No description provided for @navAdd.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter'**
  String get navAdd;

  /// No description provided for @navQueue.
  ///
  /// In fr, this message translates to:
  /// **'File'**
  String get navQueue;

  /// No description provided for @navSettings.
  ///
  /// In fr, this message translates to:
  /// **'Réglages'**
  String get navSettings;

  /// No description provided for @runRemoved.
  ///
  /// In fr, this message translates to:
  /// **'File retirée'**
  String get runRemoved;

  /// No description provided for @removeRun.
  ///
  /// In fr, this message translates to:
  /// **'Retirer cette file'**
  String get removeRun;

  /// No description provided for @queueEarlier.
  ///
  /// In fr, this message translates to:
  /// **'Plus tôt'**
  String get queueEarlier;

  /// No description provided for @queueClear.
  ///
  /// In fr, this message translates to:
  /// **'Effacer'**
  String get queueClear;

  /// No description provided for @queueClearHint.
  ///
  /// In fr, this message translates to:
  /// **'Retirer les files terminées'**
  String get queueClearHint;

  /// No description provided for @queueEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Aucun téléchargement en cours.'**
  String get queueEmpty;

  /// No description provided for @librarySearch.
  ///
  /// In fr, this message translates to:
  /// **'Chercher un titre ou une playlist'**
  String get librarySearch;

  /// No description provided for @selectEntries.
  ///
  /// In fr, this message translates to:
  /// **'Sélectionner'**
  String get selectEntries;

  /// No description provided for @stopSelecting.
  ///
  /// In fr, this message translates to:
  /// **'Arrêter la sélection'**
  String get stopSelecting;

  /// No description provided for @selectedCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, one{{count} sélectionné} other{{count} sélectionnés}}'**
  String selectedCount(int count);

  /// No description provided for @removeButton.
  ///
  /// In fr, this message translates to:
  /// **'Retirer'**
  String get removeButton;

  /// No description provided for @removeTitle.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, one{Retirer ce titre de la bibliothèque ?} other{Retirer ces {count} titres de la bibliothèque ?}}'**
  String removeTitle(int count);

  /// No description provided for @removeBody.
  ///
  /// In fr, this message translates to:
  /// **'Les fichiers restent sur l\'appareil. Ces titres pourront être téléchargés de nouveau.'**
  String get removeBody;

  /// No description provided for @cancelButton.
  ///
  /// In fr, this message translates to:
  /// **'Annuler'**
  String get cancelButton;

  /// No description provided for @libraryEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Rien n\'a encore été téléchargé.'**
  String get libraryEmpty;

  /// No description provided for @libraryNoMatch.
  ///
  /// In fr, this message translates to:
  /// **'Aucun résultat.'**
  String get libraryNoMatch;

  /// No description provided for @openFolder.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrir le dossier'**
  String get openFolder;

  /// No description provided for @forget.
  ///
  /// In fr, this message translates to:
  /// **'Oublier'**
  String get forget;

  /// No description provided for @settingsAppearance.
  ///
  /// In fr, this message translates to:
  /// **'Apparence'**
  String get settingsAppearance;

  /// No description provided for @settingsDownloads.
  ///
  /// In fr, this message translates to:
  /// **'Téléchargements'**
  String get settingsDownloads;

  /// No description provided for @settingsFolders.
  ///
  /// In fr, this message translates to:
  /// **'Dossiers'**
  String get settingsFolders;

  /// No description provided for @settingsAbout.
  ///
  /// In fr, this message translates to:
  /// **'À propos'**
  String get settingsAbout;

  /// No description provided for @settingsConcurrencyHelp.
  ///
  /// In fr, this message translates to:
  /// **'Combien de titres à la fois, pour les prochaines files.'**
  String get settingsConcurrencyHelp;

  /// No description provided for @aboutVersion.
  ///
  /// In fr, this message translates to:
  /// **'Version {version}'**
  String aboutVersion(String version);

  /// No description provided for @aboutDevVersion.
  ///
  /// In fr, this message translates to:
  /// **'Version de développement'**
  String get aboutDevVersion;

  /// No description provided for @aboutTitle.
  ///
  /// In fr, this message translates to:
  /// **'À propos de Ka7'**
  String get aboutTitle;

  /// No description provided for @aboutMadeBy.
  ///
  /// In fr, this message translates to:
  /// **'Développé par Rakoto Ketrika'**
  String get aboutMadeBy;

  /// No description provided for @aboutTagline.
  ///
  /// In fr, this message translates to:
  /// **'Tes vidéos et ta musique, en fichiers propres que tu gardes.'**
  String get aboutTagline;

  /// No description provided for @aboutPrivate.
  ///
  /// In fr, this message translates to:
  /// **'Tout reste sur ton appareil : aucun compte, aucune publicité, aucun suivi.'**
  String get aboutPrivate;

  /// No description provided for @aboutDescription.
  ///
  /// In fr, this message translates to:
  /// **'Ka7 transforme des vidéos YouTube en fichiers MP3, M4A ou MP4 que tu gardes pour toujours, même sans connexion. Une vidéo, une playlist entière ou toute une chaîne : tu colles, tu vérifies, Ka7 s\'occupe du reste.'**
  String get aboutDescription;

  /// No description provided for @aboutFeatures.
  ///
  /// In fr, this message translates to:
  /// **'Ce que fait Ka7'**
  String get aboutFeatures;

  /// No description provided for @featureAddTitle.
  ///
  /// In fr, this message translates to:
  /// **'Ajoute de toutes les façons'**
  String get featureAddTitle;

  /// No description provided for @featureAddBody.
  ///
  /// In fr, this message translates to:
  /// **'Colle un ou plusieurs liens (vidéo, playlist, chaîne, mix), cherche directement sur YouTube, importe un fichier .txt, glisse un lien sur la fenêtre ou partage-le depuis l\'app YouTube.'**
  String get featureAddBody;

  /// No description provided for @featurePreviewTitle.
  ///
  /// In fr, this message translates to:
  /// **'Vérifie avant de télécharger'**
  String get featurePreviewTitle;

  /// No description provided for @featurePreviewBody.
  ///
  /// In fr, this message translates to:
  /// **'L\'aperçu montre chaque titre avec sa miniature, sa durée et sa date. Coche ce que tu veux, filtre une longue liste, et ce que tu as déjà est marqué « Déjà là ».'**
  String get featurePreviewBody;

  /// No description provided for @featureFormatTitle.
  ///
  /// In fr, this message translates to:
  /// **'Choisis le format et la qualité'**
  String get featureFormatTitle;

  /// No description provided for @featureFormatBody.
  ///
  /// In fr, this message translates to:
  /// **'MP3 pour la musique, M4A pour le son d\'origine, MP4 pour la vidéo. Qualité au choix : de 128 à 320 kbit/s, de 480p à la meilleure image.'**
  String get featureFormatBody;

  /// No description provided for @featureFilesTitle.
  ///
  /// In fr, this message translates to:
  /// **'Des fichiers propres et rangés'**
  String get featureFilesTitle;

  /// No description provided for @featureFilesBody.
  ///
  /// In fr, this message translates to:
  /// **'Titre, artiste, album, numéro de piste et pochette dans chaque MP3. Rangés par playlist ou par artiste, dans le dossier de ton choix.'**
  String get featureFilesBody;

  /// No description provided for @featureQueueTitle.
  ///
  /// In fr, this message translates to:
  /// **'Suis la file'**
  String get featureQueueTitle;

  /// No description provided for @featureQueueBody.
  ///
  /// In fr, this message translates to:
  /// **'Plusieurs titres à la fois, avec la progression et la vitesse. Annule ou réessaie un titre, reprends une file interrompue, et reçois une notification à la fin.'**
  String get featureQueueBody;

  /// No description provided for @featureLibraryTitle.
  ///
  /// In fr, this message translates to:
  /// **'Retrouve tout dans l\'Historique'**
  String get featureLibraryTitle;

  /// No description provided for @featureLibraryBody.
  ///
  /// In fr, this message translates to:
  /// **'L\'historique jour par jour, avec recherche et filtres. Ouvre le dossier d\'un titre ou mets une playlist à jour avec ses nouveaux titres.'**
  String get featureLibraryBody;

  /// No description provided for @featureFollowTitle.
  ///
  /// In fr, this message translates to:
  /// **'Suis tes playlists et tes chaînes'**
  String get featureFollowTitle;

  /// No description provided for @featureFollowBody.
  ///
  /// In fr, this message translates to:
  /// **'Abonne-toi depuis l\'aperçu : au démarrage, Ka7 te propose leurs nouveaux titres. Il te prévient aussi quand une nouvelle version de Ka7 sort.'**
  String get featureFollowBody;

  /// No description provided for @aboutOpen.
  ///
  /// In fr, this message translates to:
  /// **'Plus d\'infos sur Ka7'**
  String get aboutOpen;

  /// No description provided for @resetFolder.
  ///
  /// In fr, this message translates to:
  /// **'Revenir au dossier par défaut'**
  String get resetFolder;

  /// No description provided for @today.
  ///
  /// In fr, this message translates to:
  /// **'Aujourd\'hui'**
  String get today;

  /// No description provided for @yesterday.
  ///
  /// In fr, this message translates to:
  /// **'Hier'**
  String get yesterday;

  /// No description provided for @filterAll.
  ///
  /// In fr, this message translates to:
  /// **'Tout · {count}'**
  String filterAll(int count);

  /// No description provided for @filterSucceeded.
  ///
  /// In fr, this message translates to:
  /// **'Réussis · {count}'**
  String filterSucceeded(int count);

  /// No description provided for @filterFailed.
  ///
  /// In fr, this message translates to:
  /// **'Échoués · {count}'**
  String filterFailed(int count);

  /// No description provided for @actions.
  ///
  /// In fr, this message translates to:
  /// **'Actions'**
  String get actions;

  /// No description provided for @pasteLinks.
  ///
  /// In fr, this message translates to:
  /// **'Coller'**
  String get pasteLinks;

  /// No description provided for @addTipLines.
  ///
  /// In fr, this message translates to:
  /// **'Un lien par ligne : vidéo, playlist, chaîne ou mix YouTube.'**
  String get addTipLines;

  /// No description provided for @addTipShare.
  ///
  /// In fr, this message translates to:
  /// **'Depuis l\'app YouTube : Partager → Ka7.'**
  String get addTipShare;

  /// No description provided for @addTipDrop.
  ///
  /// In fr, this message translates to:
  /// **'Glisse des liens ou un fichier .txt sur la fenêtre.'**
  String get addTipDrop;

  /// No description provided for @addTipImport.
  ///
  /// In fr, this message translates to:
  /// **'Ou importe une liste de liens depuis un fichier .txt.'**
  String get addTipImport;

  /// No description provided for @recentSearches.
  ///
  /// In fr, this message translates to:
  /// **'Recherches récentes'**
  String get recentSearches;

  /// No description provided for @clearRecent.
  ///
  /// In fr, this message translates to:
  /// **'Effacer les recherches récentes'**
  String get clearRecent;

  /// No description provided for @qualityKbps.
  ///
  /// In fr, this message translates to:
  /// **'{kbps} kbit/s'**
  String qualityKbps(int kbps);

  /// No description provided for @qualityBest.
  ///
  /// In fr, this message translates to:
  /// **'Max'**
  String get qualityBest;

  /// No description provided for @qualityOriginal.
  ///
  /// In fr, this message translates to:
  /// **'Audio d\'origine, sans réencodage'**
  String get qualityOriginal;

  /// No description provided for @settingsQuality.
  ///
  /// In fr, this message translates to:
  /// **'Qualité'**
  String get settingsQuality;

  /// No description provided for @settingsQualityHelp.
  ///
  /// In fr, this message translates to:
  /// **'Choisie d\'avance dans l\'aperçu. Au-delà de 192 kbit/s, un MP3 tiré de YouTube ne sonne guère mieux, il pèse juste plus lourd.'**
  String get settingsQualityHelp;

  /// No description provided for @entriesForgotten.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, one{{count} titre oublié} other{{count} titres oubliés}}'**
  String entriesForgotten(int count);

  /// No description provided for @entryForgotten.
  ///
  /// In fr, this message translates to:
  /// **'« {title} » oublié'**
  String entryForgotten(String title);

  /// No description provided for @backToTop.
  ///
  /// In fr, this message translates to:
  /// **'Revenir en haut'**
  String get backToTop;

  /// No description provided for @searchChannels.
  ///
  /// In fr, this message translates to:
  /// **'Chaînes'**
  String get searchChannels;

  /// No description provided for @channelLabel.
  ///
  /// In fr, this message translates to:
  /// **'Chaîne YouTube'**
  String get channelLabel;

  /// No description provided for @openOnYouTube.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrir sur YouTube'**
  String get openOnYouTube;

  /// No description provided for @filterTitles.
  ///
  /// In fr, this message translates to:
  /// **'Filtrer les titres…'**
  String get filterTitles;

  /// No description provided for @filterCount.
  ///
  /// In fr, this message translates to:
  /// **'{shown} sur {total}'**
  String filterCount(int shown, int total);

  /// No description provided for @filterNoMatch.
  ///
  /// In fr, this message translates to:
  /// **'Aucun titre ne correspond.'**
  String get filterNoMatch;

  /// No description provided for @loadMore.
  ///
  /// In fr, this message translates to:
  /// **'Charger la suite'**
  String get loadMore;

  /// No description provided for @loadingMore.
  ///
  /// In fr, this message translates to:
  /// **'Chargement de la suite…'**
  String get loadingMore;

  /// No description provided for @channelCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, one{Chaîne YouTube · {count} titre} other{Chaîne YouTube · {count} titres}}'**
  String channelCount(int count);

  /// No description provided for @ageToday.
  ///
  /// In fr, this message translates to:
  /// **'aujourd\'hui'**
  String get ageToday;

  /// No description provided for @ageDays.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, one{il y a {count} jour} other{il y a {count} jours}}'**
  String ageDays(int count);

  /// No description provided for @ageWeeks.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, one{il y a {count} semaine} other{il y a {count} semaines}}'**
  String ageWeeks(int count);

  /// No description provided for @ageMonths.
  ///
  /// In fr, this message translates to:
  /// **'il y a {count} mois'**
  String ageMonths(int count);

  /// No description provided for @ageYears.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, one{il y a {count} an} other{il y a {count} ans}}'**
  String ageYears(int count);

  /// No description provided for @settingsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Réglages'**
  String get settingsTitle;

  /// No description provided for @settingsLanguage.
  ///
  /// In fr, this message translates to:
  /// **'Langue'**
  String get settingsLanguage;

  /// No description provided for @languageSystem.
  ///
  /// In fr, this message translates to:
  /// **'Système'**
  String get languageSystem;

  /// No description provided for @folderMusic.
  ///
  /// In fr, this message translates to:
  /// **'Dossier de la musique (MP3)'**
  String get folderMusic;

  /// No description provided for @folderVideos.
  ///
  /// In fr, this message translates to:
  /// **'Dossier des vidéos (MP4)'**
  String get folderVideos;

  /// No description provided for @changeMusicFolder.
  ///
  /// In fr, this message translates to:
  /// **'Changer le dossier de la musique'**
  String get changeMusicFolder;

  /// No description provided for @changeVideosFolder.
  ///
  /// In fr, this message translates to:
  /// **'Changer le dossier des vidéos'**
  String get changeVideosFolder;

  /// No description provided for @addTitle.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter'**
  String get addTitle;

  /// No description provided for @addHint.
  ///
  /// In fr, this message translates to:
  /// **'Colle des liens, des ID ou une liste : un par ligne, ou séparés par des espaces.'**
  String get addHint;

  /// No description provided for @previewTitle.
  ///
  /// In fr, this message translates to:
  /// **'Aperçu'**
  String get previewTitle;

  /// No description provided for @engineSize.
  ///
  /// In fr, this message translates to:
  /// **'Environ 180 Mo à télécharger, une seule fois.'**
  String get engineSize;

  /// No description provided for @formatM4a.
  ///
  /// In fr, this message translates to:
  /// **'M4A · d\'origine'**
  String get formatM4a;

  /// No description provided for @formatUnsupported.
  ///
  /// In fr, this message translates to:
  /// **'Format impossible sur cet appareil'**
  String get formatUnsupported;

  /// No description provided for @notificationTitle.
  ///
  /// In fr, this message translates to:
  /// **'Téléchargement'**
  String get notificationTitle;

  /// No description provided for @interruptedTitle.
  ///
  /// In fr, this message translates to:
  /// **'File interrompue'**
  String get interruptedTitle;

  /// No description provided for @interruptedBody.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, one{{count} titre n\'a pas fini la dernière fois.} other{{count} titres n\'ont pas fini la dernière fois.}}'**
  String interruptedBody(int count);

  /// No description provided for @interruptedResume.
  ///
  /// In fr, this message translates to:
  /// **'Reprendre'**
  String get interruptedResume;

  /// No description provided for @interruptedDiscard.
  ///
  /// In fr, this message translates to:
  /// **'Abandonner'**
  String get interruptedDiscard;

  /// No description provided for @dropHint.
  ///
  /// In fr, this message translates to:
  /// **'Dépose tes liens ou un fichier .txt'**
  String get dropHint;

  /// No description provided for @importFile.
  ///
  /// In fr, this message translates to:
  /// **'Importer'**
  String get importFile;

  /// No description provided for @clearLinks.
  ///
  /// In fr, this message translates to:
  /// **'Effacer'**
  String get clearLinks;

  /// No description provided for @settingsConcurrency.
  ///
  /// In fr, this message translates to:
  /// **'Téléchargements simultanés'**
  String get settingsConcurrency;

  /// No description provided for @settingsMixLimit.
  ///
  /// In fr, this message translates to:
  /// **'Mix YouTube : titres lus'**
  String get settingsMixLimit;

  /// No description provided for @updatePlaylist.
  ///
  /// In fr, this message translates to:
  /// **'Mettre à jour la playlist'**
  String get updatePlaylist;

  /// No description provided for @notifyDoneTitle.
  ///
  /// In fr, this message translates to:
  /// **'Téléchargements terminés'**
  String get notifyDoneTitle;

  /// No description provided for @settingsTheme.
  ///
  /// In fr, this message translates to:
  /// **'Thème'**
  String get settingsTheme;

  /// No description provided for @themeSystem.
  ///
  /// In fr, this message translates to:
  /// **'Système'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In fr, this message translates to:
  /// **'Clair'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In fr, this message translates to:
  /// **'Sombre'**
  String get themeDark;

  /// No description provided for @settingsMixLimitHelp.
  ///
  /// In fr, this message translates to:
  /// **'Un mix (lien qui contient « list=RD ») est une playlist sans fin que YouTube compose à partir d\'une vidéo. Ka7 n\'en lit que les premiers titres, ce nombre-ci.'**
  String get settingsMixLimitHelp;

  /// No description provided for @selectAll.
  ///
  /// In fr, this message translates to:
  /// **'Tout sélectionner'**
  String get selectAll;

  /// No description provided for @welcomeTitle1.
  ///
  /// In fr, this message translates to:
  /// **'Bienvenue dans Ka7'**
  String get welcomeTitle1;

  /// No description provided for @welcomeBody1.
  ///
  /// In fr, this message translates to:
  /// **'Ka7 enregistre YouTube comme on enregistrait une cassette : des liens deviennent des fichiers MP3 ou MP4 propres.'**
  String get welcomeBody1;

  /// No description provided for @welcomeTitle2.
  ///
  /// In fr, this message translates to:
  /// **'Ajoute de toutes les façons'**
  String get welcomeTitle2;

  /// No description provided for @welcomeBody2.
  ///
  /// In fr, this message translates to:
  /// **'Une vidéo, une playlist, une chaîne, ou juste quelques mots.'**
  String get welcomeBody2;

  /// No description provided for @welcomeTitle3.
  ///
  /// In fr, this message translates to:
  /// **'Vérifie avant de télécharger'**
  String get welcomeTitle3;

  /// No description provided for @welcomeBody3.
  ///
  /// In fr, this message translates to:
  /// **'L\'aperçu montre chaque titre avant que rien ne parte.'**
  String get welcomeBody3;

  /// No description provided for @welcomeSkip.
  ///
  /// In fr, this message translates to:
  /// **'Passer'**
  String get welcomeSkip;

  /// No description provided for @welcomeNext.
  ///
  /// In fr, this message translates to:
  /// **'Suivant'**
  String get welcomeNext;

  /// No description provided for @welcomeStart.
  ///
  /// In fr, this message translates to:
  /// **'Commencer'**
  String get welcomeStart;

  /// No description provided for @welcomePage.
  ///
  /// In fr, this message translates to:
  /// **'Page {page} sur {count}'**
  String welcomePage(int page, int count);

  /// No description provided for @kindSearch.
  ///
  /// In fr, this message translates to:
  /// **'Recherche'**
  String get kindSearch;

  /// No description provided for @detailSearch.
  ///
  /// In fr, this message translates to:
  /// **'Résultats YouTube pour « {query} »'**
  String detailSearch(String query);

  /// No description provided for @searchResults.
  ///
  /// In fr, this message translates to:
  /// **'Recherche : {query}'**
  String searchResults(String query);

  /// No description provided for @settingsLayout.
  ///
  /// In fr, this message translates to:
  /// **'Rangement des fichiers'**
  String get settingsLayout;

  /// No description provided for @layoutPlaylist.
  ///
  /// In fr, this message translates to:
  /// **'Par playlist'**
  String get layoutPlaylist;

  /// No description provided for @layoutArtist.
  ///
  /// In fr, this message translates to:
  /// **'Par artiste'**
  String get layoutArtist;

  /// No description provided for @settingsLayoutHelp.
  ///
  /// In fr, this message translates to:
  /// **'Par playlist : un dossier par playlist, titres numérotés. Par artiste : un dossier par chaîne YouTube qui a publié la vidéo.'**
  String get settingsLayoutHelp;

  /// No description provided for @cancelOne.
  ///
  /// In fr, this message translates to:
  /// **'Annuler ce titre'**
  String get cancelOne;

  /// No description provided for @modeLinks.
  ///
  /// In fr, this message translates to:
  /// **'Liens'**
  String get modeLinks;

  /// No description provided for @modeSearch.
  ///
  /// In fr, this message translates to:
  /// **'Recherche YouTube'**
  String get modeSearch;

  /// No description provided for @searchButton.
  ///
  /// In fr, this message translates to:
  /// **'Rechercher'**
  String get searchButton;

  /// No description provided for @searchHint.
  ///
  /// In fr, this message translates to:
  /// **'Artiste, titre, album…'**
  String get searchHint;

  /// No description provided for @searchFooter.
  ///
  /// In fr, this message translates to:
  /// **'20 résultats, à cocher dans l\'aperçu'**
  String get searchFooter;

  /// No description provided for @loadingLink.
  ///
  /// In fr, this message translates to:
  /// **'Lecture du lien…'**
  String get loadingLink;

  /// No description provided for @loadingSearch.
  ///
  /// In fr, this message translates to:
  /// **'Recherche de « {query} »…'**
  String loadingSearch(String query);

  /// No description provided for @searchAgain.
  ///
  /// In fr, this message translates to:
  /// **'Nouvelle recherche'**
  String get searchAgain;

  /// No description provided for @follow.
  ///
  /// In fr, this message translates to:
  /// **'Suivre'**
  String get follow;

  /// No description provided for @following.
  ///
  /// In fr, this message translates to:
  /// **'Suivi'**
  String get following;

  /// No description provided for @newsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Nouveautés'**
  String get newsTitle;

  /// No description provided for @newsShow.
  ///
  /// In fr, this message translates to:
  /// **'Voir'**
  String get newsShow;

  /// No description provided for @newsLater.
  ///
  /// In fr, this message translates to:
  /// **'Plus tard'**
  String get newsLater;

  /// No description provided for @newTracks.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, one{{count} nouveau titre} other{{count} nouveaux titres}}'**
  String newTracks(int count);

  /// No description provided for @settingsSubscriptions.
  ///
  /// In fr, this message translates to:
  /// **'Abonnements'**
  String get settingsSubscriptions;

  /// No description provided for @subscriptionsEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Aucun abonnement. Suis une playlist ou une chaîne depuis l\'aperçu : ses nouveaux titres te seront proposés au démarrage.'**
  String get subscriptionsEmpty;

  /// No description provided for @unfollow.
  ///
  /// In fr, this message translates to:
  /// **'Ne plus suivre'**
  String get unfollow;

  /// No description provided for @welcomePoint1a.
  ///
  /// In fr, this message translates to:
  /// **'MP3 tagués : titre, artiste, album, numéro de piste'**
  String get welcomePoint1a;

  /// No description provided for @welcomePoint1b.
  ///
  /// In fr, this message translates to:
  /// **'Rangés par playlist ou par artiste, bien nommés'**
  String get welcomePoint1b;

  /// No description provided for @welcomePoint1c.
  ///
  /// In fr, this message translates to:
  /// **'Tout reste sur ton appareil : aucun compte, aucun suivi'**
  String get welcomePoint1c;

  /// No description provided for @welcomePoint2a.
  ///
  /// In fr, this message translates to:
  /// **'Colle un ou plusieurs liens, même au milieu d\'un texte'**
  String get welcomePoint2a;

  /// No description provided for @welcomePoint2b.
  ///
  /// In fr, this message translates to:
  /// **'Cherche sur YouTube et coche les résultats'**
  String get welcomePoint2b;

  /// No description provided for @welcomePoint2c.
  ///
  /// In fr, this message translates to:
  /// **'Importe un fichier de liens (.txt)'**
  String get welcomePoint2c;

  /// No description provided for @welcomePoint2d.
  ///
  /// In fr, this message translates to:
  /// **'Glisse un lien ou un fichier sur la fenêtre'**
  String get welcomePoint2d;

  /// No description provided for @welcomePoint2e.
  ///
  /// In fr, this message translates to:
  /// **'Partage depuis l\'app YouTube vers Ka7'**
  String get welcomePoint2e;

  /// No description provided for @welcomePoint3a.
  ///
  /// In fr, this message translates to:
  /// **'Décoche ce que tu ne veux pas, ou tout d\'un coup'**
  String get welcomePoint3a;

  /// No description provided for @welcomePoint3b.
  ///
  /// In fr, this message translates to:
  /// **'Ce que tu as déjà est repéré : « Déjà là »'**
  String get welcomePoint3b;

  /// No description provided for @welcomePoint3c.
  ///
  /// In fr, this message translates to:
  /// **'MP3 ou MP4, plusieurs téléchargements à la fois'**
  String get welcomePoint3c;

  /// No description provided for @welcomePoint3d.
  ///
  /// In fr, this message translates to:
  /// **'Annule un titre ou toute la file, à tout moment'**
  String get welcomePoint3d;

  /// No description provided for @welcomeTitle4.
  ///
  /// In fr, this message translates to:
  /// **'Rien ne se perd'**
  String get welcomeTitle4;

  /// No description provided for @welcomeBody4.
  ///
  /// In fr, this message translates to:
  /// **'Ka7 garde la trace de tout ce qui passe.'**
  String get welcomeBody4;

  /// No description provided for @welcomePoint4a.
  ///
  /// In fr, this message translates to:
  /// **'L\'Historique retrouve chaque fichier et son dossier'**
  String get welcomePoint4a;

  /// No description provided for @welcomePoint4b.
  ///
  /// In fr, this message translates to:
  /// **'Suis une playlist : ses nouveautés te sont proposées'**
  String get welcomePoint4b;

  /// No description provided for @welcomePoint4c.
  ///
  /// In fr, this message translates to:
  /// **'Une file coupée reprend au lancement suivant'**
  String get welcomePoint4c;

  /// No description provided for @welcomePoint4d.
  ///
  /// In fr, this message translates to:
  /// **'Les échecs se relancent en un clic'**
  String get welcomePoint4d;

  /// No description provided for @welcomePrevious.
  ///
  /// In fr, this message translates to:
  /// **'Précédent'**
  String get welcomePrevious;

  /// No description provided for @welcomeSetupTitle.
  ///
  /// In fr, this message translates to:
  /// **'Avant de commencer'**
  String get welcomeSetupTitle;

  /// No description provided for @welcomeSetupBody.
  ///
  /// In fr, this message translates to:
  /// **'Choisis ta langue et l\'apparence de Ka7.'**
  String get welcomeSetupBody;

  /// No description provided for @welcomeSetupLater.
  ///
  /// In fr, this message translates to:
  /// **'Tu pourras changer ça plus tard dans Réglages.'**
  String get welcomeSetupLater;

  /// No description provided for @welcomePoint4e.
  ///
  /// In fr, this message translates to:
  /// **'Une notification te prévient quand tout est fini'**
  String get welcomePoint4e;

  /// No description provided for @engineChecking.
  ///
  /// In fr, this message translates to:
  /// **'Préparation du moteur…'**
  String get engineChecking;

  /// No description provided for @close.
  ///
  /// In fr, this message translates to:
  /// **'Fermer'**
  String get close;

  /// No description provided for @updateAvailable.
  ///
  /// In fr, this message translates to:
  /// **'Ka7 {version} est disponible'**
  String updateAvailable(String version);

  /// No description provided for @updateCurrent.
  ///
  /// In fr, this message translates to:
  /// **'Tu as la {version}.'**
  String updateCurrent(String version);

  /// No description provided for @updateDownload.
  ///
  /// In fr, this message translates to:
  /// **'Télécharger la mise à jour'**
  String get updateDownload;

  /// No description provided for @playerPlay.
  ///
  /// In fr, this message translates to:
  /// **'Lire'**
  String get playerPlay;

  /// No description provided for @playerPause.
  ///
  /// In fr, this message translates to:
  /// **'Pause'**
  String get playerPause;

  /// No description provided for @playerStop.
  ///
  /// In fr, this message translates to:
  /// **'Arrêter'**
  String get playerStop;

  /// No description provided for @playerNext.
  ///
  /// In fr, this message translates to:
  /// **'Suivant'**
  String get playerNext;

  /// No description provided for @playerPrevious.
  ///
  /// In fr, this message translates to:
  /// **'Précédent'**
  String get playerPrevious;

  /// No description provided for @playerForward.
  ///
  /// In fr, this message translates to:
  /// **'Avancer de 10 s'**
  String get playerForward;

  /// No description provided for @playerBack.
  ///
  /// In fr, this message translates to:
  /// **'Reculer de 10 s'**
  String get playerBack;

  /// No description provided for @playerRepeatOff.
  ///
  /// In fr, this message translates to:
  /// **'Répéter : non'**
  String get playerRepeatOff;

  /// No description provided for @playerRepeatAll.
  ///
  /// In fr, this message translates to:
  /// **'Répéter la liste'**
  String get playerRepeatAll;

  /// No description provided for @playerRepeatOne.
  ///
  /// In fr, this message translates to:
  /// **'Répéter ce titre'**
  String get playerRepeatOne;

  /// No description provided for @playerShuffle.
  ///
  /// In fr, this message translates to:
  /// **'Lecture aléatoire'**
  String get playerShuffle;

  /// No description provided for @playerClose.
  ///
  /// In fr, this message translates to:
  /// **'Fermer le lecteur'**
  String get playerClose;

  /// No description provided for @playerOpen.
  ///
  /// In fr, this message translates to:
  /// **'Ouvrir le lecteur'**
  String get playerOpen;

  /// No description provided for @playerQueue.
  ///
  /// In fr, this message translates to:
  /// **'File de lecture'**
  String get playerQueue;

  /// No description provided for @playerNowPlaying.
  ///
  /// In fr, this message translates to:
  /// **'En cours de lecture'**
  String get playerNowPlaying;

  /// No description provided for @playerRemoveFromQueue.
  ///
  /// In fr, this message translates to:
  /// **'Retirer de la file de lecture'**
  String get playerRemoveFromQueue;

  /// No description provided for @playerMissingFile.
  ///
  /// In fr, this message translates to:
  /// **'Fichier introuvable : déplacé ou supprimé'**
  String get playerMissingFile;

  /// No description provided for @playerOffline.
  ///
  /// In fr, this message translates to:
  /// **'Lecture en ligne impossible : pas de réseau'**
  String get playerOffline;

  /// No description provided for @playerUnavailable.
  ///
  /// In fr, this message translates to:
  /// **'Ce titre ne peut pas être lu'**
  String get playerUnavailable;

  /// No description provided for @playerLoading.
  ///
  /// In fr, this message translates to:
  /// **'Chargement…'**
  String get playerLoading;

  /// No description provided for @playerMissingBadge.
  ///
  /// In fr, this message translates to:
  /// **'Introuvable'**
  String get playerMissingBadge;

  /// No description provided for @playNext.
  ///
  /// In fr, this message translates to:
  /// **'Lire ensuite'**
  String get playNext;

  /// No description provided for @enqueue.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter à la file de lecture'**
  String get enqueue;

  /// No description provided for @addToPlaylist.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter à une liste…'**
  String get addToPlaylist;

  /// No description provided for @playAll.
  ///
  /// In fr, this message translates to:
  /// **'Tout lire'**
  String get playAll;

  /// No description provided for @shuffleAll.
  ///
  /// In fr, this message translates to:
  /// **'Lecture aléatoire'**
  String get shuffleAll;

  /// No description provided for @playlistsTitle.
  ///
  /// In fr, this message translates to:
  /// **'Listes de lecture'**
  String get playlistsTitle;

  /// No description provided for @playlistsOpen.
  ///
  /// In fr, this message translates to:
  /// **'Mes listes'**
  String get playlistsOpen;

  /// No description provided for @newPlaylist.
  ///
  /// In fr, this message translates to:
  /// **'Nouvelle liste'**
  String get newPlaylist;

  /// No description provided for @playlistName.
  ///
  /// In fr, this message translates to:
  /// **'Nom de la liste'**
  String get playlistName;

  /// No description provided for @createButton.
  ///
  /// In fr, this message translates to:
  /// **'Créer'**
  String get createButton;

  /// No description provided for @saveButton.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrer'**
  String get saveButton;

  /// No description provided for @renamePlaylist.
  ///
  /// In fr, this message translates to:
  /// **'Renommer'**
  String get renamePlaylist;

  /// No description provided for @deletePlaylist.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer la liste'**
  String get deletePlaylist;

  /// No description provided for @deletePlaylistTitle.
  ///
  /// In fr, this message translates to:
  /// **'Supprimer « {name} » ?'**
  String deletePlaylistTitle(String name);

  /// No description provided for @deletePlaylistBody.
  ///
  /// In fr, this message translates to:
  /// **'Seule la liste disparaît : les fichiers restent.'**
  String get deletePlaylistBody;

  /// No description provided for @playlistsEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Aucune liste pour l\'instant. Crée-en une, puis ajoute-y des titres depuis Titres, menu ⋮.'**
  String get playlistsEmpty;

  /// No description provided for @playlistEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Liste vide : ajoute des titres avec le bouton « Ajouter des titres » ou depuis Titres, menu ⋮ « Ajouter à une liste… ».'**
  String get playlistEmpty;

  /// No description provided for @addedToPlaylist.
  ///
  /// In fr, this message translates to:
  /// **'Ajouté à « {name} »'**
  String addedToPlaylist(String name);

  /// No description provided for @addTracks.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter des titres'**
  String get addTracks;

  /// No description provided for @addTracksTitle.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter à la liste'**
  String get addTracksTitle;

  /// No description provided for @addTracksLibrary.
  ///
  /// In fr, this message translates to:
  /// **'Musique'**
  String get addTracksLibrary;

  /// No description provided for @addTracksFolder.
  ///
  /// In fr, this message translates to:
  /// **'Dossier'**
  String get addTracksFolder;

  /// No description provided for @addTracksChooseFolder.
  ///
  /// In fr, this message translates to:
  /// **'Choisir un dossier…'**
  String get addTracksChooseFolder;

  /// No description provided for @addTracksNone.
  ///
  /// In fr, this message translates to:
  /// **'Aucun autre titre à ajouter.'**
  String get addTracksNone;

  /// No description provided for @addTracksButton.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, =0{Ajouter} one{Ajouter {count} titre} other{Ajouter {count} titres}}'**
  String addTracksButton(int count);

  /// No description provided for @removeFromPlaylist.
  ///
  /// In fr, this message translates to:
  /// **'Retirer de la liste'**
  String get removeFromPlaylist;

  /// No description provided for @playlistActions.
  ///
  /// In fr, this message translates to:
  /// **'Actions de la liste'**
  String get playlistActions;

  /// No description provided for @listenOnline.
  ///
  /// In fr, this message translates to:
  /// **'Écouter avant de télécharger'**
  String get listenOnline;

  /// No description provided for @watchOnline.
  ///
  /// In fr, this message translates to:
  /// **'Regarder avant de télécharger'**
  String get watchOnline;

  /// No description provided for @playerTitles.
  ///
  /// In fr, this message translates to:
  /// **'Titres · {count}'**
  String playerTitles(int count);

  /// No description provided for @playerLists.
  ///
  /// In fr, this message translates to:
  /// **'Listes · {count}'**
  String playerLists(int count);

  /// No description provided for @playerEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Rien à écouter pour l\'instant : les titres téléchargés arrivent ici, prêts à lire sans réseau.'**
  String get playerEmpty;

  /// No description provided for @playerSearch.
  ///
  /// In fr, this message translates to:
  /// **'Chercher un titre'**
  String get playerSearch;

  /// No description provided for @filterAudio.
  ///
  /// In fr, this message translates to:
  /// **'Audio · {count}'**
  String filterAudio(int count);

  /// No description provided for @filterVideo.
  ///
  /// In fr, this message translates to:
  /// **'Vidéo · {count}'**
  String filterVideo(int count);

  /// No description provided for @exportPlaylist.
  ///
  /// In fr, this message translates to:
  /// **'Exporter (.m3u8)'**
  String get exportPlaylist;

  /// No description provided for @importPlaylist.
  ///
  /// In fr, this message translates to:
  /// **'Importer une liste'**
  String get importPlaylist;

  /// No description provided for @exportAll.
  ///
  /// In fr, this message translates to:
  /// **'Tout exporter'**
  String get exportAll;

  /// No description provided for @playlistSaved.
  ///
  /// In fr, this message translates to:
  /// **'Liste enregistrée : {where}'**
  String playlistSaved(String where);

  /// No description provided for @playlistsSaved.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, one{{count} liste enregistrée} other{{count} listes enregistrées}} dans {where}'**
  String playlistsSaved(int count, String where);

  /// No description provided for @exportAbsolute.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, one{{count} titre garde son chemin complet (carte SD ou hors de Musique) : il ne suivra pas une copie.} other{{count} titres gardent leur chemin complet (carte SD ou hors de Musique) : ils ne suivront pas une copie.}}'**
  String exportAbsolute(int count);

  /// No description provided for @tracksNotFound.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, one{{count} titre introuvable, laissé de côté.} other{{count} titres introuvables, laissés de côté.}}'**
  String tracksNotFound(int count);

  /// No description provided for @playlistImported.
  ///
  /// In fr, this message translates to:
  /// **'« {name} » importée : {count, plural, one{{count} titre} other{{count} titres}}.'**
  String playlistImported(String name, int count);

  /// No description provided for @importNothingFound.
  ///
  /// In fr, this message translates to:
  /// **'Aucun titre de cette liste n\'est sur cet appareil.'**
  String get importNothingFound;

  /// No description provided for @playlistSaveFailed.
  ///
  /// In fr, this message translates to:
  /// **'Impossible d\'enregistrer la liste.'**
  String get playlistSaveFailed;

  /// No description provided for @playlistReadFailed.
  ///
  /// In fr, this message translates to:
  /// **'Impossible de lire ce fichier.'**
  String get playlistReadFailed;

  /// No description provided for @addTracksTo.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter à « {name} »'**
  String addTracksTo(String name);

  /// No description provided for @searchMusic.
  ///
  /// In fr, this message translates to:
  /// **'Chercher un titre, un artiste, un album'**
  String get searchMusic;

  /// No description provided for @playerNoMatch.
  ///
  /// In fr, this message translates to:
  /// **'Aucun titre ne correspond.'**
  String get playerNoMatch;

  /// No description provided for @reorderListsHint.
  ///
  /// In fr, this message translates to:
  /// **'Maintiens une liste puis fais-la glisser pour changer l\'ordre.'**
  String get reorderListsHint;

  /// No description provided for @reorderTracksHint.
  ///
  /// In fr, this message translates to:
  /// **'Maintiens un titre puis fais-le glisser pour changer l\'ordre.'**
  String get reorderTracksHint;

  /// No description provided for @musicSearchArtists.
  ///
  /// In fr, this message translates to:
  /// **'Chercher un artiste'**
  String get musicSearchArtists;

  /// No description provided for @musicSearchAlbums.
  ///
  /// In fr, this message translates to:
  /// **'Chercher un album ou un artiste'**
  String get musicSearchAlbums;

  /// No description provided for @musicNoArtistMatch.
  ///
  /// In fr, this message translates to:
  /// **'Aucun artiste ne correspond.'**
  String get musicNoArtistMatch;

  /// No description provided for @musicNoAlbumMatch.
  ///
  /// In fr, this message translates to:
  /// **'Aucun album ne correspond.'**
  String get musicNoAlbumMatch;

  /// No description provided for @addFolder.
  ///
  /// In fr, this message translates to:
  /// **'Ajouter un dossier'**
  String get addFolder;

  /// No description provided for @folderEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Aucun fichier à lire dans ce dossier : vide, déplacé, ou plus accessible.'**
  String get folderEmpty;

  /// No description provided for @playerNotificationChannel.
  ///
  /// In fr, this message translates to:
  /// **'Lecture'**
  String get playerNotificationChannel;

  /// No description provided for @playerFullscreen.
  ///
  /// In fr, this message translates to:
  /// **'Plein écran'**
  String get playerFullscreen;

  /// No description provided for @playerExitFullscreen.
  ///
  /// In fr, this message translates to:
  /// **'Quitter le plein écran'**
  String get playerExitFullscreen;

  /// No description provided for @navMusic.
  ///
  /// In fr, this message translates to:
  /// **'Musique'**
  String get navMusic;

  /// No description provided for @navHistory.
  ///
  /// In fr, this message translates to:
  /// **'Historique'**
  String get navHistory;

  /// No description provided for @historyTitle.
  ///
  /// In fr, this message translates to:
  /// **'Historique'**
  String get historyTitle;

  /// No description provided for @musicArtists.
  ///
  /// In fr, this message translates to:
  /// **'Artistes'**
  String get musicArtists;

  /// No description provided for @musicAlbums.
  ///
  /// In fr, this message translates to:
  /// **'Albums'**
  String get musicAlbums;

  /// No description provided for @unknownArtist.
  ///
  /// In fr, this message translates to:
  /// **'Artiste inconnu'**
  String get unknownArtist;

  /// No description provided for @albumNoName.
  ///
  /// In fr, this message translates to:
  /// **'Album sans nom'**
  String get albumNoName;

  /// No description provided for @musicTracks.
  ///
  /// In fr, this message translates to:
  /// **'Titres'**
  String get musicTracks;

  /// No description provided for @musicArtistsCount.
  ///
  /// In fr, this message translates to:
  /// **'Artistes · {count}'**
  String musicArtistsCount(int count);

  /// No description provided for @musicAlbumsCount.
  ///
  /// In fr, this message translates to:
  /// **'Albums · {count}'**
  String musicAlbumsCount(int count);

  /// No description provided for @artistCounts.
  ///
  /// In fr, this message translates to:
  /// **'{albums, plural, one{{albums} album} other{{albums} albums}} · {tracks, plural, one{{tracks} titre} other{{tracks} titres}}'**
  String artistCounts(int albums, int tracks);

  /// No description provided for @musicAccess.
  ///
  /// In fr, this message translates to:
  /// **'Accès à la musique'**
  String get musicAccess;

  /// No description provided for @musicAccessDenied.
  ///
  /// In fr, this message translates to:
  /// **'Accès refusé'**
  String get musicAccessDenied;

  /// No description provided for @musicAccessGranted.
  ///
  /// In fr, this message translates to:
  /// **'Accès autorisé'**
  String get musicAccessGranted;

  /// No description provided for @musicAccessHelp.
  ///
  /// In fr, this message translates to:
  /// **'Sans accès, Musique ne montre que les titres téléchargés avec Ka7.'**
  String get musicAccessHelp;

  /// No description provided for @allowButton.
  ///
  /// In fr, this message translates to:
  /// **'Autoriser'**
  String get allowButton;

  /// No description provided for @removeMusicFolder.
  ///
  /// In fr, this message translates to:
  /// **'Retirer ce dossier'**
  String get removeMusicFolder;

  /// No description provided for @noMusicAccessTitle.
  ///
  /// In fr, this message translates to:
  /// **'Ka7 n\'a pas accès à ta musique'**
  String get noMusicAccessTitle;

  /// No description provided for @noMusicAccessBody.
  ///
  /// In fr, this message translates to:
  /// **'Autorise l\'accès pour retrouver ici toute la musique de l\'appareil. En attendant, voici les titres téléchargés avec Ka7.'**
  String get noMusicAccessBody;

  /// No description provided for @allowMusicAccess.
  ///
  /// In fr, this message translates to:
  /// **'Autoriser l\'accès'**
  String get allowMusicAccess;

  /// No description provided for @musicNoneFound.
  ///
  /// In fr, this message translates to:
  /// **'Aucune musique trouvée sur l\'appareil. Télécharge des titres depuis Ajouter : ils arriveront ici.'**
  String get musicNoneFound;

  /// No description provided for @autoMostPlayed.
  ///
  /// In fr, this message translates to:
  /// **'Les plus écoutés'**
  String get autoMostPlayed;

  /// No description provided for @autoRecentlyAdded.
  ///
  /// In fr, this message translates to:
  /// **'Ajoutés récemment'**
  String get autoRecentlyAdded;

  /// No description provided for @autoRecentlyPlayed.
  ///
  /// In fr, this message translates to:
  /// **'Écoutés récemment'**
  String get autoRecentlyPlayed;

  /// No description provided for @autoMostPlayedEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Écoute de la musique : les titres que tu écoutes le plus arriveront ici.'**
  String get autoMostPlayedEmpty;

  /// No description provided for @autoRecentlyAddedEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Aucun titre ajouté ces 30 derniers jours.'**
  String get autoRecentlyAddedEmpty;

  /// No description provided for @autoRecentlyPlayedEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Écoute de la musique : les derniers titres écoutés arriveront ici.'**
  String get autoRecentlyPlayedEmpty;

  /// No description provided for @playCount.
  ///
  /// In fr, this message translates to:
  /// **'{count, plural, one{{count} écoute} other{{count} écoutes}}'**
  String playCount(int count);

  /// No description provided for @editTags.
  ///
  /// In fr, this message translates to:
  /// **'Modifier les infos'**
  String get editTags;

  /// No description provided for @openAlbum.
  ///
  /// In fr, this message translates to:
  /// **'Voir l\'album'**
  String get openAlbum;

  /// No description provided for @openArtist.
  ///
  /// In fr, this message translates to:
  /// **'Voir l\'artiste'**
  String get openArtist;

  /// No description provided for @changeCover.
  ///
  /// In fr, this message translates to:
  /// **'Changer la pochette'**
  String get changeCover;

  /// No description provided for @removeCover.
  ///
  /// In fr, this message translates to:
  /// **'Retirer la pochette'**
  String get removeCover;

  /// No description provided for @tagTitle.
  ///
  /// In fr, this message translates to:
  /// **'Titre'**
  String get tagTitle;

  /// No description provided for @tagArtist.
  ///
  /// In fr, this message translates to:
  /// **'Artiste'**
  String get tagArtist;

  /// No description provided for @tagAlbum.
  ///
  /// In fr, this message translates to:
  /// **'Album'**
  String get tagAlbum;

  /// No description provided for @tagTrackNumber.
  ///
  /// In fr, this message translates to:
  /// **'N° de piste'**
  String get tagTrackNumber;

  /// No description provided for @tagYear.
  ///
  /// In fr, this message translates to:
  /// **'Année'**
  String get tagYear;

  /// No description provided for @tagsFile.
  ///
  /// In fr, this message translates to:
  /// **'Fichier'**
  String get tagsFile;

  /// No description provided for @tagsFormat.
  ///
  /// In fr, this message translates to:
  /// **'Format'**
  String get tagsFormat;

  /// No description provided for @tagsSaving.
  ///
  /// In fr, this message translates to:
  /// **'Enregistrement…'**
  String get tagsSaving;

  /// No description provided for @tagsTitleEmpty.
  ///
  /// In fr, this message translates to:
  /// **'Le titre ne peut pas être vide.'**
  String get tagsTitleEmpty;

  /// No description provided for @tagsNotANumber.
  ///
  /// In fr, this message translates to:
  /// **'Un nombre, sans lettres.'**
  String get tagsNotANumber;

  /// No description provided for @tagsAndroidNote.
  ///
  /// In fr, this message translates to:
  /// **'Android te demandera d\'autoriser Ka7 à modifier ce fichier s\'il vient d\'une autre app.'**
  String get tagsAndroidNote;

  /// No description provided for @tagsFormatUnsupported.
  ///
  /// In fr, this message translates to:
  /// **'Ka7 ne sait pas modifier les infos de ce format de fichier.'**
  String get tagsFormatUnsupported;

  /// No description provided for @tagsFileMissing.
  ///
  /// In fr, this message translates to:
  /// **'Le fichier n\'est plus là.'**
  String get tagsFileMissing;

  /// No description provided for @tagsPermissionDenied.
  ///
  /// In fr, this message translates to:
  /// **'Accès refusé : Android n\'a pas laissé Ka7 modifier ce fichier.'**
  String get tagsPermissionDenied;

  /// No description provided for @tagsVerifyFailed.
  ///
  /// In fr, this message translates to:
  /// **'L\'écriture n\'a pas pu être vérifiée.'**
  String get tagsVerifyFailed;

  /// No description provided for @tagsToolMissing.
  ///
  /// In fr, this message translates to:
  /// **'Ka7 n\'est pas encore prêt à modifier les fichiers. Relance Ka7, puis réessaie.'**
  String get tagsToolMissing;

  /// No description provided for @tagsUnknown.
  ///
  /// In fr, this message translates to:
  /// **'Les infos n\'ont pas pu être enregistrées.'**
  String get tagsUnknown;

  /// No description provided for @tagsFileKept.
  ///
  /// In fr, this message translates to:
  /// **'Le fichier n\'a pas été modifié.'**
  String get tagsFileKept;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'fr'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'fr':
      return AppLocalizationsFr();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
