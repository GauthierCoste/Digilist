# Specs

La maquette fait référence pour l'apparence et les gestes. Les points marqués (proposé) viennent de la maquette et n'ont pas été explicitement demandés par Gauthier.

## Une tâche
| Champ | Règle |
|---|---|
| Texte | Obligatoire |
| Importance | Entier de 0 à 10, 5 par défaut (proposé) |
| Échéance | Une date, sans heure, ou aucune |
| Parent | Une autre tâche, ou aucun. Niveaux illimités |
| Terminée | Oui / non |

Il n'y a pas d'objet « catégorie » : une catégorie est simplement une tâche qui a des sous-tâches.

## Calculs (proposé)
- **Importance d'un groupe :** la plus haute importance parmi ses sous-tâches encore à faire, à tous les niveaux. Elle ne se règle pas à la main. Quand il ne reste rien à faire dedans, la tâche reprend sa propre importance.
- **Tri :** à chaque niveau, selon le réglage (importance par défaut), terminées en bas. Pas d'ordre manuel. Par échéance, un groupe compte comme sa tâche la plus proche.
- **Compteur :** les tâches non terminées sans sous-tâche à faire. Les groupes ne comptent pas.
- **Importance haute :** à partir de 8 (réglable), le chiffre passe dans une pastille colorée. Pas de rouge.
- **Retards d'un groupe :** « 1 en retard » s'affiche sur le groupe, même replié.

## Replié et déplié
- Replié : pastille en verre, « 11 à faire ». Un clic déplie.
- Déplié : un clic sur l'en-tête ou Échap replie. La hauteur suit le contenu, puis la liste défile.

## Gestes
| Geste | Effet |
|---|---|
| Clic sur un titre | Modification sur place, curseur à l'endroit du clic |
| Entrée, ou clic ailleurs | Enregistre |
| Échap pendant la saisie | Abandonne la modification |
| Retour arrière sur un titre vide | Supprime la tâche |
| Bouton + au survol d'une ligne | Crée une sous-tâche vide à sa place |
| Entrée sur une nouvelle ligne | Enregistre et enchaîne sur la suivante. Sur une ligne vide, termine |
| Tab / Maj+Tab pendant la saisie | Range dans la tâche du dessus / remonte d'un niveau (affichage A) |
| Survol de l'importance | Montre la valeur au-dessus et celle en dessous |
| Presser l'importance et monter / descendre | Échelle verticale, 10 en haut, valeur validée au relâchement |
| Clic simple sur l'importance | L'échelle reste ouverte, on clique la valeur |
| Flèches ou chiffre, importance sélectionnée au clavier | Change la valeur (10 avec les flèches) |
| Glisser une tâche sur une autre | La range dedans avec toute sa branche |
| Rester au-dessus d'un groupe en glissant | L'ouvre après 0,65 s |
| Glisser en haut / en bas du widget | Sort au premier niveau / supprime |
| Échap en glissant | Annule le déplacement |
| Case à cocher | Barre la tâche, qui disparaît après 0,75 s. Cocher un groupe termine toute sa branche |
| Décocher | Rouvre la tâche et les tâches qui la contiennent |
| Cmd+Z, ou « Annuler » en bas | Annule la dernière action, jusqu'à 50 |

Interdits : ranger une tâche dans elle-même, dans sa propre branche ou dans une tâche terminée.

Après chaque changement, les lignes glissent vers leur nouvelle place. Respecter le réglage « Réduire les animations » du Mac.

## Saisie rapide
Le champ du haut ajoute au premier niveau, ou dans le groupe ouvert (B) ou filtré (C). Les flèches haut / bas règlent l'importance sans quitter le champ.

## Tâches terminées
Un interrupteur en bas, éteint par défaut. Allumé, elles apparaissent barrées à leur place, en bas de leur niveau.

## Barre des menus
L'app n'a pas d'icône dans le Dock. Dans la barre des menus, son icône affiche en petit le nombre de tâches à faire.
- Clic : la même liste s'ouvre sous l'icône, dépliée, par-dessus les fenêtres, le curseur dans la saisie rapide. Échap, un clic ailleurs, sur l'en-tête ou sur l'icône la referme.
- Clic droit : garder sur le bureau, quitter.

