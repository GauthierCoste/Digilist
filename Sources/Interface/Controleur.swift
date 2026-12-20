import AppKit
import Noyau
import Observation
import SwiftUI

/// Relie l'état aux fenêtres : taille et place du widget, gestes, calendrier, échelle, réglages.
@Observable
final class Controleur: NSObject, NSWindowDelegate {
    let etat: Etat
    let demarrage: Demarrage

    /// Mesures rendues par les vues, dont dépend la taille de la fenêtre.
    var largeurTete: CGFloat = 90
    var hauteurListe: CGFloat = 120
    var decalageListe: CGFloat = 0
    var defilement = ScrollPosition(edge: .top)

    private(set) var cible: Depot?
    private(set) var reglagesOuverts = false
    /// Ouverte sous l'icône de la barre des menus, par-dessus les fenêtres, au lieu d'être à sa place sur le bureau.
    private(set) var ouverteDepuisLaBarre = false

    @ObservationIgnored weak var champSaisie: VueChamp?
    @ObservationIgnored let panneau: Panneau
    @ObservationIgnored private let creerPanneau: () -> Panneau
    @ObservationIgnored var cadreIcone: () -> NSRect? = { nil }
    @ObservationIgnored private var heureDeRangement: TimeInterval = 0
    @ObservationIgnored private var enDeplacement = false
    @ObservationIgnored let zones = RegistreZones()
    @ObservationIgnored let zoneListe = Repere()
    @ObservationIgnored private let verre = NSGlassEffectView()
    @ObservationIgnored private var suiviApparence: NSKeyValueObservation?
    @ObservationIgnored private(set) var panneauReglages: Panneau?
    @ObservationIgnored private(set) var surimpression: Surimpression?
    @ObservationIgnored private var derniereFermeture: (repere: Repere, heure: TimeInterval)?
    @ObservationIgnored private var etiquette: Panneau?

    struct Surimpression {
        let panneau: Panneau
        let abandonner: () -> Void
    }

