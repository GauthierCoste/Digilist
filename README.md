# Digilist

Todolist pour Mac, posée en permanence sur le bureau et accessible depuis la barre des menus. Elle n'a pas d'icône dans le Dock.

- **Sur le bureau :** repliée, une pastille en verre avec le nombre de tâches à faire. Dépliée, une liste à niveaux illimités où tout se modifie sur place.
- **Dans la barre des menus :** l'icône affiche en petit le nombre de tâches à faire. Un clic ouvre la même liste par-dessus les fenêtres. Un clic ailleurs ou Échap la referme.
- **Au choix :** le réglage « Garder sur le bureau » la retire du bureau. Elle ne s'ouvre alors que par l'icône.

## Installer

Il faut macOS 26 et un Mac à puce Apple.

1. Télécharger l'archive `Digilist` la plus récente dans les [versions publiées](https://github.com/GauthierCoste/Digilist/releases), l'ouvrir, puis glisser `Digilist.app` dans Applications.
2. L'ouvrir. L'app n'est pas signée par un compte développeur Apple : macOS la bloque la première fois.
3. Aller dans Réglages Système, Confidentialité et sécurité, puis cliquer sur « Ouvrir quand même ».

Pour la lancer à chaque ouverture de session : réglages de Digilist, Sur le Mac, « Lancer à l'ouverture ».

### Depuis le code

Il faut les outils Apple en ligne de commande (`xcode-select --install`), Xcode est inutile.

```bash
scripts/installer.sh   # construit, installe dans /Applications et lance
scripts/tester.sh      # tests, puis recette sur de vraies fenêtres avec des données jetables
```

## Tes données

Les tâches et les réglages sont dans `~/Library/Application Support/Digilist/digilist.json`. Rien ne quitte le Mac.

## Désinstaller

1. Dans les réglages de Digilist, éteindre « Lancer à l'ouverture ».
2. Clic droit sur l'icône de la barre des menus, « Quitter Digilist ».
3. Mettre `Digilist.app` à la corbeille, et le dossier `~/Library/Application Support/Digilist` pour effacer aussi les tâches.

## Dans ce dépôt

| Emplacement | Contenu |
|---|---|
| `Sources/Noyau/` | Tâches, réglages, calculs et enregistrement, sans interface |
| `Sources/Interface/` | Fenêtres, gestes et affichage (SwiftUI et AppKit) |
| `Sources/Recette/` | Vérifie les gestes sur de vraies fenêtres |
| `docs/specs.md` | Le comportement attendu |
| `docs/design.md` | Bonnes pratiques de design suivies, avec leurs sources |
| `docs/technique.md` | Choix techniques |
| `maquette/maquette-todo-bureau.html` | La maquette, référence pour l'apparence et les gestes |

## Licence

[MIT](LICENSE)
