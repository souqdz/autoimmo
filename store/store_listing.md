# Fiche Google Play – AutoImmo (modèle)

> Remplacez le nom « AutoImmo » par votre nom définitif. Vérifiez qu'il n'imite pas
> une marque existante (le nom Play est limité à 30 caractères).

## Textes

### العربية
**الاسم (≤ 30 حرفاً):** أوتو إيمو – سيارات وعقارات

**وصف قصير (≤ 80 حرفاً):**
بيع وشراء السيارات والعقارات في كل ولايات الجزائر بسهولة

**الوصف الكامل:**
أوتو إيمو تطبيق جزائري مخصص لإعلانات السيارات والعقارات.

🚗 السيارات: ابحث حسب الماركة والسنة والمسافة والوقود وناقل الحركة.
🏠 العقارات: شقق، فيلات، أراضٍ، محلات، هياكل وبنايات، للبيع أو الكراء أو التبادل، مع تحديد نوع الوثيقة (عقد موثق، دفتر عقاري، عقد إداري).

ماذا تجد في التطبيق؟
• بحث وفلاتر حسب القسم والولاية (58 ولاية)
• نشر إعلانك في دقائق مع حتى 8 صور
• اتصال مباشر بالبائع أو عبر واتساب
• قائمة مفضلة تحتفظ بها في حسابك
• إدارة إعلاناتك: تعديل، تحديد «تم البيع»، أو حذف
• واجهة بالعربية والفرنسية
• إمكانية الإبلاغ عن أي إعلان مخالف وحظر البائعين غير المرغوب فيهم

### Français
**Nom (≤ 30 car.) :** AutoImmo – Voitures & Immo

**Description courte (≤ 80 car.) :**
Achetez et vendez voitures et biens immobiliers dans toute l'Algérie

**Description complète :**
AutoImmo est l'application algérienne dédiée aux annonces de voitures et d'immobilier.

🚗 Voitures : recherchez par marque, année, kilométrage, carburant et boîte de vitesses.
🏠 Immobilier : appartements, villas, terrains, locaux, carcasses et immeubles, à vendre, à louer ou à échanger, avec le type de document (acte notarié, livret foncier, acte administratif).

Dans l'application :
• Recherche et filtres par catégorie et wilaya (58 wilayas)
• Publication d'une annonce en quelques minutes avec jusqu'à 8 photos
• Contact direct du vendeur par téléphone ou WhatsApp
• Favoris enregistrés dans votre compte
• Gestion de vos annonces : modifier, marquer comme vendu, supprimer
• Interface en arabe et en français
• Signalement de toute annonce abusive et blocage des vendeurs indésirables

## Éléments graphiques à préparer
| Élément | Format |
|---|---|
| Icône de l'application | PNG 512 × 512 → `store/assets/icon_512.png` |
| Image de présentation (feature graphic) | 1024 × 500 → `store/assets/feature_graphic_ar.png` / `_fr.png` |
| Captures d'écran téléphone | au moins 2 (recommandé : 4 à 8) → voir `store/screenshots_plan.md` |

## Catégorie et contenu
- Catégorie : à choisir dans la Play Console (par ex. *Shopping* ou *Auto et véhicules*).
- Public cible : 18 ans et plus.
- Publicités : aucune.
- Questionnaire de classification : répondre honnêtement que les utilisateurs peuvent publier du contenu et interagir.

## Accès à l'application (App access)
Une partie de l'app exige un compte (publier, favoris). Fournissez aux examinateurs un compte de test
(e-mail + mot de passe) dans « Accès à l'application ». Créez-le à l'avance avec « Confirm email » désactivé
ou un e-mail déjà confirmé.

## Sécurité des données (Data safety) – réponses de départ à vérifier
| Donnée | Collectée | Partagée* | Obligatoire | Finalité |
|---|---|---|---|---|
| Nom | Oui | Non | Oui | Gestion du compte |
| Adresse e-mail | Oui | Non | Oui | Gestion du compte, authentification |
| Numéro de téléphone | Oui | Voir note | Oui (pour publier) | Contact entre utilisateurs |
| Photos | Oui | Voir note | Oui (pour publier) | Contenu des annonces |
| Contenu généré par l'utilisateur (annonces, signalements) | Oui | Voir note | — | Fonctionnalité de l'app |

\* Supabase traite les données pour votre compte comme prestataire. Le téléphone et les photos sont
affichés publiquement dans les annonces : lisez attentivement les définitions de « collecte » et de
« partage » de Google avant de répondre.

Autres réponses : données chiffrées en transit = **Oui** ; l'utilisateur peut demander la suppression
= **Oui** (dans l'app + lien web `delete-account.html`) ; aucune donnée de localisation ; aucun
identifiant publicitaire.

## URL à renseigner
- Politique de confidentialité : `https://…/privacy-policy.html`
- Suppression de compte : `https://…/delete-account.html`