    init(etat: Etat, demarrage: Demarrage, creerPanneau: @escaping () -> Panneau = { Panneau() }) {
        self.etat = etat
        self.creerPanneau = creerPanneau
        panneau = creerPanneau()
        self.demarrage = demarrage
        super.init()
        preparerPanneau()
        let centre = NotificationCenter.default
        centre.addObserver(self, selector: #selector(ecransModifies), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        centre.addObserver(self, selector: #selector(jourModifie), name: .NSCalendarDayChanged, object: nil)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(jourModifie), name: NSWorkspace.didWakeNotification, object: nil)
    }

    private func preparerPanneau() {
        verre.contentView = VueHote(rootView: VueWidget(controleur: self))
        panneau.contentView = verre
        panneau.delegate = self
        // Sans cela, la saisie rapide s'active toute seule au premier clic sur une tâche.
        panneau.initialFirstResponder = verre
        panneau.surEchap = { [unowned self] in echap() }
        panneau.surAnnuler = { [unowned self] in annuler() }
        appliquerReglages()
        suiviApparence = NSApp.observe(\.effectiveAppearance) { [weak self] _, _ in
            MainActor.assumeIsolated { self?.appliquerReglages() }
        }
    }

    // MARK: Bureau et barre des menus

    /// La pastille repliée n'existe que sur le bureau : sous l'icône, la liste est toujours dépliée.
    var replie: Bool { etat.replie && !ouverteDepuisLaBarre }

    /// À sa place sur le bureau, ou masquée si le réglage le demande.
    func placerSurLeBureau() {
        ouverteDepuisLaBarre = false
        appliquerReglages()
        if etat.reglages.surLeBureau {
            ajusterFenetre(anime: false)
            panneau.orderFrontRegardless()
        } else {
            panneau.orderOut(nil)
        }
    }

    func ouvrirDepuisLaBarre() {
        ouverteDepuisLaBarre = true
        appliquerReglages()
        ajusterFenetre(anime: false)
        panneau.makeKeyAndOrderFront(nil)
        panneau.orderFrontRegardless()
        // Au tour suivant : le champ n'existe pas encore si la liste était repliée.
        DispatchQueue.main.async { [self] in activerSaisie() }
    }

    func activerSaisie() {
        guard let champSaisie else { return }
        panneau.makeFirstResponder(champSaisie)
        // AppKit sélectionne tout : la frappe suivante effacerait le texte commencé.
        champSaisie.currentEditor()?.selectedRange = NSRange(location: (champSaisie.stringValue as NSString).length, length: 0)
    }

    func rangerDepuisLaBarre() {
        guard ouverteDepuisLaBarre else { return }
        heureDeRangement = ProcessInfo.processInfo.systemUptime
        panneau.abandonnerSuivi()
        etat.finirEdition(garder: true)
        surimpression?.abandonner()
        fermerReglages()
        // Réafficher la fenêtre sans la retirer d'abord lui laisserait le clavier, sous les autres apps.
        panneau.orderOut(nil)
        placerSurLeBureau()
    }

    func garderSurLeBureau(_ garder: Bool) {
        etat.reglages.surLeBureau = garder
        guard !ouverteDepuisLaBarre else { return }
        // Retirée du bureau, la liste passe sous l'icône : on voit où la retrouver.
        if garder { placerSurLeBureau() } else { ouvrirDepuisLaBarre() }
    }

    func cliquerIcone() {
        if ouverteDepuisLaBarre { return rangerDepuisLaBarre() }
        // Le clic sur l'icône a pu déjà refermer la liste en lui retirant le clavier.
        if ProcessInfo.processInfo.systemUptime - heureDeRangement > 0.3 { ouvrirDepuisLaBarre() }
    }

    private func rangerSiLeClavierEstAilleurs() {
        guard ouverteDepuisLaBarre else { return }
        // Au tour suivant : la fenêtre qui reçoit le clavier n'est pas encore connue.
        DispatchQueue.main.async { [self] in
            let nosFenetres = [panneau, panneauReglages, surimpression?.panneau].compactMap { $0 }
            if !nosFenetres.contains(where: \.isKeyWindow) { rangerDepuisLaBarre() }
        }
    }

    // NSCalendarDayChanged arrive sur un fil secondaire.
    @objc nonisolated private func jourModifie() { Task { @MainActor in etat.changerDeJour() } }
    @objc private func ecransModifies() { ajusterFenetre(anime: false) }

    // MARK: Taille et place

    private var ecran: NSScreen {
        if let icone = cadreIconeUtilisable, let sousLIcone = NSScreen.screens.first(where: { $0.frame.intersects(icone) }) { return sousLIcone }
        let avecAncrage = etat.ancrage.flatMap { ancrage in NSScreen.screens.first { ancrage.estVisible(sur: $0.frame) } }
        return avecAncrage ?? NSScreen.screens.first ?? NSScreen()
    }

    private var cadreIconeUtilisable: NSRect? { ouverteDepuisLaBarre ? cadreIcone() : nil }

    private var ancrageUtilisable: Ancrage {
        let ecran = ecran
        let visible = ecran.visibleFrame
        if let icone = cadreIconeUtilisable {
            return Ancrage(cote: .gauche, x: icone.midX - tailleVoulue.width / 2, haut: min(visible.maxY, icone.minY) - 6)
        }
        if let ancrage = etat.ancrage, ancrage.estVisible(sur: ecran.frame) { return ancrage }
        return .parDefaut(ecran: visible)
    }

    var largeurDeplie: CGFloat { etat.reglages.largeur.points * etat.reglages.taille.echelle }

    var tailleVoulue: CGSize {
        let u = etat.reglages.taille.echelle
        if replie { return CGSize(width: ceil(largeurTete + 42 * u), height: 56 * u) }
        let hauteur = (Mesures.tete + Mesures.saisie + Mesures.pied) * u + hauteurListe
        return CGSize(width: largeurDeplie, height: ceil(min(hauteur, ecran.visibleFrame.height - 56)))
    }

    func ajusterFenetre(anime: Bool) {
        guard !enDeplacement else { return }
        let cadre = ancrageUtilisable.cadre(taille: tailleVoulue, ecran: ecran.visibleFrame)
        guard cadre != panneau.frame else { return }
        if anime && panneau.isVisible && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            NSAnimationContext.runAnimationGroup { contexte in
                contexte.duration = 0.25
                contexte.timingFunction = CAMediaTimingFunction(controlPoints: 0.3, 1.1, 0.5, 1)
                panneau.animator().setFrame(cadre, display: true)
            }
        } else {
            panneau.setFrame(cadre, display: true)
        }
        placerReglages(aCoteDe: cadre)
    }

