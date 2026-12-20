import AppKit
import Noyau
import Observation
import ServiceManagement

/// Lancement à l'ouverture de session. macOS garde ce réglage, l'app ne fait que le lire et le changer.
@Observable
final class Demarrage {
    private(set) var actif = false
    private(set) var message: String?
    @ObservationIgnored private let service: SMAppService?

    /// Sans service, rien n'est inscrit dans macOS : c'est le cas pendant la recette.
    init(service: SMAppService?) {
        self.service = service
        relire()
    }

    func relire() {
        guard let service else { return }
        actif = service.status == .enabled
        message = service.status == .requiresApproval ? "À autoriser dans Réglages Système, Général, Ouverture." : nil
    }

    func regler(_ oui: Bool) {
        guard let service else {
            actif = oui
            return
        }
        guard oui != (service.status == .enabled) else { return }
        do {
            if oui { try service.register() } else { try service.unregister() }
            relire()
        } catch {
            relire()
            message = message ?? "macOS a refusé : \(error.localizedDescription)"
        }
    }
}

public final class Application: NSObject, NSApplicationDelegate {
    private var controleur: Controleur?
    private var iconeBarre: NSStatusItem?
    private var signalArret: DispatchSourceSignal?

    public static func lancer() {
        let application = NSApplication.shared
        let delegue = Application()
        application.delegate = delegue
        application.setActivationPolicy(.accessory)
        withExtendedLifetime(delegue) { application.run() }
    }

    public func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = Self.menuEdition()
        let etat = Etat(stockage: Stockage(dossier: Stockage.dossierParDefaut))
        let controleur = Controleur(etat: etat, demarrage: Demarrage(service: .mainApp))
        self.controleur = controleur
        creerIconeBarre()
        controleur.placerSurLeBureau()
        quitterProprementSurSignal()
    }

    /// scripts/installer.sh arrête l'app par ce signal : le titre en cours de saisie doit être gardé.
    private func quitterProprementSurSignal() {
        signal(SIGTERM, SIG_IGN)
        let source = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        source.setEventHandler { NSApp.terminate(nil) }
        source.resume()
        signalArret = source
    }

    public func applicationWillTerminate(_ notification: Notification) {
        controleur?.etat.finirEdition(garder: true)
        controleur?.etat.enregistrer()
    }

    /// Ouvrir l'app une seconde fois montre la liste, même si macOS cache l'icône faute de place.
    public func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        controleur?.ouvrirDepuisLaBarre()
        return false
    }

    /// Sans ce menu, Cmd+C, Cmd+V et Cmd+Z ne marchent pas dans les champs de texte.
    static func menuEdition() -> NSMenu {
        let edition = NSMenu(title: "Édition")
        edition.addItem(withTitle: "Annuler", action: Selector(("undo:")), keyEquivalent: "z")
        edition.addItem(withTitle: "Couper", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edition.addItem(withTitle: "Copier", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edition.addItem(withTitle: "Coller", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edition.addItem(withTitle: "Tout sélectionner", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        let element = NSMenuItem()
        element.submenu = edition
        let principal = NSMenu()
        principal.addItem(NSMenuItem())
        principal.addItem(element)
        return principal
    }

    private func creerIconeBarre() {
        let icone = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        icone.button?.image = NSImage(systemSymbolName: "checklist", accessibilityDescription: "Digilist")
        icone.button?.target = self
        icone.button?.action = #selector(cliquerIcone)
        icone.button?.sendAction(on: [.leftMouseDown, .rightMouseUp])
        controleur?.cadreIcone = { [weak icone] in
            guard let bouton = icone?.button else { return nil }
            return bouton.window?.convertToScreen(bouton.convert(bouton.bounds, to: nil))
        }
        iconeBarre = icone
    }

    @objc private func cliquerIcone() {
        let evenement = NSApp.currentEvent
        let secondaire = evenement?.type == .rightMouseUp || evenement?.modifierFlags.contains(.control) == true
        if secondaire { montrerMenu() } else { controleur?.cliquerIcone() }
    }

    private func montrerMenu() {
        guard let icone = iconeBarre, let controleur else { return }
        let menu = NSMenu()
        let bureau = menu.addItem(withTitle: "Garder sur le bureau", action: #selector(basculerBureau), keyEquivalent: "")
        bureau.target = self
        bureau.state = controleur.etat.reglages.surLeBureau ? .on : .off
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quitter Digilist", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "")
        // Un menu attaché en permanence remplacerait l'ouverture de la liste au clic simple.
        icone.menu = menu
        icone.button?.performClick(nil)
        icone.menu = nil
    }

    @objc private func basculerBureau() {
        guard let controleur else { return }
        controleur.garderSurLeBureau(!controleur.etat.reglages.surLeBureau)
    }
}
