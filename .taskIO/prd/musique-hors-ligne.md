# Ka7 1.0 : app de musique hors ligne (bibliothèque, listes automatiques, éditeur de tags, version boutique)

## Contexte

Uptodown a refusé Ka7 (décembre 2026) pour « normes de qualité minimales » :
l'app ressemble à un téléchargeur YouTube de plus, catégorie déjà pleine. Leur
premier critère est la *valeur originale*. Revoir la fiche seule ne suffit pas
(leur FAQ le dit) : il faut une version différente.

Ka7 a déjà un lecteur (section « Lecteur » : Titres = fichiers téléchargés,
Listes = listes de lecture et listes-dossiers ; `player_hub_screen.dart`), une
« Bibliothèque » qui est en fait l'historique des téléchargements
(`library_screen.dart`), et une vérification de mise à jour sur GitHub
(`fetchLatestRelease`, carte « Ka7 x.y.z est disponible »).

Maquette validée (locale, à ne pas publier) : `../ka7-maquette-musique.html`.
Plan validé : `../ka7-plan-uptodown.html`.

## Objectif

Faire de Ka7 **une app de musique hors ligne**, utile même à quelqu'un qui ne
télécharge rien : toute la musique de l'appareil rangée par artiste et album,
des listes automatiques, un éditeur de tags pour n'importe quel fichier. Le
téléchargement devient une fonction parmi d'autres. Publier le tout en **Ka7
1.0.0**, avec un APK propre aux boutiques (APKPure, Uptodown), puis soumettre de
nouveau à Uptodown.

Plateformes : Android et bureau (Linux, Windows, macOS), **mêmes écrans** que
sur téléphone (barre latérale actuelle sur bureau). iOS hors périmètre.

## Décisions (validées)

1. **Onglets** : « Lecteur » devient **« Musique »** avec 4 segments : Titres ·
   Artistes · Albums · Listes. « Bibliothèque » devient **« Historique »** (même
   écran, seul le nom change). Toujours 5 onglets.
2. **Bureau** : fait aussi, mêmes écrans que sur téléphone.
3. **Ordre et ouverture** : Musique en premier dans la barre. À l'ouverture : File
   si une file est interrompue (comme aujourd'hui), sinon Musique s'il y a de la
   musique sur l'appareil, sinon Ajouter.
4. **FLAC** : ajouter le muxer `flac` au ffmpeg Android pour pouvoir écrire ses
   tags.
5. **APK boutique** : versionCode = 9000 + numéro de build (au-dessus des APK de
   GitHub : 2000, 3000, 4000 + build).
6. **Version boutique** : option de build `--dart-define=KA7_DISTRIBUTION=store|github`
   (défaut `github`). Pas de détection de l'installateur par Android (un APK pris
   sur le site d'une boutique s'installe comme un APK de GitHub).
7. **Captures** : musique libre de droits (Pixabay Music en premier ;
   Incompetech, CC BY, citer Kevin MacLeod ; Musopen). Rien qui vienne de
   YouTube.

## Exigences

### A. Version boutique

- `KA7_DISTRIBUTION=store` : aucun appel à GitHub, jamais la carte « Ka7 x.y.z
  est disponible ». `github` (défaut) : comportement actuel.
- `tool/package_android.sh` produit en plus `dist/Ka7-<version>-store.apk` :
  un seul APK arm64-v8a + armeabi-v7a (sans x86_64), `KA7_DISTRIBUTION=store`,
  versionCode 9000 + build, signé avec la clé de publication.
- Vérifier le premier lancement de l'APK boutique sur un émulateur vierge :
  présentation, moteur prêt, recherche, téléchargement MP3, bibliothèque,
  lecture, modification d'un tag.

### B. Bibliothèque musicale

- Toute la musique de l'appareil, pas seulement celle de Ka7.
- **Android** : lecture de MediaStore (titre, artiste, album, durée, pochette,
  date d'ajout) par un canal Kotlin. Autorisation `READ_MEDIA_AUDIO` (Android
  13+) ou `READ_EXTERNAL_STORAGE` (7 à 12), demandée à la première ouverture.
  Refusée : écran « Ka7 n'a pas accès à ta musique » avec « Autoriser l'accès »,
  et seuls les titres téléchargés avec Ka7 s'affichent.
- **Bureau** : parcours du dossier Musique et des dossiers ajoutés dans
  Réglages, tags lus par le `ffprobe` déjà installé avec le moteur.
- **Index dans le store** (schéma v10) pour ouvrir la bibliothèque sans tout
  relire ; rafraîchi en arrière-plan à l'ouverture.
- **Écrans** (voir maquette) : Titres (recherche `holdsWords`, Tout lire,
  Lecture aléatoire, ligne = tuile, titre, « Artiste · Album · Format », menu ⋮),
  Artistes (liste, nombre d'albums et de titres), Albums (grille de pochettes, 2
  colonnes sur téléphone, 4 sur bureau), page d'un artiste, page d'un album
  (pochette, année, nombre de titres, durée, Tout lire, Lecture aléatoire).
- Sélecteur à 4 segments : texte seul sur téléphone (« Titres · 92 »), icônes en
  plus sur bureau.