    func appliquerReglages() {
        let reglages = etat.reglages
        verre.cornerRadius = 26 * reglages.taille.echelle
        // Juste au-dessus des icônes du bureau, donc sous toutes les autres fenêtres.
        let sousLesFenetres = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1)
        let niveau = ouverteDepuisLaBarre || reglages.position == .auDessus ? .floating : sousLesFenetres
        let apparence: NSAppearance? = switch reglages.theme {
        case .auto: nil
        case .clair: NSAppearance(named: .aqua)
        case .sombre: NSAppearance(named: .darkAqua)
        }
        for fenetre in [panneau, panneauReglages].compactMap({ $0 }) {
            fenetre.appearance = apparence
        }
        panneau.level = niveau
        panneauReglages?.level = .floating
        // Le verre choisit clair ou sombre d'après le fond d'écran et l'impose à son contenu.
        verre.contentView?.appearance = apparence ?? NSApp.effectiveAppearance
    }

    // MARK: Clavier

    private func echap() -> Bool {
        if etat.edition != nil { return false }
        if reglagesOuverts { fermerReglages() } else if ouverteDepuisLaBarre { rangerDepuisLaBarre() } else if !etat.replie { replierSurLeBureau() } else { return false }
        return true
    }

    /// Repliée, la liste rend le clavier à l'app où l'utilisateur tapait.
    private func replierSurLeBureau() {
        // Avant de replier : retirer la fenêtre interromprait son changement de taille.
        if panneau.isKeyWindow {
            panneau.orderOut(nil)
            panneau.orderFrontRegardless()
        }
        etat.replier(true)
    }

    private var texteAAnnulerDansLaSaisie: Bool {
        guard let editeur = champSaisie?.currentEditor() else { return false }
        return !etat.brouillon.texte.isEmpty || editeur.undoManager?.canUndo == true
    }

    /// Pendant la saisie d'un texte, Cmd+Z reste celui du texte.
    private func annuler() -> Bool {
        guard etat.edition == nil, etat.enMain == nil, surimpression == nil, !texteAAnnulerDansLaSaisie else { return false }
        etat.annuler()
        return true
    }

    func windowDidResignKey(_ notification: Notification) {
        guard let fenetre = notification.object as? NSWindow else { return }
        if fenetre === surimpression?.panneau {
            surimpression?.abandonner()
        } else if fenetre === panneau, surimpression == nil {
            etat.finirEdition(garder: true)
        }
        rangerSiLeClavierEstAilleurs()
    }

    // MARK: Gestes

    func presserEntete(_ evenement: NSEvent) {
        if ouverteDepuisLaBarre { return rangerDepuisLaBarre() }
        panneau.makeFirstResponder(nil)
        panneau.suivi = SuiviPression(depart: evenement.positionEcran, seuil: 4, glisse: SuiviFenetre(self, depart: evenement.positionEcran)) { [self] in
            basculerRepli()
        }
    }

    func basculerRepli() {
        if ouverteDepuisLaBarre { return rangerDepuisLaBarre() }
        fermerReglages()
        if etat.replie { etat.replier(false) } else { replierSurLeBureau() }
    }

    func presserTache(_ id: Tache.ID, _ evenement: NSEvent, clic: @escaping () -> Void) {
        panneau.makeFirstResponder(nil)
        let glisse = SuiviTache(self, id: id, depart: evenement.positionEcran)
        panneau.suivi = SuiviPression(depart: evenement.positionEcran, seuil: 5, glisse: glisse, clic: clic)
    }

    func presserImportance(_ cible: CibleImportance, _ evenement: NSEvent, _ zone: VueZone) {
        // Une tâche en création encore sans titre serait supprimée.
        if etat.liste.trouver(etat.edition?.id)?.enCreation == false { etat.finirEdition(garder: true) }
        panneau.suivi = SuiviEchelle(self, cible: cible, depart: evenement.positionEcran, ancre: zone.cadreEcran)
    }

    fileprivate func deplacerFenetre(a origine: NSPoint) {
        enDeplacement = true
        panneau.setFrameOrigin(origine)
    }

    fileprivate func abandonnerDeplacement(origine: NSPoint) {
        enDeplacement = false
        panneau.setFrameOrigin(origine)
        ajusterFenetre(anime: false)
    }

    fileprivate func fixerFenetre() {
        enDeplacement = false
        let centre = NSPoint(x: panneau.frame.midX, y: panneau.frame.midY)
        let sous = NSScreen.screens.first { $0.frame.contains(centre) } ?? ecran
        let cadre = panneau.frame.ramene(dans: sous.visibleFrame)
        panneau.setFrame(cadre, display: true)
        etat.ancrage = Ancrage(cadre: cadre, ecran: sous.visibleFrame)
        ajusterFenetre(anime: true)
        placerReglages(aCoteDe: panneau.frame)
    }

    fileprivate func montrerEtiquette(_ texte: String, en point: NSPoint) {
        if etiquette == nil {
            let vue = Habillage(etat: etat) { VueEtiquette(texte: texte) }
            let nouvelle = creerFlottant(vue)
            nouvelle.ignoresMouseEvents = true
            nouvelle.alphaValue = 0.9
            nouvelle.setContentSize(NSHostingController(rootView: vue).sizeThatFits(in: CGSize(width: 260, height: 60)))
            etiquette = nouvelle
        }
        guard let etiquette else { return }
        etiquette.setFrameOrigin(NSPoint(x: point.x + 12, y: point.y - 10 - etiquette.frame.height))
        etiquette.orderFrontRegardless()
    }

    fileprivate func retirerEtiquette(versDepart depart: NSPoint?) {
        guard let partante = etiquette else { return }
        etiquette = nil
        guard let depart, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return partante.close() }
        NSAnimationContext.runAnimationGroup { contexte in
            contexte.duration = 0.18
            partante.animator().setFrameOrigin(depart)
            partante.animator().alphaValue = 0
        } completionHandler: {
            MainActor.assumeIsolated { partante.close() }
        }
    }

    fileprivate func viser(_ depot: Depot?) { if cible != depot { cible = depot } }

    /// Près du haut ou du bas de la liste, elle défile pendant qu'on glisse une tâche.
    fileprivate func defiler(sous point: NSPoint) {
        guard let cadre = zoneListe.vue?.cadreEcran, cadre.minX...cadre.maxX ~= point.x else { return }
        let reste = max(0, hauteurListe - cadre.height)
        let pas: CGFloat = point.y < cadre.minY + 26 && point.y > cadre.minY ? 6 : point.y > cadre.maxY - 26 && point.y < cadre.maxY + 8 ? -6 : 0
        let voulu = min(reste, max(0, decalageListe + pas))
        if pas != 0, voulu != decalageListe { defilement.scrollTo(y: voulu) }
    }

    // MARK: Fenêtres au-dessus du widget

    private func creerFlottant(_ contenu: some View) -> Panneau {
        let fenetre = creerPanneau()
        fenetre.contentView = VueHote(rootView: contenu)
        fenetre.delegate = self
        fenetre.level = .popUpMenu
        fenetre.appearance = panneau.appearance
        return fenetre
    }

    private func ouvrirSurimpression(_ fenetre: Panneau, abandonner: @escaping () -> Void) {
        surimpression?.abandonner()
        surimpression = Surimpression(panneau: fenetre, abandonner: abandonner)
        etat.surimpressionOuverte = true
        fenetre.surEchap = {
            abandonner()
            return true
        }
    }

    /// Rend le clavier au widget seulement si on ne l'a pas déjà donné à une autre fenêtre.
    private func fermerSurimpression() {
        guard let ouverte = surimpression else { return }
        let avaitLeClavier = ouverte.panneau.isKeyWindow
        surimpression = nil
        etat.surimpressionOuverte = false
        ouverte.panneau.close()
        if avaitLeClavier { panneau.makeKey() }
    }

    /// `id` absent : l'échéance de la saisie rapide.
    func ouvrirCalendrier(pour id: Tache.ID?, repere: Repere) {
        // Un clic sur le bouton qui a ouvert le calendrier le ferme déjà : ne pas le rouvrir.
        if let derniere = derniereFermeture, derniere.repere === repere, ProcessInfo.processInfo.systemUptime - derniere.heure < 0.4 { return }
        etat.finirEdition(garder: true)
        guard let ancre = repere.vue?.cadreEcran else { return }
        let echeance = id == nil ? etat.brouillon.echeance : etat.liste.trouver(id)?.echeance
        let fermer = { [self] in
            fermerSurimpression()
            derniereFermeture = (repere, ProcessInfo.processInfo.systemUptime)
            if id == nil, panneau.isKeyWindow { activerSaisie() }
        }
        let modele = ModeleCalendrier(echeance: echeance, aujourdhui: etat.aujourdhui) { [self] jour in
            fermer()
            etat.poserEcheance(jour, sur: id)
        }
        let u = etat.reglages.taille.echelle
        let fenetre = creerFlottant(Habillage(etat: etat) { VueCalendrier(modele: modele) })
        fenetre.surTouche = modele.traiter
        ouvrirSurimpression(fenetre, abandonner: fermer)
        let visible = (panneau.screen ?? ecran).visibleFrame.insetBy(dx: 8, dy: 8)
        modele.surHauteur = { [weak fenetre] hauteur in
            let taille = CGSize(width: 264 * u, height: hauteur)
            let auDessous = ancre.minY - 6 - hauteur
            let y = auDessous >= visible.minY ? auDessous : ancre.maxY + 6
            let origine = CGPoint(x: ancre.maxX + 14 * u - taille.width, y: y)
            fenetre?.setFrame(CGRect(origin: origine, size: taille).ramene(dans: visible), display: true)
        }
        modele.surHauteur(VueCalendrier.hauteur(modele, u: u))
        fenetre.makeKeyAndOrderFront(nil)
    }

    fileprivate func ouvrirEchelle(_ modele: ModeleEchelle, cadre: CGRect, abandonner: @escaping () -> Void) -> Panneau {
        let fenetre = creerFlottant(Habillage(etat: etat) { VueEchelle(modele: modele) })
        ouvrirSurimpression(fenetre, abandonner: abandonner)
        fenetre.setFrame(cadre, display: true)
        fenetre.orderFrontRegardless()
        return fenetre
    }

    fileprivate func fermerEchelle(pour cible: CibleImportance) {
        fermerSurimpression()
        if cible == .brouillon { activerSaisie() }
    }

    fileprivate var ecranDuWidget: NSRect { (panneau.screen ?? ecran).visibleFrame }

    func basculerReglages() { reglagesOuverts ? fermerReglages() : ouvrirReglages() }

    private func ouvrirReglages() {
        etat.finirEdition(garder: true)
        let fenetre = creerFlottant(Habillage(etat: etat, suitLaTaille: false) { VueReglages(controleur: self) })
        fenetre.surEchap = { [unowned self] in
            fermerReglages()
            return true
        }
        fenetre.surAnnuler = { [unowned self] in annuler() }
        demarrage.relire()
        fenetre.setContentSize(CGSize(width: 330, height: min(VueReglages.hauteur, ecranDuWidget.height - 56)))
        panneauReglages = fenetre
        reglagesOuverts = true
        appliquerReglages()
        placerReglages(aCoteDe: panneau.frame)
        fenetre.makeKeyAndOrderFront(nil)
    }

    func fermerReglages() {
        guard let fenetre = panneauReglages else { return }
        panneauReglages = nil
        reglagesOuverts = false
        let avaitLeClavier = fenetre.isKeyWindow
        fenetre.close()
        if avaitLeClavier { panneau.makeKey() }
    }

    private func placerReglages(aCoteDe widget: CGRect) {
        guard let fenetre = panneauReglages else { return }
        let visible = ecranDuWidget.insetBy(dx: 12, dy: 12)
        let taille = fenetre.frame.size
        let aGauche = widget.minX - 14 - taille.width
        let x = aGauche >= visible.minX ? aGauche : widget.maxX + 14
        let cadre = CGRect(origin: CGPoint(x: x, y: widget.maxY - taille.height), size: taille).ramene(dans: visible)
        fenetre.setFrame(cadre, display: true)
    }
}

