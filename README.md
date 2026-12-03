# AutoImmo – Flutter + Supabase (voitures + immobilier)

## 1. Créer le projet Supabase
1. https://supabase.com → New project (région la plus proche, ex. Frankfurt/Paris).
2. SQL Editor → coller et exécuter `supabase/schema.sql`.
   (Projet déjà créé avec une version précédente ? Exécuter plutôt
   `supabase/migration_01_reports_and_account_deletion.sql`, `supabase/migration_02_block_users.sql` puis `supabase/migration_03_profile_privacy.sql`,
   une seule fois chacun.)
3. Authentication → Providers → Email : pour les tests, désactiver
   « Confirm email » (sinon l'utilisateur doit cliquer un lien avant de se connecter).
4. Project Settings → API : noter `Project URL` et la clé `anon public`.
   (Ne JAMAIS mettre la clé `service_role` dans l'application.)

## 2. Préparer Android et le Web

Le dépôt contient le code Flutter partagé, mais pas encore les dossiers de plateforme générés (`android/` et `web/`). À la racine du projet, générez-les une seule fois :

```bash
flutter create --platforms=android,web .
```

Le dépôt utilise `XFile` et `uploadBinary` pour que la sélection et l'envoi des photos fonctionnent sur Android et dans le navigateur.

### Android
flutter create --org dz.votrenom --project-name autoimmo --platforms=android autoimmo_app
Copier `lib/` et `pubspec.yaml` dans `autoimmo_app/`, supprimer `test/widget_test.dart`.

Ajouter dans `android/app/src/main/AndroidManifest.xml`, juste avant `<application` :
    <uses-permission android:name="android.permission.INTERNET"/>
(sans elle, l'app fonctionne en debug mais pas en release / Play Store).

### Web

```bash
flutter build web --release --dart-define-from-file=dart_defines.json
```

Publiez le contenu de `build/web/` sur un hébergeur statique HTTPS (par exemple Firebase Hosting, Netlify ou Vercel). Ajoutez ensuite le domaine public dans Supabase → Authentication → URL Configuration → Redirect URLs.

## 3. Lancer
flutter pub get
cp dart_defines.example.json dart_defines.json   # puis remplir les valeurs
flutter run --dart-define-from-file=dart_defines.json

## Structure
- `supabase/schema.sql` : tables, RLS, bucket de photos
- `lib/core/config`     : configuration Supabase (--dart-define)
- `lib/features/auth`   : connexion / inscription
- `lib/features/listings/data/listings_repository.dart` : lecture, création (upload photos), favoris
- `lib/features/listings/presentation/listing_detail_screen.dart` : détail (galerie plein écran, appel, WhatsApp)
- `lib/features/my_listings`: mes annonces (modifier, supprimer, marquer vendu)
- `lib/features/publish`: assistant de publication en 4 étapes (aussi utilisé pour modifier une annonce)
- `lib/features/home`   : accueil (recherche, filtres, favoris)
- `lib/features/profile`: onglet profil / déconnexion

## Prochaines étapes
Pagination infinie, signalement d'annonce, partage, compteur de vues,
modération (voir commentaire dans schema.sql), notifications, publication sur le Play Store.


---

# Publier sur le Google Play Store

## 1. Identité de l'application
- `applicationId` (ex. `dz.votrenom.autoimmo`) : **définitif**, non modifiable après publication.
  Il est défini par `--org` à la création, et dans `android/app/build.gradle(.kts)`.
- Nom affiché : `android:label` dans `android/app/src/main/AndroidManifest.xml`.
- Icône : les fichiers `assets/icon/icon.png` (1024×1024) et `assets/icon/icon_foreground.png`
  (symbole sur fond transparent, pour l'icône adaptative) sont déjà fournis. Ajoutez au `pubspec.yaml` :

      dev_dependencies:
        flutter_launcher_icons: ^0.14.1

      flutter_launcher_icons:
        android: true
        image_path: "assets/icon/icon.png"
        adaptive_icon_background: "#0B7A4B"
        adaptive_icon_foreground: "assets/icon/icon_foreground.png"

  puis `flutter pub get` et `dart run flutter_launcher_icons`.
- Pour la fiche Play Store : `store/assets/icon_512.png` (icône 512×512),
  `store/assets/feature_graphic_ar.png` et `feature_graphic_fr.png` (1024×500).
  Ce sont des visuels de départ : remplacez-les si vous avez un logo définitif.

## 2. Version cible Android
Google Play impose un `targetSdk` récent (API 36 pour les nouvelles applications depuis le
31 août 2026). Le `targetSdk` est fourni par Flutter : lancez `flutter upgrade`, regénérez si besoin
les fichiers Android, et vérifiez dans `android/app/build.gradle(.kts)` que `targetSdk` = `flutter.targetSdkVersion`.
La Play Console signale un problème dès l'envoi si la cible est insuffisante.

## 3. Clé de signature (upload key)

    keytool -genkey -v -keystore ~/upload-keystore.jks -storetype JKS \
            -keyalg RSA -keysize 2048 -validity 10000 -alias upload

Sauvegardez ce fichier et ses mots de passe dans un endroit sûr (hors du dépôt Git).
Créez `android/key.properties` :

    storePassword=...
    keyPassword=...
    keyAlias=upload
    storeFile=/chemin/complet/vers/upload-keystore.jks

Ajoutez à `.gitignore` : `android/key.properties`, `*.jks`, `dart_defines.json`.

### android/app/build.gradle.kts (Kotlin DSL, projets récents)

    import java.util.Properties
    import java.io.FileInputStream

    val keystoreProperties = Properties()
    val keystorePropertiesFile = rootProject.file("key.properties")
    if (keystorePropertiesFile.exists()) {
        keystoreProperties.load(FileInputStream(keystorePropertiesFile))
    }

    android {
        // ... (existant)
        signingConfigs {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = keystoreProperties["storeFile"]?.let { file(it) }
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
        buildTypes {
            release {
                signingConfig = signingConfigs.getByName("release")
            }
        }
    }

### android/app/build.gradle (Groovy, anciens projets)

    def keystoreProperties = new Properties()
    def keystorePropertiesFile = rootProject.file('key.properties')
    if (keystorePropertiesFile.exists()) {
        keystoreProperties.load(new FileInputStream(keystorePropertiesFile))
    }

    android {
        signingConfigs {
            release {
                keyAlias keystoreProperties['keyAlias']
                keyPassword keystoreProperties['keyPassword']
                storeFile keystoreProperties['storeFile'] ? file(keystoreProperties['storeFile']) : null
                storePassword keystoreProperties['storePassword']
            }
        }
        buildTypes {
            release {
                signingConfig signingConfigs.release
            }
        }
    }

## 4. Construire le fichier AAB

    flutter build appbundle --release --dart-define-from-file=dart_defines.json

Résultat : `build/app/outputs/bundle/release/app-release.aab`.
À chaque nouvel envoi, incrémentez le numéro après le `+` dans `version:` du `pubspec.yaml`
(ex. `0.1.0+2`).

## 5. Play Console
1. Créer l'application → langue par défaut, nom, type « Application », gratuite.
2. Remplir la fiche : voir `store/store_listing.md`.
3. Héberger `store/privacy-policy.html` et `store/delete-account.html` (après avoir rempli les
   [[CHAMPS]]) sur un site public (GitHub Pages, Netlify, etc.), puis renseigner les deux URL
   (Politique de confidentialité, Sécurité des données → suppression de compte).
4. Remplir : Sécurité des données, Classification du contenu, Public cible, Accès à l'application
   (compte de test), Publicités = non.
5. Envoyer l'AAB d'abord en **test interne** pour vérifier l'installation.
6. Compte développeur personnel créé après le 13 novembre 2023 : lancer un **test fermé** avec au
   moins 12 testeurs inscrits en continu pendant 14 jours, puis demander l'accès à la production.
