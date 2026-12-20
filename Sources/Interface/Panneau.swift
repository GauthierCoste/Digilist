import AppKit
import Noyau
import SwiftUI

/// Un geste de souris en cours, du bouton pressé au bouton relâché. Positions en coordonnées d'écran.
protocol SuiviSouris: AnyObject {
    func bouger(vers point: NSPoint)
    func relacher(en point: NSPoint)
    func abandonner()
}

/// Fenêtre sans bordure qui reçoit le clavier sans activer l'app.
class Panneau: NSPanel {
    var suivi: SuiviSouris?
    /// Rendent vrai quand la touche est traitée.
    var surEchap: () -> Bool = { false }
    var surTouche: (NSEvent) -> Bool = { _ in false }
    var surAnnuler: () -> Bool = { false }

    init() {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
    }

    override var canBecomeKey: Bool { true }
    func abandonnerSuivi() {
        let abandonne = suivi
        suivi = nil
        abandonne?.abandonner()
    }

    override var canBecomeMain: Bool { false }

    override func sendEvent(_ event: NSEvent) {
        switch event.type {
        // Un relâchement perdu (veille, verrouillage) laisserait l'ancienne tâche en main.
        case .leftMouseDown:
            abandonnerSuivi()
            super.sendEvent(event)
        // Le suivi passe par la fenêtre : la ligne pressée peut disparaître pendant le geste.
        case .leftMouseDragged:
            guard let suivi else { return super.sendEvent(event) }
            suivi.bouger(vers: event.positionEcran)
        case .leftMouseUp:
            guard let fini = suivi else { return super.sendEvent(event) }
            suivi = nil
            fini.relacher(en: event.positionEcran)
        case .keyDown where event.keyCode == Touche.echap && !saisieComposeeEnCours:
            if suivi != nil {
                abandonnerSuivi()
            } else if !surEchap() {
                super.sendEvent(event)
            }
        case .keyDown where surTouche(event):
            break
        default:
            super.sendEvent(event)
        }
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let touches = event.modifierFlags.intersection([.command, .shift, .option, .control])
        if touches == .command, event.charactersIgnoringModifiers?.lowercased() == "z", surAnnuler() { return true }
        return super.performKeyEquivalent(with: event)
    }

    private var saisieComposeeEnCours: Bool { (firstResponder as? NSTextView)?.hasMarkedText() ?? false }
}

enum Touche {
    static let echap: UInt16 = 53
    static let entree: UInt16 = 36
    static let entreePaveNumerique: UInt16 = 76
    static let gauche: UInt16 = 123
    static let droite: UInt16 = 124
    static let bas: UInt16 = 125
    static let haut: UInt16 = 126
}

extension NSEvent {
    /// Position au moment du geste, juste même si la fenêtre a bougé depuis.
    var positionEcran: NSPoint {
        guard let point = cgEvent?.location, let principal = NSScreen.screens.first else { return NSEvent.mouseLocation }
        return NSPoint(x: point.x, y: principal.frame.maxY - point.y)
    }
}

/// Le premier clic agit tout de suite, même si la fenêtre n'a pas le clavier.
final class VueHote<Contenu: View>: NSHostingView<Contenu> {
    required init(rootView: Contenu) {
        super.init(rootView: rootView)
        sizingOptions = []
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// Zone invisible posée derrière un élément : survol, pression, dépôt et position à l'écran.
final class VueZone: NSView {
    var depot: Depot?
    var estRetour = false
    var surPression: ((NSEvent, VueZone) -> Void)?
    var surSurvol: ((Bool) -> Void)?
    var surMouvement: ((NSPoint) -> Void)?
    var curseur: NSCursor?

    override var isFlipped: Bool { true }
    override var mouseDownCanMoveWindow: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { surPression == nil ? nil : super.hitTest(point) }
    override func mouseDown(with event: NSEvent) { surPression?(event, self) }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        guard surSurvol != nil || surMouvement != nil || curseur != nil else { return }
        // activeAlways : le widget doit réagir au survol pendant qu'une autre app est active.
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect], owner: self))
    }

    override func mouseEntered(with event: NSEvent) {
        surSurvol?(true)
        curseur?.set()
    }

    override func mouseExited(with event: NSEvent) {
        surSurvol?(false)
        if curseur != nil { NSCursor.arrow.set() }
    }

    override func mouseMoved(with event: NSEvent) { surMouvement?(event.positionEcran) }

    var cadreEcran: NSRect { window?.convertToScreen(convert(bounds, to: nil)) ?? .zero }

    /// visibleRect peut dépasser les limites de la vue depuis macOS 14.
    var cadreVisibleEcran: NSRect { window?.convertToScreen(convert(visibleRect.intersection(bounds), to: nil)) ?? .zero }
}

/// Retient la vue AppKit d'un bouton SwiftUI, pour ouvrir un calendrier à côté.
final class Repere {
    weak var vue: VueZone?
}

struct Zone: NSViewRepresentable {
    var depot: Depot?
    var estRetour = false
    var curseur: NSCursor?
    var repere: Repere?
    var registre: RegistreZones?
    var survol: ((Bool) -> Void)?
    var mouvement: ((NSPoint) -> Void)?
    var pression: ((NSEvent, VueZone) -> Void)?

    func makeNSView(context: Context) -> VueZone {
        let vue = VueZone()
        registre?.ajouter(vue)
        repere?.vue = vue
        return vue
    }

    func updateNSView(_ vue: VueZone, context: Context) {
        vue.depot = depot
        vue.estRetour = estRetour
        vue.curseur = curseur
        vue.surSurvol = survol
        vue.surMouvement = mouvement
        vue.surPression = pression
        repere?.vue = vue
    }
}

/// Toutes les zones de dépôt à l'écran.
final class RegistreZones {
    private let zones = NSHashTable<VueZone>.weakObjects()

    func ajouter(_ vue: VueZone) { zones.add(vue) }

    /// La plus petite zone sous le point : une tuile passe avant le dossier qui la contient.
    func zoneDeDepot(sous point: NSPoint) -> VueZone? {
        zones.allObjects
            .filter { $0.depot != nil && $0.window != nil && !$0.isHiddenOrHasHiddenAncestor && $0.cadreVisibleEcran.contains(point) }
            .min { $0.cadreEcran.width * $0.cadreEcran.height < $1.cadreEcran.width * $1.cadreEcran.height }
    }

    func zone(du depot: Depot) -> VueZone? {
        zones.allObjects.first { $0.depot == depot && $0.window != nil }
    }
}