/// Dimensions fixes de la maquette, avant la taille d'affichage.
enum Mesures {
    static let tete: CGFloat = 56
    static let saisie: CGFloat = 50
    static let pied: CGFloat = 47
}

// MARK: - Suivis de souris

/// Distingue un clic d'un glissé : le glissé commence après quelques points de déplacement.
final class SuiviPression: SuiviSouris {
    private let depart: NSPoint
    private let seuil: CGFloat
    private let glisse: SuiviSouris
    private let clic: () -> Void
    private var enGlisse = false

    init(depart: NSPoint, seuil: CGFloat, glisse: SuiviSouris, clic: @escaping () -> Void) {
        self.depart = depart
        self.seuil = seuil
        self.glisse = glisse
        self.clic = clic
    }

    func bouger(vers point: NSPoint) {
        if !enGlisse, hypot(point.x - depart.x, point.y - depart.y) < seuil { return }
        enGlisse = true
        glisse.bouger(vers: point)
    }

    func relacher(en point: NSPoint) { enGlisse ? glisse.relacher(en: point) : clic() }
    func abandonner() { if enGlisse { glisse.abandonner() } }
}

final class SuiviFenetre: SuiviSouris {
    private let controleur: Controleur
    private let origine: NSPoint
    private let depart: NSPoint