- Onglet Listes : « Nouvelle liste » et « Ajouter un dossier » **en haut**, puis
  les listes automatiques, puis « Mes listes » (Tout lire, Lecture aléatoire,
  cartes avec poignée, comme aujourd'hui).
- Regroupements testés dans `ka7_core` : tri sans accents ni casse, nombres par
  valeur, « Artiste inconnu », « feat. », album sans nom.
- Réglages : nouvelle carte « Musique » : accès à la musique (Android, état de
  l'autorisation), dossiers analysés (bureau : `~/Musique` par défaut, ajouter,
  retirer).
- Menu ⋮ d'un titre : Lire ensuite, Ajouter à la file de lecture, Ajouter à une
  liste…, **Modifier les infos**, **Voir l'album**, **Voir l'artiste**.

### C. Listes automatiques

- Compteur d'écoutes : une écoute compte au-delà de 30 s ou de la moitié du
  titre, une seule fois par lecture (table `plays`, schéma v10).
- « Les plus écoutés » (50 titres), « Ajoutés récemment » (30 derniers jours,
  toute la bibliothèque), « Écoutés récemment » (25 titres).
- Cartes en tête de Listes, non modifiables à la main, recalculées à
  l'ouverture ; page de chaque liste (rang et nombre d'écoutes pour « Les plus
  écoutés »).

### D. Éditeur de tags

- Modifier titre, artiste, album, numéro de piste, année et pochette de
  **n'importe quel fichier** de la bibliothèque (changer la pochette depuis la
  galerie ou un fichier, la retirer).
- Écriture avec le ffmpeg déjà présent (`-c copy -metadata`, sans réencoder)
  dans un fichier temporaire, relecture (tags et durée) avant de remplacer
  l'original : ne jamais abîmer un fichier de l'utilisateur.
- **Android 11+** : un fichier qui n'appartient pas à Ka7 demande l'accord de
  l'utilisateur (`MediaStore.createWriteRequest`), réécriture par
  `ContentResolver`, nouveau scan MediaStore.
- Formats : MP3, M4A, MP4, OGG, OPUS, FLAC (muxer `flac` ajouté à
  `tool/android/build_ffmpeg.sh` ; mesurer la taille de l'APK avant et après).

### E. Fiche boutique et 1.0

- Captures refaites avec de la musique libre (`tool/screenshots` : écrans
  Musique et éditeur), dans l'ordre bibliothèque, album, lecteur, éditeur,
  listes automatiques, puis téléchargement.
- Description qui commence par la musique, téléchargement ensuite ; « What's
  new » de la 1.0.
- Version 1.0.0, notes de release, `tool/release.sh`, APK GitHub et APK
  boutique.

### Exigences communes

- TDD (rouge, vert, refactor), `tool/check.sh` au vert avant chaque fusion.
- Textes en français et en anglais (ARB), clair et sombre, cibles de 48 px,
  chaque contrôle nommé pour les lecteurs d'écran (DESIGN.md).
- Captures `tool/screenshots` mises à jour pour les nouveaux écrans.

## Organisation : deux sessions en parallèle

Deux sessions Claude Code travaillent en même temps, chacune dans sa propre
copie Git (`git worktree add ../ka7-b` pour la seconde ; y copier les fichiers
ignorés `app/android/app/src/main/jniLibs/` et `app/linux/libmpv/`).

- **Dev A** : données, Android, paquets. Propriétaire du store et des
  migrations, du Kotlin, de `main.dart`, de `player_controller.dart`, des
  scripts de paquet.
- **Dev B** : écrans, regroupements, fiche. Propriétaire de `ka7_shell.dart`,
  `player_hub_screen.dart`, `settings_screen.dart` et des nouveaux écrans.
- Fichiers communs : `app_fr.arb`, `app_en.arb`, `CLAUDE.md` (ajouts à la fin,
  rebaser souvent).
- **Contrats d'abord** : un premier ticket de Dev A pose dans `ka7_core` les
  interfaces `LibraryTrack`, `LibrarySource`, `PlayStats`, `TagWriter` et leurs
  doubles de test ; fusionné le premier jour, il permet à Dev B de construire ses
  écrans sans attendre les vraies sources.

Découpage prévu (jours) :

| Dev A | Jours | Dev B | Jours |
|---|---|---|---|
| A1 Contrats partagés | 0,5 | B1 Navigation (Musique, Historique, ouverture) | 1 |
| A2 Option `KA7_DISTRIBUTION` | 0,5 | B2 Sélecteur 4 segments, boutons de Listes en haut | 0,5 |
| A3 APK boutique | 1 | B3 Regroupements (ka7_core) | 1 |
| A4 Store schéma v10 (index + plays) | 1,5 | B4 Écrans Titres, Artistes, Albums, pages | 3 |
| A5 Source Android (MediaStore) | 2,5 | B5 Accès refusé, états vides, carte Musique des Réglages | 1 |
| A6 Index et rafraîchissement | 1 | B6 Source bureau (dossiers + ffprobe) | 1,5 |
| A7 Compteur d'écoutes | 1 | B7 Listes automatiques (écrans) | 1,5 |
| A8 Muxer `flac` Android | 0,5 | B8 Écran « Modifier les infos » et menu ⋮ | 2 |
| A9 `TagWriter` bureau | 2 | B9 Premier lancement vérifié (APK boutique) | 0,5 |
| A10 `TagWriter` Android | 2,5 | B10 Captures et fiche boutique | 1,5 |
| A11 Version 1.0.0 | 0,5 | | |

Environ 13 à 14 jours de calendrier à deux (15 à 23 jours de travail).

## Hors périmètre

- Paroles, égaliseur, minuterie de sommeil.
- iOS.
- Toute garantie d'acceptation par Uptodown.
