import AppKit
@testable import Interface
import Noyau

/// Se croit active sans jamais prendre le clavier : sinon elle capterait ce que l'utilisateur tape ailleurs.
final class PanneauDeRecette: Panneau {
    static var clavierAilleurs = false
    override var canBecomeKey: Bool { false }
    override var isKeyWindow: Bool { !Self.clavierAilleurs }
}

/// Envoie des événements aux vraies fenêtres, comme le ferait macOS, et vérifie ce qui en résulte.
final class Pilote {
    let controleur: Controleur
    let stockage: Stockage
    private let dossierImages: URL?
    private(set) var echecs = 0
    private var numero = 0

    var etat: Etat { controleur.etat }
    var panneau: Panneau { controleur.panneau }

    init(taches: [Tache], ouverts: Set<Tache.ID>, dossierImages: URL?) throws {
        stockage = Stockage(dossier: FileManager.default.temporaryDirectory.appendingPathComponent("digilist-recette-\(UUID())"))
        self.dossierImages = dossierImages
        var contenu = Contenu()
        contenu.taches = taches
        contenu.prochainId = (taches.map(\.id).max() ?? 0) + 1
        contenu.groupesOuverts = ouverts
        try stockage.ecrire(contenu)
        controleur = Controleur(etat: Etat(stockage: stockage), demarrage: Demarrage(service: nil), creerPanneau: { PanneauDeRecette() })
        controleur.placerSurLeBureau()
    }

    func nettoyer() {
        controleur.panneau.close()
        try? FileManager.default.removeItem(at: stockage.dossier)
    }

    // MARK: Vérifier

    func verifier(_ nom: String, _ condition: () -> Bool) async {
        let fin = Date().addingTimeInterval(3)
        while !condition(), Date() < fin { try? await Task.sleep(for: .milliseconds(20)) }
        let reussi = condition()
        if !reussi { echecs += 1 }
        print(reussi ? "  ok     \(nom)" : "  ÉCHEC  \(nom)")
    }

    /// Attend que la fenêtre ait fini de changer de taille et que les lignes soient en place.
    func stabiliser() async {
        var precedent: [NSRect] = []
        var identiques = 0
        for _ in 0..<150 where identiques < 6 {
            try? await Task.sleep(for: .milliseconds(20))
            let cadres = [panneau.frame] + zones(dans: panneau).map(\.cadreEcran)
            identiques = cadres == precedent ? identiques + 1 : 0
            precedent = cadres
        }
    }

    func photographierVue(_ vue: NSView?, _ nom: String) {
        guard let dossierImages, let vue, let image = vue.bitmapImageRepForCachingDisplay(in: vue.bounds) else { return }
        vue.cacheDisplay(in: vue.bounds, to: image)
        numero += 1
        try? image.representation(using: .png, properties: [:])?.write(to: dossierImages.appendingPathComponent(String(format: "%02d-%@.png", numero, nom)))
    }