    init(_ controleur: Controleur, depart: NSPoint) {
        self.controleur = controleur
        self.depart = depart
        origine = controleur.panneau.frame.origin
    }

    func bouger(vers point: NSPoint) {
        controleur.deplacerFenetre(a: NSPoint(x: origine.x + point.x - depart.x, y: origine.y + point.y - depart.y))
    }

    func relacher(en point: NSPoint) { controleur.fixerFenetre() }
    func abandonner() { controleur.abandonnerDeplacement(origine: origine) }
}

final class SuiviTache: SuiviSouris {
    private let controleur: Controleur
    private let id: Tache.ID
    private let depart: NSPoint
    private var position: NSPoint
    private weak var zoneSurvolee: VueZone?
    private var ouverture: Timer?
    private var defilement: Timer?

    init(_ controleur: Controleur, id: Tache.ID, depart: NSPoint) {
        self.controleur = controleur
        self.id = id
        self.depart = depart
        position = depart
    }

    func bouger(vers point: NSPoint) {
        position = point
        let etat = controleur.etat
        if etat.enMain == nil {
            etat.prendre(id)
            defilement = .scheduledTimer(withTimeInterval: 1 / 60, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.defiler() }
            }
        }
        controleur.montrerEtiquette(etat.liste.trouver(id)?.texte ?? "", en: point)
        viser()
    }

    private func defiler() {
        controleur.defiler(sous: position)
        viser()
    }

    @discardableResult
    private func viser() -> Depot? {
        let zone = controleur.zones.zoneDeDepot(sous: position)
        let liste = controleur.etat.liste
        let permis = zone?.depot.flatMap { liste.peutRanger(id, dans: $0) ? $0 : nil }
        controleur.viser(permis)
        let surPlace = zone?.depot == .tache(id) || zone?.depot == liste.trouver(id)?.parent.map(Depot.tache)
        (zone == nil || permis != nil || surPlace ? NSCursor.closedHand : .operationNotAllowed).set()
        if zone !== zoneSurvolee {
            zoneSurvolee = zone
            ouverture?.invalidate()
            if zone != nil {
                ouverture = .scheduledTimer(withTimeInterval: 0.65, repeats: false) { [weak self] _ in
                    MainActor.assumeIsolated { self?.ouvrirZone() }
                }
            }
        }
        return permis
    }

    private func ouvrirZone() {
        guard let zone = zoneSurvolee, let depot = zone.depot else { return }
        controleur.etat.ouvrirSousLaSouris(depot, estRetour: zone.estRetour)
        zoneSurvolee = nil
    }

    func relacher(en point: NSPoint) {
        position = point
        let depot = viser()
        terminer(reussi: depot != nil)
        controleur.etat.lacher(sur: depot)
    }

    func abandonner() {
        terminer(reussi: false)
        controleur.etat.lacher(sur: nil)
    }

    private func terminer(reussi: Bool) {
        ouverture?.invalidate()
        defilement?.invalidate()
        controleur.viser(nil)
        controleur.retirerEtiquette(versDepart: reussi ? nil : depart)
        NSCursor.arrow.set()
    }
}