## Tout ouvrir / tout fermer
Un seul bouton en bas, en arborescence. Il ferme tout si au moins un groupe est ouvert, sinon il ouvre tous les niveaux.

## Échéance
- Au survol d'une tâche sans date, une icône calendrier apparaît à côté du +. Sur une tâche datée, on clique la date.
- Le calendrier propose Aujourd'hui, Demain, Lundi (le prochain) et le mois. Flèches et Entrée au clavier, Échap ferme. « Retirer l'échéance » si une date est posée.
- Sous le titre : Hier, Aujourd'hui, Demain, le jour de la semaine jusqu'à 6 jours, puis « 5 janv. », avec l'année au-delà de 300 jours ou de 60 jours de retard. Au-delà d'un jour de retard : « Retard de 3 jours ».
- En rouge si elle est dépassée, en couleur à partir de la veille (réglable).
- Un groupe peut avoir sa propre échéance. La saisie rapide permet aussi d'en poser une.

## Réglages
Le bouton en bas à droite ouvre une fenêtre à côté du widget : chaque changement se voit en direct. Échap, la croix ou le même bouton la ferment. « Revenir aux réglages par défaut » en bas.

| Bloc | Réglage | Choix (défaut en gras) |
|---|---|---|
| Liste | Disposition | **Arborescence**, Dossiers, Mosaïque |
| Liste | Trier par | **Importance**, Échéance, Nom, Ordre de création |
| Liste | Espacement | Serré, **Normal**, Aéré |
| Importance | Mise en avant dès | 6, 7, **8**, 9, 10, Jamais |
| Importance | Nouvelle tâche | 0 à 10, **5** |
| Échéances | Afficher les échéances | **Oui**, Non |
| Échéances | Format | **Demain, Mardi...**, 21 déc. |
| Échéances | Mettre en avant | Le jour même, **La veille**, 3 jours avant, 1 semaine avant |
| Widget replié | Compter | **Toutes les tâches**, Aujourd'hui, retards, Les importantes |
| Widget replié | Afficher le libellé | **Oui**, Non |
| Apparence | Taille d'affichage | Compact (88 %), **Standard**, Confort (114 %), Grand (130 %) |
| Apparence | Thème | **Comme le Mac**, Clair, Sombre |
| Apparence | Couleur | **Lagon**, Cobalt, Violet, Olive, Framboise |
| Apparence | Verre | Transparent, **Normal**, Opaque |
| Apparence | Largeur | Étroite, **Normale**, Large |
| Sur le Mac | Garder sur le bureau | **Oui**, Non : la liste n'existe alors que par l'icône de la barre des menus |
| Sur le Mac | Nombre dans la barre | **Oui**, Non : le nombre de tâches, en petit à côté de l'icône, selon le réglage « Compter ». Rien à faire : pas de nombre |
| Sur le Mac | Position | **Sous les fenêtres**, Au-dessus des fenêtres |
| Sur le Mac | Lancer à l'ouverture | Oui, **Non** |

La taille d'affichage agrandit tout le widget : texte, icônes, cases, espacements et largeur. Les réglages « Sur le Mac » n'existent que dans l'app : ils sont sans effet dans la maquette.

Un réglage est une propriété de `Reglages` (`Sources/Noyau/Reglages.swift`) et une ligne de `VueReglages`.

## Dispositions (réglage)
- **A - Arborescence :** une seule liste dont chaque groupe se replie. Au-delà de 5 niveaux, le décalage diminue pour garder le texte lisible.
- **B - Dossiers :** une tuile par groupe, on entre dedans. Le titre du haut indique le chemin.
- **C - Mosaïque :** toutes les tâches à faire mélangées, tuiles d'autant plus grandes que l'importance est haute, filtre par groupe. Les groupes n'y sont pas visibles : le glisser n'y sert qu'à sortir ou supprimer.
