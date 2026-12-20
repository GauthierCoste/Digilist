# Guide de design

Synthèse faite par Claude le 20/12/2026 à partir des sources listées en bas. « Fait » : déjà dans la maquette. « À faire » : dans l'app. « À valider » : pas encore décidé.

## Verre et lisibilité
| Règle | État |
|---|---|
| Verre fin pour un petit élément flottant, matière épaisse dès qu'il y a du texte à lire | Fait : pastille fine, liste épaisse |
| Contraste d'au moins 4,5 pour le texte courant, en clair et en sombre | Fait, mesuré |
| Tester sur des fonds d'écran très différents, pas seulement sur le sien | Fait : noir, blanc, rayures vives, paysage |
| Laisser régler la transparence, et suivre les réglages d'accessibilité du Mac | Fait |
| Estomper le contenu qui passe sous les commandes | Fait |
| **Éviter** d'empiler plusieurs couches de verre | Fait : calendrier et échelle sont opaques |

Avant correction, le pire contraste du thème clair sur fond noir était de 2,4 au réglage normal. Il est maintenant au-dessus de 4,5 dans tous les cas mesurés (2 thèmes, 5 couleurs, 4 fonds).

## Couleur
| Règle | État |
|---|---|
| Une couleur, un seul sens | Fait : le rouge signifiait « important », « en retard » et « supprimer ». L'importance a maintenant sa pastille |
| Ne jamais compter sur la couleur seule | Fait : le retard est écrit, la pastille a une forme |
| Peu de couleur sur le verre | Fait |
| Suivre la couleur d'accentuation du Mac | À valider |

## Texte et tailles
| Règle | État |
|---|---|
| Sur Mac, 13 pt par défaut et 10 pt au minimum | Fait : 14 et 12 en Standard, 10,6 au plus petit en Compact |
| Pas de graisses fines | Fait |
| Garder la même hiérarchie à toutes les tailles | Fait |
| Passer à la ligne plutôt que couper un titre | Fait |
| Police du système | Fait : San Francisco |

## Cibles et gestes
| Règle | État |
|---|---|
| Sur Mac, commandes de 28 pt par défaut et 20 pt au minimum | Minimum respecté en Standard. À vérifier en Compact dans l'app |
| Toujours une autre façon de faire que glisser | Partiel : Tab et Maj+Tab au clavier, clic pour l'importance. Clic droit à valider |
| Curseur qui annonce le geste | Fait : main, texte, haut / bas, interdit |
| Garder les gestes habituels du système | Fait. Option+clic à valider |

## Glisser-déposer
| Règle | État |
|---|---|
| Image translucide de ce qu'on déplace | Fait |
| Montrer où on peut déposer, et où on ne peut pas | Fait |
| Déposé au mauvais endroit, l'élément revient à sa place | Fait |
| Défilement automatique, ouverture d'un groupe survolé | Fait |
| Pouvoir annuler | Fait |

## Arborescence
| Règle | État |
|---|---|
| Se souvenir des groupes ouverts | Dans la session. Entre deux lancements : à faire |
| Cliquer un titre pour le modifier | Fait |
| Navigation aux flèches | À valider |
| **Éviter** de rendre courants plus de 10 niveaux | Possible, mais le décalage est réduit après 5 |

## Animations et retours
| Règle | État |
|---|---|
| Brèves et utiles, jamais bloquantes | Fait : 220 ms pour le reclassement |
| Suivre « Réduire les animations » | Fait |
| Montrer ce qu'une annulation a changé | Fait : la tâche revient sous les yeux et ressort |
| **Éviter** ce qui disparaît tout seul | Partiel : le bandeau « Annuler » part après 6 s, mais Cmd+Z reste possible |

## Réglages
Apple et Microsoft conseillent d'en limiter le nombre. Gauthier veut au contraire une app très configurable : c'est un choix assumé. Pour que cela reste simple : de bonnes valeurs par défaut, des blocs courts, l'effet visible en direct et un retour aux valeurs par défaut.

## Sources
Lus en entier (Apple, Human Interface Guidelines) :
- [Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility)
- [Color](https://developer.apple.com/design/human-interface-guidelines/color)
- [Drag and drop](https://developer.apple.com/design/human-interface-guidelines/drag-and-drop)
- [Materials](https://developer.apple.com/design/human-interface-guidelines/materials)
- [Motion](https://developer.apple.com/design/human-interface-guidelines/motion)
- [Outline views](https://developer.apple.com/design/human-interface-guidelines/outline-views)
- [Undo and redo](https://developer.apple.com/design/human-interface-guidelines/undo-and-redo)

Lus en partie ou en résumé :
- Apple : [Typography](https://developer.apple.com/design/human-interface-guidelines/typography), [Widgets](https://developer.apple.com/design/human-interface-guidelines/widgets), [Pointing devices](https://developer.apple.com/design/human-interface-guidelines/pointing-devices), [Settings](https://developer.apple.com/design/human-interface-guidelines/settings)
- W3C : [Tree View Pattern](https://www.w3.org/WAI/ARIA/apg/patterns/treeview/), [Dragging Movements](https://www.w3.org/WAI/WCAG22/Understanding/dragging-movements), [Target Size](https://www.w3.org/WAI/WCAG22/Understanding/target-size-minimum.html)
- Nielsen Norman Group : [Glassmorphism](https://www.nngroup.com/articles/glassmorphism/), [Drag and drop](https://www.nngroup.com/articles/drag-drop/), [10 heuristiques](https://www.nngroup.com/articles/ten-usability-heuristics/)
- GitHub Primer : [Tree view](https://primer.style/product/components/tree-view/guidelines)
- Microsoft : [App settings](https://learn.microsoft.com/en-us/windows/apps/design/app-settings/guidelines-for-app-settings)
