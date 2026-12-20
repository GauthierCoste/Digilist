# Technique

Décidé par Gauthier le 20/12/2026 : app entièrement native en SwiftUI, macOS 26 minimum, sans page HTML embarquée. La maquette HTML reste la référence pour l'apparence et les gestes.

## Découpage
| Cible Swift | Rôle | Dépend de |
|---|---|---|
| `Noyau` | Tâches, calculs, tri, annulation, réglages, dates, palette, géométrie, fichier. Aucun affichage | Foundation |
| `Interface` | Fenêtres, vues SwiftUI, souris et clavier | `Noyau`, SwiftUI, AppKit |
| `Digilist` | Point d'entrée de l'app | `Interface` |
| `Recette` | Programme de contrôle : envoie de vrais événements souris et clavier aux vraies fenêtres, vérifie le résultat et photographie. Jamais livré dans l'app | `Interface` |

Équivalences pour un développeur Symfony : `Noyau/Etat` joue le rôle d'un service, les vues celui des gabarits, et `Package.swift` celui de `composer.json`.

## Fenêtres
- **Widget :** panneau sans bordure, au-dessus des icônes du bureau et sous les autres fenêtres, présent sur tous les bureaux. Il reçoit le clavier sans activer l'app. Sa taille suit le contenu : les clics autour atteignent le bureau.
- **Calendrier, échelle d'importance, réglages, étiquette en cours de glissé :** chacun dans sa propre fenêtre, car ils débordent du widget.
- **Déplacement :** presser l'en-tête et glisser de plus de 4 pt déplace le widget. En dessous, c'est un clic, qui replie ou déplie.
- **Ancrage :** le widget garde fixe son bord le plus proche du côté de l'écran, et son bord haut. Déplié, il remonte au besoin pour tenir à l'écran. Si son écran a disparu, il revient en haut à droite de l'écran principal.

## Verre
`NSGlassEffectView` d'Apple, recouvert de la teinte de la maquette à l'opacité réglée. C'est cette teinte qui garantit le contraste. « Réduire la transparence », « Augmenter le contraste » et « Réduire les animations » sont suivis.

## Enregistrement
Un seul fichier : `~/Library/Application Support/Digilist/digilist.json`. Il contient les tâches, les réglages, les groupes ouverts, l'affichage des terminées, l'état replié et la position.
- Écriture atomique après chaque changement : le fichier est remplacé en une fois.
- Fichier illisible : mis de côté sous un autre nom, jamais écrasé. Un message le dit en bas du widget.
- Parent introuvable ou boucle entre tâches : la tâche revient au premier niveau.
- L'historique d'annulation n'est pas gardé entre deux lancements.
- « Lancer à l'ouverture » n'est pas dans le fichier : macOS en est la seule source (`SMAppService`), car on peut aussi le changer dans les Réglages Système.

## Barre des menus
L'app n'a pas d'icône dans le Dock. Son icône dans la barre des menus ouvre la même liste, dépliée, juste dessous et par-dessus les fenêtres. Un clic ailleurs, sur l'en-tête, sur l'icône ou Échap la referme : elle reprend sa place sur le bureau, ou disparaît si « Garder sur le bureau » est éteint. Clic droit sur l'icône : garder sur le bureau, quitter. Il n'existe qu'une fenêtre de liste, qui change de place.

## Construire, tester, installer
Les outils en ligne de commande d'Apple suffisent, Xcode n'est pas nécessaire.

| Commande | Effet |
|---|---|
| `scripts/tester.sh` | Tests du noyau, puis recette sur les vraies fenêtres avec des données jetables |
| `scripts/construire.sh` | Fabrique `dist/Digilist.app` et son archive zip |
| `scripts/installer.sh` | Construit, copie dans `/Applications` et lance |

L'app est signée localement, sans certificat Apple payant. Une copie téléchargée demande donc une autorisation manuelle au premier lancement.
