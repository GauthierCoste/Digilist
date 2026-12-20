import AppKit
import Observation

/// L'icône de la barre des menus et le petit nombre de tâches à faire à côté.
final class IconeBarre: NSObject {
    private let controleur: Controleur
    private let element = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    var bouton: NSStatusBarButton? { element.button }

    init(controleur: Controleur) {
        self.controleur = controleur
        super.init()
        bouton?.image = NSImage(systemSymbolName: "checklist", accessibilityDescription: nil)
        bouton?.imagePosition = .imageLeading
        bouton?.font = .monospacedDigitSystemFont(ofSize: 10, weight: .semibold)
        bouton?.target = self
        bouton?.action = #selector(cliquer)
        bouton?.sendAction(on: [.leftMouseDown, .rightMouseUp])
        controleur.cadreIcone = { [weak self] in
            guard let bouton = self?.bouton else { return nil }
            return bouton.window?.convertToScreen(bouton.convert(bouton.bounds, to: nil))
        }
        suivreLeNombre()
    }

    func retirer() { NSStatusBar.system.removeStatusItem(element) }

    private func suivreLeNombre() {
        let etat = controleur.etat
        let nombre = withObservationTracking { etat.nombreDansLaBarre } onChange: { [weak self] in
            // Prévenu avant le changement : la nouvelle valeur se lit au tour suivant.
            Task { @MainActor in self?.suivreLeNombre() }
        }
        bouton?.title = nombre.map(String.init) ?? ""
        bouton?.setAccessibilityLabel(nombre.map { "Digilist, \($0) \(etat.reglages.comptage.libelle(pour: $0))" } ?? "Digilist")
    }

    @objc private func cliquer() {
        let evenement = NSApp.currentEvent
        let secondaire = evenement?.type == .rightMouseUp || evenement?.modifierFlags.contains(.control) == true
        if secondaire { montrerMenu() } else { controleur.cliquerIcone() }
    }

    private func montrerMenu() {
        let menu = NSMenu()
        let bureau = menu.addItem(withTitle: "Garder sur le bureau", action: #selector(basculerBureau), keyEquivalent: "")
        bureau.target = self
        bureau.state = controleur.etat.reglages.surLeBureau ? .on : .off
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quitter Digilist", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")
        // Un menu attaché en permanence remplacerait l'ouverture de la liste au clic simple.
        element.menu = menu
        bouton?.performClick(nil)
        element.menu = nil
    }

    @objc private func basculerBureau() { controleur.garderSurLeBureau(!controleur.etat.reglages.surLeBureau) }
}
