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
`scripts/construire.sh` copie `Digilist.icns` dans l'app et la déclare dans `Info.plist`, avant la signature.

Pour régénérer le `.icns` sur le Mac : `iconutil -c icns Digilist.iconset -o Digilist.icns`

L'icône de la barre des menus reste un symbole simple d'une seule couleur : celle-ci n'est pas faite pour ça.
