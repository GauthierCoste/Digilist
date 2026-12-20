import AppKit
@testable import Interface
import Noyau

/// Les tâches de la maquette, pour comparer les deux côte à côte.
func tachesDeLaMaquette(_ j: Jour) -> [Tache] {
    [
        Tache(id: 1, texte: "Digilekker", importance: 5), Tache(id: 2, texte: "Scooter", importance: 5), Tache(id: 3, texte: "Maison", importance: 5),
        Tache(id: 4, texte: "Envoyer la facture de décembre", importance: 9, parent: 1, echeance: j.plus(-1)),
        Tache(id: 5, texte: "Relancer le devis en attente", importance: 7, parent: 1, echeance: j.plus(3)),
        Tache(id: 6, texte: "Refaire le site", importance: 5, parent: 1, echeance: j.plus(40)),
        Tache(id: 7, texte: "Renouveler le nom de domaine", importance: 10, parent: 1, terminee: true),
        Tache(id: 8, texte: "Page d'accueil", importance: 5, parent: 6), Tache(id: 9, texte: "Mettre à jour les mentions légales", importance: 3, parent: 6),
        Tache(id: 10, texte: "Écrire le titre", importance: 6, parent: 8), Tache(id: 11, texte: "Choisir les photos", importance: 4, parent: 8),
        Tache(id: 12, texte: "Choisir les couleurs", importance: 5, parent: 8, terminee: true),
        Tache(id: 13, texte: "Commander la pièce", importance: 6, parent: 2, echeance: j.plus(1)), Tache(id: 14, texte: "Comparer deux garages", importance: 4, parent: 2),
        Tache(id: 15, texte: "Appeler le plombier", importance: 8, parent: 3, echeance: j), Tache(id: 16, texte: "Trier les photos", importance: 2, parent: 3),
        Tache(id: 17, texte: "Préparer la réunion de lundi", importance: 7),
        Tache(id: 18, texte: "Prendre rendez-vous chez le dentiste", importance: 5, echeance: j.plus(16)),
        Tache(id: 19, texte: "Payer le stationnement", importance: 6, terminee: true),
    ]
}

