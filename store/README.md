# Fiche boutique de Ka7 (APKPure, Uptodown)

## Textes

Par langue (`fr/`, `en/`) :

- `short-description.txt` : description courte, 80 caractères au plus.
- `full-description.txt` : description longue, 4000 caractères au plus. Elle commence par la musique ; le téléchargement vient ensuite.
- `whats-new.txt` : nouveautés de la 1.0, 500 caractères au plus.

Ces règles sont vérifiées par `app/test/store_listing_test.dart` (dans `tool/check.sh`) :

- les longueurs ;
- la musique d'abord ;
- aucun nom d'outil ni de site vidéo ;
- le crédit de la musique des captures.

## Captures

```bash
cd app && KA7_STORE_SHOTS=../dist/store fvm flutter test tool/screenshots/store_shots_test.dart
```

Le résultat va dans `dist/store/<langue>/`, en six écrans, dans cet ordre :

1. `01-library` : bibliothèque ;
2. `02-album` : album ;
3. `03-player` : lecteur ;
4. `04-edit-info` : éditeur ;
5. `05-most-played` : listes automatiques ;
6. `06-download` : téléchargement.

Format des fichiers :

- téléphone, 1080 × 2040 ;
- PNG 24 bits (RVB, sans couche alpha), encodé par `tool/screenshots/png24.dart` ;
- rapport des côtés 1,89, sous la limite de 2.

Le test vérifie chaque fichier qu'il écrit.

Musique montrée, libre de droits :

- **Kevin MacLeod** (incompetech.com), licence Creative Commons Attribution 4.0 : Monkeys Spinning Monkeys, Sneaky Snitch, Carefree, Fluffing a Duck, Local Forecast - Elevator, Wallpaper, Investigations, Scheming Weasel (faster version), Pixel Peeker Polka - faster, Cipher, Merry Go.
- **Musopen**, domaine public : Beethoven, Chopin, Satie, Bach.

Il n'y a aucune image de YouTube ni d'un tiers. Les pochettes sont des tuiles neutres, car Ka7 n'affiche pas encore les pochettes de la musique de l'appareil. Une fois le chargement des pochettes en place, refaire les captures avec des pochettes faites pour l'occasion.

Le crédit est écrit à la fin de chaque description longue.
