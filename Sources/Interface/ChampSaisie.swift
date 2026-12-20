import AppKit
import Noyau
import SwiftUI

/// Le champ de saisie rapide. NSTextField plutôt que TextField : SwiftUI ne suit pas
/// la perte du clavier quand un clic ailleurs dans le widget le retire au champ.
struct ChampSaisie: NSViewRepresentable {
    let controleur: Controleur
    let police: NSFont
    let encre: NSColor
    let accent: NSColor
    @Binding var actif: Bool

    func makeCoordinator() -> Coordinateur { Coordinateur(etat: controleur.etat) }

    func makeNSView(context: Context) -> VueChamp {
        let champ = VueChamp()
        champ.isBordered = false
        champ.drawsBackground = false
        champ.focusRingType = .none
        champ.usesSingleLineMode = true
        champ.cell?.isScrollable = true
        champ.delegate = context.coordinator
        champ.setAccessibilityLabel("Nouvelle tâche")
        controleur.champSaisie = champ
        return champ
    }

    func updateNSView(_ champ: VueChamp, context: Context) {
        let texte = controleur.etat.brouillon.texte
        if champ.stringValue != texte {
            champ.stringValue = texte
            champ.currentEditor()?.undoManager?.removeAllActions()
        }
        champ.font = police
        champ.textColor = encre
        champ.couleurCurseur = accent
        champ.surActivation = { actif = $0 }
        context.coordinator.surFin = { actif = false }
    }

    final class Coordinateur: NSObject, NSTextFieldDelegate {
        private let etat: Etat
        var surFin: () -> Void = {}

        init(etat: Etat) { self.etat = etat }

        func controlTextDidChange(_ notification: Notification) {
            guard let champ = notification.object as? NSTextField else { return }
            etat.brouillon.texte = champ.stringValue
        }

        func controlTextDidEndEditing(_ notification: Notification) { surFin() }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy commande: Selector) -> Bool {
            switch commande {
            case #selector(NSResponder.insertNewline(_:)):
                etat.validerBrouillon()
            case #selector(NSResponder.moveUp(_:)):
                etat.reglerImportance(etat.brouillon.importance + 1, pour: .brouillon)
            case #selector(NSResponder.moveDown(_:)):
                etat.reglerImportance(etat.brouillon.importance - 1, pour: .brouillon)
            default:
                return false
            }
            return true
        }
    }
}

final class VueChamp: NSTextField {
    var surActivation: (Bool) -> Void = { _ in }
    var couleurCurseur = NSColor.controlAccentColor {
        didSet { colorerCurseur() }
    }

    private func colorerCurseur() { (currentEditor() as? NSTextView)?.insertionPointColor = couleurCurseur }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func becomeFirstResponder() -> Bool {
        let accepte = super.becomeFirstResponder()
        if accepte {
            colorerCurseur()
            surActivation(true)
        }
        return accepte
    }
}
