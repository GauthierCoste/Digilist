import AppKit
import Noyau
import SwiftUI

/// Le titre en cours de modification. NSTextView plutôt que TextField : il faut placer
/// le curseur à l'endroit du clic et intercepter Tab, Entrée et Retour arrière.
struct EditeurTitre: NSViewRepresentable {
    let etat: Etat
    let edition: Edition
    let police: NSFont
    let encre: NSColor
    let accent: NSColor

    func makeCoordinator() -> Coordinateur { Coordinateur(etat: etat, jeton: edition.jeton) }

    func makeNSView(context: Context) -> VueTexte {
        let vue = VueTexte.creer()
        vue.string = edition.texte
        vue.pointDuClic = edition.pointDuClic
        vue.delegate = context.coordinator
        vue.setAccessibilityLabel("Titre de la tâche")
        return vue
    }

    func updateNSView(_ vue: VueTexte, context: Context) {
        if vue.font != police { vue.font = police }
        vue.textColor = encre
        vue.insertionPointColor = accent
    }

    func sizeThatFits(_ proposition: ProposedViewSize, nsView: VueTexte, context: Context) -> CGSize? {
        guard let largeur = proposition.width, largeur.isFinite, largeur > 0 else { return nil }
        return CGSize(width: largeur, height: nsView.hauteur(pour: largeur))
    }

    final class Coordinateur: NSObject, NSTextViewDelegate {
        private let etat: Etat
        private let jeton: Int
        private let annulation = UndoManager()

        init(etat: Etat, jeton: Int) {
            self.etat = etat
            self.jeton = jeton
        }

        /// Sans pile propre à chaque titre, Cmd+Z reprendrait la frappe du titre précédent.
        func undoManager(for view: NSTextView) -> UndoManager? { annulation }

        func textDidChange(_ notification: Notification) {
            guard let vue = notification.object as? NSTextView else { return }
            etat.saisir(vue.string, jeton: jeton)
        }

        func textDidEndEditing(_ notification: Notification) {
            etat.finirEdition(garder: true, jeton: jeton)
        }

        func textView(_ vue: NSTextView, doCommandBy commande: Selector) -> Bool {
            switch commande {
            case #selector(NSResponder.insertNewline(_:)):
                etat.entreePendantEdition()
            case #selector(NSResponder.cancelOperation(_:)):
                etat.finirEdition(garder: false, jeton: jeton)
            case #selector(NSResponder.deleteBackward(_:)) where vue.string.isEmpty:
                etat.retourArriereSurTitreVide()
            case #selector(NSResponder.insertTab(_:)):
                etat.indenter(versLInterieur: true)
            case #selector(NSResponder.insertBacktab(_:)):
                etat.indenter(versLInterieur: false)
            default:
                return false
            }
            return true
        }
    }
}

final class VueTexte: NSTextView {
    var pointDuClic: CGPoint?
    private var curseurPlace = false

    static func creer() -> VueTexte {
        let stockage = NSTextStorage()
        let gestionnaire = NSLayoutManager()
        let conteneur = NSTextContainer(size: NSSize(width: 100, height: CGFloat.greatestFiniteMagnitude))
        conteneur.lineFragmentPadding = 0
        conteneur.widthTracksTextView = true
        gestionnaire.addTextContainer(conteneur)
        stockage.addLayoutManager(gestionnaire)
        let vue = VueTexte(frame: .zero, textContainer: conteneur)
        vue.textContainerInset = .zero
        vue.drawsBackground = false
        vue.isRichText = false
        vue.allowsUndo = true
        vue.isVerticallyResizable = false
        vue.isAutomaticQuoteSubstitutionEnabled = false
        vue.isAutomaticDashSubstitutionEnabled = false
        return vue
    }

    func hauteur(pour largeur: CGFloat) -> CGFloat {
        guard let conteneur = textContainer, let gestionnaire = layoutManager else { return 0 }
        if frame.width != largeur { setFrameSize(NSSize(width: largeur, height: frame.height)) }
        gestionnaire.ensureLayout(for: conteneur)
        let uneLigne = gestionnaire.defaultLineHeight(for: font ?? .systemFont(ofSize: 14))
        return ceil(max(uneLigne, gestionnaire.usedRect(for: conteneur).height))
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard window != nil else { return }
        // Au tour suivant : la vue n'a pas encore sa taille, donc pas de position de curseur.
        DispatchQueue.main.async { [weak self] in self?.prendreLeClavier() }
    }

    private func prendreLeClavier() {
        guard let window, window.firstResponder !== self else { return }
        window.makeFirstResponder(self)
        guard !curseurPlace else { return }
        curseurPlace = true
        let fin = (string as NSString).length
        let position = pointDuClic.map { characterIndexForInsertion(at: $0) } ?? fin
        setSelectedRange(NSRange(location: min(position, fin), length: 0))
    }
}