    func photographier(_ nom: String, _ fenetre: NSWindow? = nil) async {
        guard let dossierImages else { return }
        await stabiliser()
        // Fondu de macOS au changement d'apparence.
        try? await Task.sleep(for: .milliseconds(500))
        typealias Capture = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
        // Retirée du SDK mais présente dans macOS ; photographier ses propres fenêtres ne demande aucun droit.
        let capturer = unsafeBitCast(dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGWindowListCreateImage"), to: Capture?.self)
        guard let image = capturer?(.null, 8, UInt32((fenetre ?? panneau).windowNumber), 1)?.takeRetainedValue() else { return }
        numero += 1
        let fichier = dossierImages.appendingPathComponent(String(format: "%02d-%@.png", numero, nom))
        try? NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?.write(to: fichier)
    }

    // MARK: Trouver

    func zones(dans fenetre: NSWindow) -> [VueZone] {
        var trouvees: [VueZone] = []
        func parcourir(_ vue: NSView) {
            if let zone = vue as? VueZone { trouvees.append(zone) }
            vue.subviews.forEach(parcourir)
        }
        if let racine = fenetre.contentView { parcourir(racine) }
        return trouvees
    }

    func ligne(_ id: Tache.ID) -> NSRect {
        guard let zone = controleur.zones.zone(du: .tache(id)) else {
            echecs += 1
            print("  ÉCHEC  ligne \(id) introuvable à l'écran")
            return .zero
        }
        return zone.cadreEcran
    }

    private func dansLaLigne(_ id: Tache.ID, _ critere: (VueZone) -> Bool) -> NSRect {
        let cadre = ligne(id).insetBy(dx: -2, dy: -12)
        return zones(dans: panneau).first { critere($0) && cadre.contains($0.cadreEcran) }?.cadreEcran ?? .zero
    }

    func titre(_ id: Tache.ID) -> NSRect { dansLaLigne(id) { $0.curseur == .iBeam } }
    func importance(_ id: Tache.ID) -> NSRect { dansLaLigne(id) { $0.curseur == .resizeUpDown } }
    func caseACocher(_ id: Tache.ID) -> NSPoint { NSPoint(x: ligne(id).minX + 39, y: ligne(id).midY) }
    func chevron(_ id: Tache.ID) -> NSPoint { NSPoint(x: ligne(id).minX + 14, y: ligne(id).midY) }

    /// Les outils d'une ligne n'apparaissent qu'au survol.
    private func survoler(_ id: Tache.ID) async {
        controleur.zones.zone(du: .tache(id))?.surSurvol?(true)
        await stabiliser()
    }

    /// Le + est le bouton le plus à droite avant l'importance ; le calendrier est juste à sa gauche.
    func boutonPlus(_ id: Tache.ID) async -> NSPoint {
        await survoler(id)
        let cadre = ligne(id)
        let boutons = zones(dans: panneau).map(\.cadreEcran).filter { bouton in
            let bonneTaille = abs(bouton.width - 24) < 1 && abs(bouton.height - 26) < 1
            return bonneTaille && cadre.insetBy(dx: 0, dy: -5).contains(bouton)
        }
        let dernier = boutons.max { $0.minX < $1.minX }
        return dernier?.centre ?? .zero
    }

    func boutonCalendrier(_ id: Tache.ID) async -> NSPoint {
        let plus = await boutonPlus(id)
        return NSPoint(x: plus.x - 24, y: plus.y)
    }

    var contenuSombre: Bool {
        let contenu = (panneau.contentView as? NSGlassEffectView)?.contentView
        return contenu?.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
    }

    var entete: NSPoint { NSPoint(x: panneau.frame.minX + 60, y: panneau.frame.maxY - 28) }
    var saisie: NSPoint { NSPoint(x: panneau.frame.minX + 80, y: panneau.frame.maxY - 76) }
    var boutonReglages: NSPoint { NSPoint(x: panneau.frame.maxX - 26, y: panneau.frame.minY + 23) }
    var interrupteurTerminees: NSPoint { NSPoint(x: panneau.frame.minX + 37, y: panneau.frame.minY + 23) }

    // MARK: Agir

    private func evenementSouris(_ type: NSEvent.EventType, _ point: NSPoint, _ fenetre: NSWindow) -> NSEvent? {
        NSEvent.mouseEvent(
            with: type, location: fenetre.convertPoint(fromScreen: point), modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: fenetre.windowNumber,
            context: nil, eventNumber: 0, clickCount: 1, pressure: type == .leftMouseUp ? 0 : 1
        )
    }

    private func souris(_ type: NSEvent.EventType, _ point: NSPoint, _ fenetre: NSWindow) {
        evenementSouris(type, point, fenetre).map(fenetre.sendEvent)
    }

    private func estUnChampDeTexte(_ point: NSPoint, _ fenetre: NSWindow) -> Bool {
        let vue = fenetre.contentView?.superview?.hitTest(fenetre.convertPoint(fromScreen: point))
        return vue is NSTextField || vue is NSTextView
    }

    func presser(_ point: NSPoint, _ fenetre: NSWindow? = nil) async {
        souris(.leftMouseDown, point, fenetre ?? panneau)
        try? await Task.sleep(for: .milliseconds(30))
    }

    func relacher(_ point: NSPoint, _ fenetre: NSWindow? = nil) async {
        souris(.leftMouseUp, point, fenetre ?? panneau)
        try? await Task.sleep(for: .milliseconds(30))
    }

    func cliquer(_ point: NSPoint, _ fenetre: NSWindow? = nil) async {
        let cible = fenetre ?? panneau
        if estUnChampDeTexte(point, cible), let relachement = evenementSouris(.leftMouseUp, point, cible) {
            // Un champ de texte attend lui-même le relâchement dans la file d'événements.
            NSApp.postEvent(relachement, atStart: false)
            souris(.leftMouseDown, point, cible)
            return await stabiliser()
        }
        await presser(point, fenetre)
        await relacher(point, fenetre)
        await stabiliser()
    }

    func glisser(vers point: NSPoint, depuis depart: NSPoint) async {
        for etape in 1...8 {
            let t = CGFloat(etape) / 8
            souris(.leftMouseDragged, NSPoint(x: depart.x + (point.x - depart.x) * t, y: depart.y + (point.y - depart.y) * t), panneau)
            try? await Task.sleep(for: .milliseconds(12))
        }
    }

    func deplacer(_ depart: NSPoint, vers arrivee: NSPoint) async {
        await presser(depart)
        await glisser(vers: arrivee, depuis: depart)
        await relacher(arrivee)
        await stabiliser()
    }

    func touche(_ code: UInt16, _ caracteres: String, _ modificateurs: NSEvent.ModifierFlags = [], _ fenetre: NSWindow? = nil) async {
        let cible = fenetre ?? panneau
        let evenement = NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: modificateurs, timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: cible.windowNumber, context: nil, characters: caracteres, charactersIgnoringModifiers: caracteres, isARepeat: false, keyCode: code
        )
        if let evenement {
            if modificateurs.contains(.command) {
                // Le menu Édition envoie undo: au champ actif quand la fenêtre ne traite pas Cmd+Z elle-même.
                if !cible.performKeyEquivalent(with: evenement) { cible.firstResponder?.tryToPerform(Selector(("undo:")), with: nil) }
            } else { cible.sendEvent(evenement) }
        }
        try? await Task.sleep(for: .milliseconds(30))
    }

    /// Ce que macOS signale quand on clique dans une autre app.
    func cliquerAilleurs() async {
        PanneauDeRecette.clavierAilleurs = true
        controleur.windowDidResignKey(Notification(name: NSWindow.didResignKeyNotification, object: panneau))
        await stabiliser()
        PanneauDeRecette.clavierAilleurs = false
    }

    func ecrire(_ texte: String) async {
        (panneau.firstResponder as? NSTextView)?.insertText(texte, replacementRange: NSRange(location: NSNotFound, length: 0))
        try? await Task.sleep(for: .milliseconds(30))
    }

    func entree() async { await touche(Touche.entree, "\r") }
    func echap(_ fenetre: NSWindow? = nil) async { await touche(Touche.echap, "\u{1b}", [], fenetre) }
    func tabulation(arriere: Bool = false) async { await touche(48, arriere ? "\u{19}" : "\t", arriere ? .shift : []) }
    func annuler() async {
        await touche(6, "z", .command)
        await stabiliser()
    }

    var enregistre: Contenu? {
        guard case .lu(let contenu) = stockage.lire() else { return nil }
        return contenu
    }
}

extension NSRect {
    var centre: NSPoint { NSPoint(x: midX, y: midY) }
}