/// L'échelle d'importance. Relâcher après un glissé valide ; un simple clic la laisse ouverte.
final class SuiviEchelle: SuiviSouris {
    private let controleur: Controleur
    private let cible: CibleImportance
    private let depart: NSPoint
    private let hautEcran: CGFloat
    private let modele: ModeleEchelle
    private var fenetre: Panneau?
    private var aBouge = false

    init(_ controleur: Controleur, cible: CibleImportance, depart: NSPoint, ancre: NSRect) {
        self.controleur = controleur
        self.cible = cible
        self.depart = depart
        let visible = controleur.ecranDuWidget
        let u = controleur.etat.reglages.taille.echelle
        hautEcran = visible.maxY
        let echelle = EchelleImportance(
            depart: controleur.etat.importanceEnregistree(cible),
            centre: visible.maxY - ancre.midY,
            hauteurEcran: visible.height,
            unite: u
        )
        modele = ModeleEchelle(echelle: echelle, haut: echelle.y(de: 10) - 22 * u)
        let hauteur = echelle.y(de: 0) + 22 * u - modele.haut
        let x = min(ancre.midX - 28 * u, visible.maxX - 62 * u)
        let cadre = CGRect(x: x, y: hautEcran - modele.haut - hauteur, width: 56 * u, height: hauteur)
        fenetre = controleur.ouvrirEchelle(modele, cadre: cadre) { [self] in abandonner() }
        modele.survoler = { [unowned self] point in montrer(y: hautEcran - point.y) }
        modele.quitter = { [unowned self] in montrer(y: modele.echelle.centre) }
        modele.choisir = { [unowned self] point in
            montrer(y: hautEcran - point.y)
            valider()
        }
    }

    private func montrer(y: CGFloat) {
        modele.valeur = modele.echelle.valeur(en: y)
        controleur.etat.previsualiserImportance(modele.entiere, pour: cible)
    }

    func bouger(vers point: NSPoint) {
        if abs(point.y - depart.y) > 3 { aBouge = true }
        if aBouge { montrer(y: modele.echelle.centre + depart.y - point.y) }
    }

    func relacher(en point: NSPoint) {
        if aBouge { valider() } else { fenetre?.makeKey() }
    }

    private func valider() {
        let valeur = modele.entiere
        fermer()
        controleur.etat.reglerImportance(valeur, pour: cible)
    }

    func abandonner() {
        controleur.etat.abandonnerImportance()
        fermer()
    }

    private func fermer() {
        guard fenetre != nil else { return }
        fenetre = nil
        controleur.fermerEchelle(pour: cible)
    }
}
