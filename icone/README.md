# Icône Digilist

Version retenue par Gauthier le 20/12/2026 : trois plaques de verre en cascade, la première cochée, sur le dégradé lagon de l'app.

| Fichier | Usage |
|---|---|
| `Digilist.icns` | L'icône de l'app, à copier dans `Digilist.app/Contents/Resources/` |
| `Digilist.iconset/` | Toutes les tailles, de 16 à 1024 px |
| `digilist-1024.png` | Présentation, site, réseaux |
| `digilist.svg` | Dessin source |
| `digilist-petit.svg` | Dessin simplifié, utilisé à 16 et 32 px |
| `digilist-premier-plan.svg` | Motif à plat sans fond, pour Icon Composer |

## Utilisation
Dans le script qui fabrique `Digilist.app` :

1. Copier `icone/Digilist.icns` dans `Contents/Resources/`.
2. Ajouter à `Info.plist` : `<key>CFBundleIconFile</key><string>Digilist</string>`
3. Signer l'app après la copie, pas avant.

Pour régénérer le `.icns` sur le Mac : `iconutil -c icns Digilist.iconset -o Digilist.icns`

L'icône de la barre des menus reste un symbole simple d'une seule couleur : celle-ci n'est pas faite pour ça.
