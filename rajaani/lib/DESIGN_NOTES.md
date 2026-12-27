# Rajja3ni — système de design "Encre & Corail"

Dépendance à ajouter :  `flutter pub add google_fonts`

- lib/theme/app_theme.dart   : couleurs, rayons, ombres, polices, ThemeData global
- lib/widgets/brand_mark.dart: logo dessiné en code (pin + flèche de retour)
- lib/widgets/app_widgets.dart: AppButton, AppTextField, AuthShell, StatusPill, SkeletonBox

Règle : plus aucune couleur en dur dans les écrans -> utiliser AppColors.*