func recette(_ p: Pilote) async {
    let etat = p.etat
    let initiales = etat.liste.taches
    await p.stabiliser()

    print("Affichage")
    await p.verifier("aucun avis au lancement") { etat.avis == nil }
    await p.verifier("11 tâches à faire") { etat.compteur == 11 }
    await p.verifier("la fenêtre a la largeur réglée") { p.panneau.frame.width == 360 }
    await p.verifier("la hauteur suit le contenu") { p.panneau.frame.height == p.controleur.tailleVoulue.height }
    await p.photographier("arborescence")

    print("Replier et déplacer")
    let coinDroit = p.panneau.frame.maxX
    await p.cliquer(p.entete)
    await p.verifier("un clic sur l'en-tête replie") { etat.replie && p.panneau.frame.height == 56 }
    await p.verifier("le bord droit n'a pas bougé") { p.panneau.frame.maxX == coinDroit }
    await p.photographier("replie")
    let avant = p.panneau.frame
    await p.deplacer(avant.centre, vers: NSPoint(x: avant.midX - 200, y: avant.midY - 100))
    await p.verifier("glisser l'en-tête déplace sans déplier") { etat.replie && p.panneau.frame.origin == NSPoint(x: avant.minX - 200, y: avant.minY - 100) }
    await p.verifier("la position est enregistrée") { p.enregistre?.ancrage == etat.ancrage && etat.ancrage != nil }
    await p.deplacer(p.panneau.frame.centre, vers: avant.centre)
    await p.cliquer(p.panneau.frame.centre)
    await p.verifier("un clic déplie") { !etat.replie && p.panneau.frame.height > 300 }
    await p.echap()
    await p.verifier("Échap replie") { etat.replie }
    await p.stabiliser()
    await p.cliquer(p.panneau.frame.centre)

    print("Titre sur place")
    let titre = p.titre(17)
    await p.cliquer(NSPoint(x: titre.minX + 2, y: titre.midY))
    await p.verifier("un clic sur le titre le modifie") { etat.edition?.id == 17 && p.panneau.firstResponder is NSTextView }
    await p.ecrire("Bien ")
    await p.verifier("le curseur est à l'endroit du clic") { etat.edition?.texte == "Bien Préparer la réunion de lundi" }
    await p.photographier("edition")
    await p.annuler()
    await p.verifier("Cmd+Z annule le texte tapé, pas la dernière action") { etat.edition?.texte == "Préparer la réunion de lundi" }
    await p.ecrire("Bien ")
    await p.entree()
    await p.verifier("Entrée enregistre") { p.enregistre?.taches.first { $0.id == 17 }?.texte == "Bien Préparer la réunion de lundi" }
    await p.annuler()
    await p.verifier("Cmd+Z annule le renommage") { etat.liste.taches == initiales }
    await p.cliquer(p.titre(17).centre)
    await p.ecrire("xx")
    await p.echap()
    await p.verifier("Échap abandonne sans replier") { etat.edition == nil && !etat.replie && etat.liste.taches == initiales }
    await p.cliquer(p.titre(17).centre)
    await p.ecrire("yy")
    await p.cliquer(NSPoint(x: p.titre(18).minX + 4, y: p.titre(18).midY))
    await p.verifier("cliquer un autre titre enregistre et passe à lui") { etat.edition?.id == 18 && etat.liste.trouver(17)?.texte.contains("yy") == true }
    await p.echap()
    await p.annuler()

    print("Créer")
    await p.cliquer(await p.boutonPlus(17))
    await p.verifier("le + ouvre une sous-tâche vide") { etat.edition != nil && etat.liste.enfants(de: 17).count == 1 }
    await p.ecrire("Ordre du jour")
    await p.entree()
    await p.stabiliser()
    await p.verifier("Entrée enchaîne sur une nouvelle ligne") { etat.edition != nil && etat.liste.enfants(de: 17).count == 2 }
    await p.ecrire("Salle")
    await p.tabulation()
    await p.stabiliser()
    await p.verifier("Tab range dans la tâche du dessus") { etat.liste.enfants(de: 20).map(\.id) == [21] && etat.edition?.texte == "Salle" }
    await p.verifier("la saisie garde le clavier après Tab") { p.panneau.firstResponder is NSTextView }
    await p.tabulation(arriere: true)
    await p.stabiliser()
    await p.verifier("Maj+Tab remonte d'un niveau") { etat.liste.enfants(de: 17).count == 2 }
    await p.entree()
    await p.stabiliser()
    await p.entree()
    await p.verifier("Entrée sur une ligne vide termine") { etat.edition == nil && etat.liste.enfants(de: 17).map(\.texte) == ["Ordre du jour", "Salle"] }
    await p.annuler()
    await p.annuler()
    await p.verifier("chaque création s'annule") { etat.liste.taches == initiales }

    print("Saisie rapide")
    await p.cliquer(p.saisie)
    await p.ecrire("Acheter du pain")
    await p.touche(Touche.haut, "\u{f700}")
    await p.touche(Touche.haut, "\u{f700}")
    await p.verifier("les flèches règlent l'importance") { etat.brouillon.importance == 7 }
    await p.photographier("saisie-rapide")
    await p.entree()
    await p.verifier("Entrée ajoute au premier niveau") { etat.liste.taches.last.map { $0.texte == "Acheter du pain" && $0.importance == 7 && $0.parent == nil } == true }
    await p.verifier("le champ est vidé et garde le clavier") { etat.brouillon.texte.isEmpty && p.panneau.firstResponder is NSTextView }
    await p.annuler()
    await p.verifier("l'ajout s'annule") { etat.liste.taches == initiales }

    print("Importance")
    let chiffre = p.importance(17).centre
    await p.presser(chiffre)
    await p.verifier("presser ouvre l'échelle") { p.controleur.surimpression != nil }
    await p.glisser(vers: NSPoint(x: chiffre.x, y: chiffre.y + 50), depuis: chiffre)
    await p.verifier("monter de deux crans montre 9 en direct") { etat.importanceAffichee(etat.liste.trouver(17)!) == 9 }
    if let echelle = p.controleur.surimpression?.panneau { await p.photographier("echelle", echelle) }
    await p.relacher(NSPoint(x: chiffre.x, y: chiffre.y + 50))
    await p.verifier("relâcher valide") { p.controleur.surimpression == nil && etat.liste.trouver(17)?.importance == 9 }
    await p.stabiliser()
    await p.annuler()
    await p.cliquer(p.importance(17).centre)
    await p.verifier("un clic simple laisse l'échelle ouverte") { p.controleur.surimpression?.panneau.isVisible == true }
    if let echelle = p.controleur.surimpression?.panneau {
        let bas = NSPoint(x: echelle.frame.midX, y: p.importance(17).midY - 75)
        await p.cliquer(bas, echelle)
    }
    await p.verifier("cliquer une valeur la choisit") { etat.liste.trouver(17)?.importance == 4 && p.controleur.surimpression == nil }
    await p.annuler()
    await p.cliquer(p.importance(17).centre)
    if let echelle = p.controleur.surimpression?.panneau { await p.echap(echelle) }
    await p.verifier("Échap ferme l'échelle sans rien changer") { p.controleur.surimpression == nil && etat.liste.taches == initiales && !etat.replie }

    print("Échéance")
    await p.cliquer(await p.boutonCalendrier(17))
    await p.verifier("l'icône ouvre le calendrier") { p.controleur.surimpression != nil }
    if let calendrier = p.controleur.surimpression?.panneau {
        await p.photographier("calendrier", calendrier)
        await p.touche(Touche.droite, "\u{f703}", [], calendrier)
        await p.touche(Touche.bas, "\u{f701}", [], calendrier)
        await p.touche(Touche.entree, "\r", [], calendrier)
    }
    await p.verifier("flèches et Entrée posent la date") { etat.liste.trouver(17)?.echeance == etat.aujourdhui.plus(8) }
    await p.annuler()
    await p.cliquer(await p.boutonCalendrier(17))
    if let calendrier = p.controleur.surimpression?.panneau {
        await p.cliquer(NSPoint(x: calendrier.frame.midX, y: calendrier.frame.maxY - 25), calendrier)
    }
    await p.verifier("le raccourci Demain pose la date") { etat.liste.trouver(17)?.echeance == etat.aujourdhui.plus(1) }
    await p.annuler()
    await p.cliquer(await p.boutonCalendrier(17))
    if let calendrier = p.controleur.surimpression?.panneau { await p.echap(calendrier) }
    await p.verifier("Échap ferme le calendrier") { p.controleur.surimpression == nil && etat.liste.taches == initiales }

    print("Glisser-déposer")
    var depart = p.titre(18).centre
    await p.presser(depart)
    await p.glisser(vers: p.ligne(2).centre, depuis: depart)
    await p.verifier("la cible est désignée") { p.controleur.cible == .tache(2) }
    await p.photographier("glisser")
    await p.verifier("rester au-dessus d'un groupe fermé l'ouvre") { etat.groupesOuverts.contains(2) }
    await p.stabiliser()
    await p.relacher(p.ligne(2).centre)
    await p.verifier("lâcher range dedans") { etat.liste.trouver(18)?.parent == 2 }
    await p.stabiliser()
    depart = p.titre(18).centre
    await p.deplacer(depart, vers: p.saisie)
    await p.verifier("glisser en haut sort au premier niveau") { etat.liste.trouver(18)?.parent == nil }
    await p.deplacer(p.titre(18).centre, vers: NSPoint(x: p.panneau.frame.midX, y: p.panneau.frame.minY + 23))
    await p.verifier("glisser en bas supprime") { etat.liste.trouver(18) == nil }
    await p.photographier("avis")
    for _ in 0..<3 { await p.annuler() }
    await p.verifier("les trois déplacements s'annulent") { etat.liste.taches == initiales }
    depart = p.titre(1).centre
    await p.presser(depart)
    await p.glisser(vers: p.ligne(5).centre, depuis: depart)
    await p.verifier("pas de dépôt dans sa propre branche") { p.controleur.cible == nil && etat.enMain == 1 }
    await p.echap()
    await p.verifier("Échap abandonne le déplacement") { etat.enMain == nil && etat.liste.taches == initiales && !etat.replie }
    await p.relacher(p.ligne(5).centre)

    print("Cocher")
    await p.cliquer(p.caseACocher(17))
    await p.verifier("la case termine la tâche") { etat.liste.trouver(17)?.terminee == true }
    await p.verifier("elle disparaît ensuite") { !etat.lignesArbre.contains { $0.id == 17 } }
    await p.stabiliser()
    await p.cliquer(p.interrupteurTerminees)
    await p.verifier("l'interrupteur montre les terminées, en bas") { etat.voirTerminees && etat.lignesArbre.last?.tache.terminee == true }
    await p.photographier("terminees")
    await p.cliquer(p.caseACocher(17))
    await p.verifier("décocher rouvre") { etat.liste.trouver(17)?.terminee == false }
    await p.cliquer(p.interrupteurTerminees)
    await p.annuler()
    await p.annuler()
    await p.cliquer(p.chevron(1))
    await p.verifier("le chevron replie le groupe") { !etat.groupesOuverts.contains(1) }
    await p.cliquer(p.chevron(1))

    print("Réglages")
    await p.cliquer(p.boutonReglages)
    await p.verifier("la fenêtre s'ouvre à côté, sans recouvrir") { p.controleur.panneauReglages.map { !$0.frame.intersects(p.panneau.frame) } == true }
    if let reglages = p.controleur.panneauReglages { await p.photographier("reglages", reglages) }
    etat.reglages.largeur = .large
    await p.verifier("la largeur change en direct") { p.panneau.frame.width == 440 }
    await p.verifier("les réglages restent à côté") { p.controleur.panneauReglages.map { !$0.frame.intersects(p.panneau.frame) } == true }
    etat.reglages.largeur = .normale
    let niveauBas = p.panneau.level
    etat.reglages.position = .auDessus
    await p.verifier("la position passe au-dessus des fenêtres") { p.panneau.level == .floating && niveauBas.rawValue < 0 }
    etat.reglages.position = .sousLesFenetres
    if let reglages = p.controleur.panneauReglages { await p.echap(reglages) }
    await p.verifier("Échap ferme les réglages, pas la liste") { p.controleur.panneauReglages == nil && !etat.replie }

    print("Barre des menus")
    await p.stabiliser()
    let surLeBureau = p.panneau.frame
    let icone = NSRect(x: 600, y: NSScreen.screens[0].frame.maxY - 24, width: 30, height: 24)
    p.controleur.cadreIcone = { icone }
    etat.replier(true)
    await p.stabiliser()
    p.controleur.cliquerIcone()
    await p.verifier("l'icône ouvre la liste dépliée, dessous, par-dessus les fenêtres") {
        !p.controleur.replie && abs(p.panneau.frame.midX - icone.midX) < 1 && p.panneau.frame.maxY < icone.minY && p.panneau.level == .floating
    }
    await p.verifier("le curseur est dans la saisie rapide") { p.panneau.firstResponder is NSTextView && etat.edition == nil }
    await p.photographier("depuis-la-barre")
    await p.echap()
    await p.verifier("Échap la ramène repliée sur le bureau") { p.controleur.replie && p.panneau.level == niveauBas && p.panneau.frame.maxX == surLeBureau.maxX }
    etat.replier(false)
    p.controleur.ouvrirDepuisLaBarre()
    await p.cliquer(p.titre(17).centre)
    await p.ecrire("!")
    await p.cliquerAilleurs()
    await p.verifier("cliquer ailleurs la referme et garde le titre tapé") { !p.controleur.ouverteDepuisLaBarre && etat.edition == nil && etat.liste.trouver(17)?.texte.contains("!") == true }
    await p.annuler()
    p.controleur.garderSurLeBureau(false)
    await p.verifier("retirée du bureau, elle passe sous l'icône") { p.controleur.ouverteDepuisLaBarre && p.panneau.isVisible }
    await p.stabiliser()
    await p.cliquer(p.entete)
    await p.verifier("refermée, elle n'est plus nulle part") { !p.panneau.isVisible }
    p.controleur.garderSurLeBureau(true)
    await p.verifier("remise sur le bureau, elle retrouve sa place") { p.panneau.isVisible && p.panneau.frame == surLeBureau }

    let barre = IconeBarre(controleur: p.controleur)
    await p.verifier("le nombre de tâches est dans la barre") { barre.bouton?.title == "11" }
    await p.stabiliser()
    p.photographierVue(barre.bouton, "barre")
    etat.cocher(17, terminee: true)
    await p.verifier("il suit les tâches") { barre.bouton?.title == "10" }
    await p.annuler()
    etat.reglages.nombreDansLaBarre = false
    await p.verifier("il s'éteint dans les réglages") { barre.bouton?.title == "" }
    etat.reglages.nombreDansLaBarre = true
    barre.bouton?.performClick(nil)
    await p.verifier("cliquer l'icône ouvre la liste") { p.controleur.ouverteDepuisLaBarre }
    barre.bouton?.performClick(nil)
    await p.verifier("cliquer encore la referme") { !p.controleur.ouverteDepuisLaBarre }
    barre.retirer()

    print("Apparences")
    etat.reglages.theme = .sombre
    await p.verifier("thème sombre") { p.contenuSombre }
    await p.photographier("sombre")
    etat.reglages.theme = .clair
    await p.verifier("thème clair, quel que soit le fond d'écran") { !p.contenuSombre }
    await p.photographier("clair")
    etat.reglages.disposition = .dossiers
    await p.photographier("dossiers")
    await p.cliquer(p.ligne(1).insetBy(dx: 20, dy: 20).centre)
    await p.verifier("cliquer une tuile entre dans le dossier") { etat.dossier == 1 }
    await p.photographier("dossier-ouvert")
    etat.reglages.disposition = .mosaique
    await p.photographier("mosaique")
    etat.reglages.disposition = .arborescence
    for taille in TailleAffichage.allCases where taille != .standard {
        etat.reglages.taille = taille
        await p.verifier("taille \(taille.titre) : la fenêtre suit") { abs(p.panneau.frame.width - 360 * taille.echelle) < 1 && p.panneau.frame.height == p.controleur.tailleVoulue.height }
        await p.photographier("taille-\(taille.rawValue)")
    }
    etat.reglages = Reglages()

    print("Longue liste")
    etat.toutOuvrirOuFermer()
    etat.toutOuvrirOuFermer()
    for n in 1...70 {
        etat.brouillon.texte = "Tâche \(n)"
        etat.validerBrouillon()
    }
    let ecran = NSScreen.screens[0].visibleFrame
    await p.verifier("la fenêtre reste dans l'écran") { p.controleur.hauteurListe > ecran.height && ecran.contains(p.panneau.frame) }
    await p.verifier("la liste défile jusqu'à la dernière ajoutée") { p.controleur.decalageListe > 0 }

    print("Relance")
    let relu = Etat(stockage: p.stockage)
    await p.verifier("tout est retrouvé après une relance") {
        relu.liste == etat.liste && relu.reglages == etat.reglages && relu.groupesOuverts == etat.groupesOuverts && relu.ancrage == etat.ancrage
    }
}

let application = NSApplication.shared
application.setActivationPolicy(.accessory)
application.mainMenu = Application.menuEdition()
let dossierImages = CommandLine.arguments.dropFirst().first.map { URL(fileURLWithPath: $0, isDirectory: true) }
if let dossierImages { try FileManager.default.createDirectory(at: dossierImages, withIntermediateDirectories: true) }

Task {
    let pilote: Pilote
    do { pilote = try Pilote(taches: tachesDeLaMaquette(.aujourdhui()), ouverts: [1, 6, 8], dossierImages: dossierImages) } catch {
        print("Recette impossible : \(error)")
        exit(1)
    }
    await recette(pilote)
    pilote.nettoyer()
    print(pilote.echecs == 0 ? "Recette réussie" : "\(pilote.echecs) échec(s)")
    exit(pilote.echecs == 0 ? 0 : 1)
}
application.run()
