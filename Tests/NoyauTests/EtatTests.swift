import Foundation
import Testing
@testable import Noyau

let vendredi = Jour("2026-12-18")!

private let racineDesTests = FileManager.default.temporaryDirectory.appendingPathComponent("digilist-tests-\(ProcessInfo.processInfo.processIdentifier)")
private let nettoyageEnFinDeTests: Void = {
    try? FileManager.default.createDirectory(at: racineDesTests, withIntermediateDirectories: true)
    atexit { try? FileManager.default.removeItem(at: racineDesTests) }
}()

func dossierDeTest() -> URL {
    nettoyageEnFinDeTests
    return racineDesTests.appendingPathComponent(UUID().uuidString)
}

@MainActor
func etat(_ taches: [Tache] = [], _ reglages: Reglages = Reglages()) throws -> (Etat, Stockage) {
    let stockage = Stockage(dossier: dossierDeTest())
    var contenu = Contenu()
    contenu.taches = taches
    contenu.prochainId = (taches.map(\.id).max() ?? 0) + 1
    contenu.reglages = reglages
    try stockage.ecrire(contenu)
    return (Etat(stockage: stockage, aujourdhui: vendredi, dureeAvis: .seconds(60), dureeDepart: .milliseconds(20)), stockage)
}

func relire(_ stockage: Stockage) -> Contenu? {
    guard case .lu(let contenu) = stockage.lire() else { return nil }
    return contenu
}

let famille = [
    Tache(id: 1, texte: "Maison", importance: 2),
    Tache(id: 2, texte: "Plombier", importance: 8, parent: 1),
    Tache(id: 3, texte: "Photos", importance: 3, parent: 1),
    Tache(id: 4, texte: "Réunion", importance: 7),
]

@MainActor
@Suite struct EtatTests {
    @Test func lesTachesSontRelues() throws {
        let (e, s) = try etat()
        e.brouillon.texte = "  Acheter\ndu   pain "
        e.brouillon.importance = 9
        e.brouillon.echeance = vendredi
        e.validerBrouillon()
        let lue = try #require(relire(s)?.taches.first)
        #expect(lue == Tache(id: 1, texte: "Acheter du pain", importance: 9, echeance: vendredi))
        #expect(e.brouillon == Brouillon(importance: 5))
    }

    @Test func chaqueActionSAnnule() throws {
        let actions: [(String, (Etat) -> Void)] = [
            ("cocher", { $0.cocher(1, terminee: true) }),
            ("supprimer", { $0.supprimer(1) }),
            ("importance", { $0.reglerImportance(1, pour: .tache(4)) }),
            ("échéance", { $0.poserEcheance(vendredi, sur: 4) }),
            ("ranger", { $0.prendre(4); $0.lacher(sur: .tache(1)) }),
            ("sortir", { $0.prendre(2); $0.lacher(sur: .premierNiveau) }),
            ("jeter", { $0.prendre(2); $0.lacher(sur: .corbeille) }),
            ("renommer", { $0.editer(4); $0.saisir("Autre", jeton: $0.edition!.jeton); $0.finirEdition(garder: true) }),
            ("créer", { $0.creerSousTache(dans: 4); $0.saisir("Autre", jeton: $0.edition!.jeton); $0.finirEdition(garder: true) }),
        ]
        for (nom, action) in actions {
            let (e, s) = try etat(famille)
            action(e)
            #expect(e.liste.taches != famille, "\(nom) doit modifier la liste")
            #expect(relire(s)?.taches == e.liste.taches, "\(nom) doit être enregistré")
            e.annuler()
            #expect(e.liste.taches == famille, "\(nom) doit s'annuler en une fois")
            #expect(!e.peutAnnuler, "\(nom) ne doit compter que pour une action")
            #expect(relire(s)?.taches == famille)
        }
    }

    @Test func annulationLimiteeACinquante() throws {
        let (e, _) = try etat([Tache(id: 1, texte: "A", importance: 5)])
        for n in 1...60 { e.poserEcheance(vendredi.plus(n), sur: 1) }
        var fois = 0
        while e.peutAnnuler { e.annuler(); fois += 1 }
        #expect(fois == 50)
        #expect(e.liste.trouver(1)?.echeance == vendredi.plus(10))
    }

    @Test func tacheCocheePartApresUnDelai() async throws {
        let (e, _) = try etat(famille)
        e.cocher(4, terminee: true)
        #expect(e.lignesArbre.map(\.id).contains(4))
        for _ in 0..<100 where !e.partantes.isEmpty { try await Task.sleep(for: .milliseconds(20)) }
        #expect(!e.lignesArbre.map(\.id).contains(4))
        e.voirTerminees = true
        #expect(e.lignesArbre.last?.id == 4)
    }

    @Test func tacheCocheeResteTantQuUnCalendrierEstOuvert() async throws {
        let (e, _) = try etat(famille)
        e.cocher(4, terminee: true)
        e.surimpressionOuverte = true
        try await Task.sleep(for: .milliseconds(300))
        #expect(e.partantes == [4])
    }

    @Test func entreeEnchaineEtLigneVideTermine() throws {
        let (e, s) = try etat(famille)
        e.creerSousTache(dans: 4)
        #expect(relire(s)?.taches.count == 4, "la ligne vide n'est pas enregistrée")
        e.saisir("Ordre du jour", jeton: e.edition!.jeton)
        e.entreePendantEdition()
        let suivante = try #require(e.edition)
        #expect(e.liste.trouver(suivante.id)?.parent == 4)
        e.entreePendantEdition()
        #expect(e.edition == nil)
        #expect(e.liste.enfants(de: 4).map(\.texte) == ["Ordre du jour"])
    }

    @Test func fermetureEnRetardSansEffetSurLaSuivante() throws {
        let (e, _) = try etat(famille)
        e.editer(2)
        let ancien = e.edition!.jeton
        e.editer(4)
        e.finirEdition(garder: true, jeton: ancien)
        #expect(e.edition?.id == 4)
    }

    @Test func retourArriereSurTitreVideSupprime() throws {
        let (e, _) = try etat(famille)
        e.editer(4)
        e.saisir("", jeton: e.edition!.jeton)
        e.retourArriereSurTitreVide()
        #expect(e.liste.trouver(4) == nil)
        e.annuler()
        #expect(e.liste.trouver(4)?.texte == "Réunion")
    }

    @Test func titreVideValideGardeLAncien() throws {
        let (e, _) = try etat(famille)
        e.editer(4)
        e.saisir("   ", jeton: e.edition!.jeton)
        e.finirEdition(garder: true)
        #expect(e.liste.taches == famille)
    }

    @Test func tabulationRangeEtRemonte() throws {
        let (e, _) = try etat(famille)
        e.editer(4)
        e.indenter(versLInterieur: true)
        #expect(e.liste.trouver(4)?.parent == 1, "la ligne du dessus est Maison, d'importance 8")
        #expect(e.edition?.id == 4, "la saisie continue")
        #expect(e.groupesOuverts.contains(1))
        e.indenter(versLInterieur: false)
        #expect(e.liste.trouver(4)?.parent == nil)
        e.indenter(versLInterieur: false)
        #expect(e.liste.trouver(4)?.parent == nil)
    }

    @Test func echelleSansEffetTantQuElleNEstPasValidee() throws {
        let (e, s) = try etat(famille)
        e.previsualiserImportance(10, pour: .tache(3))
        #expect(e.importanceAffichee(e.liste.trouver(1)!) == 10, "le groupe suit en direct")
        #expect(e.liste.taches == famille)
        e.abandonnerImportance()
        #expect(e.importanceAffichee(e.liste.trouver(1)!) == 8)
        #expect(relire(s)?.taches == famille)
    }

    @Test func importanceDUnGroupeNeSeReglePas() throws {
        let (e, _) = try etat(famille)
        e.reglerImportance(1, pour: .tache(1))
        #expect(e.liste.taches == famille)
    }

    @Test func saisieRapideDansLeDossierOuvert() throws {
        var r = Reglages()
        r.disposition = .dossiers
        let (e, _) = try etat(famille, r)
        e.entrerDansDossier(1)
        e.brouillon.texte = "Balcon"
        e.validerBrouillon()
        #expect(e.liste.enfants(de: 1).map(\.texte).contains("Balcon"))
        e.supprimer(1)
        #expect(e.dossier == nil)
    }

    @Test func mosaiqueMontreLesTachesSansLesGroupes() throws {
        var r = Reglages()
        r.disposition = .mosaique
        let (e, _) = try etat(famille, r)
        #expect(e.tuilesMosaique.map(\.id) == [2, 4, 3])
        #expect(e.optionsFiltre.map(\.id) == [1])
        e.filtre = 1
        #expect(e.tuilesMosaique.map(\.id) == [2, 3])
    }

    @Test func toutOuvrirPuisToutFermer() throws {
        let (e, s) = try etat(famille + [Tache(id: 5, texte: "Album", importance: 1, parent: 3)])
        e.toutOuvrirOuFermer()
        #expect(e.lignesArbre.map(\.id) == [1, 2, 3, 5, 4])
        #expect(relire(s)?.groupesOuverts == [1, 3])
        e.toutOuvrirOuFermer()
        #expect(e.lignesArbre.map(\.id) == [1, 4])
    }

    @Test func changerDeReglageNEffacePasLaSaisie() throws {
        let (e, _) = try etat()
        e.brouillon.texte = "En cours"
        e.reglages.importanceParDefaut = 9
        #expect(e.brouillon == Brouillon(texte: "En cours", importance: 5))
    }

    @Test func fichierIllisibleMisDeCote() throws {
        let s = Stockage(dossier: dossierDeTest())
        try s.ecrire(Contenu())
        try Data("{ abîmé".utf8).write(to: s.fichier)
        let e = Etat(stockage: s)
        #expect(e.avis?.annulable == false)
        let copies = try FileManager.default.contentsOfDirectory(at: s.dossier, includingPropertiesForKeys: nil)
        #expect(copies.count == 1)
        #expect(try String(contentsOf: copies[0], encoding: .utf8) == "{ abîmé")
    }

    @Test func echecDEcritureSignale() throws {
        let obstacle = dossierDeTest()
        try Data().write(to: obstacle)
        let e = Etat(stockage: Stockage(dossier: obstacle.appendingPathComponent("dedans")))
        e.voirTerminees = true
        #expect(e.avis?.texte == "Enregistrement impossible")
    }

    private func avecDossierProtege(_ dossier: URL, _ actions: () throws -> Void) throws {
        let fichiers = FileManager.default
        try fichiers.setAttributes([.posixPermissions: 0o555], ofItemAtPath: dossier.path)
        defer { try? fichiers.setAttributes([.posixPermissions: 0o755], ofItemAtPath: dossier.path) }
        try actions()
    }

    @Test func unFichierSainNAfficheAucunAvis() throws {
        let (e, s) = try etat(famille)
        e.voirTerminees = true
        #expect(Etat(stockage: s).avis == nil)
    }

    @Test func lAvisDeBlocageResteApresUneAction() throws {
        let (_, s) = try etat()
        try Data("{ abîmé".utf8).write(to: s.fichier)
        try avecDossierProtege(s.dossier) {
            let e = Etat(stockage: s)
            e.brouillon.texte = "Pain"
            e.validerBrouillon()
            #expect(e.avis?.texte == "Fichier illisible : rien ne sera enregistré")
            let restant = try String(contentsOf: s.fichier, encoding: .utf8)
            #expect(restant == "{ abîmé")
        }
    }

    @Test func lEchecDEcritureNEstPasMasqueParLeRangement() throws {
        let (e, s) = try etat(famille)
        try avecDossierProtege(s.dossier) {
            e.prendre(4)
            e.lacher(sur: .tache(1))
            #expect(e.avis?.texte == "Enregistrement impossible")
        }
    }

    @Test func ajouterDansUnGroupeTermineLeRouvre() throws {
        var reglages = Reglages()
        reglages.disposition = .dossiers
        let (e, _) = try etat(famille, reglages)
        e.cocher(1, terminee: true)
        e.entrerDansDossier(1)
        e.brouillon.texte = "Serrure"
        e.validerBrouillon()
        #expect(e.liste.trouver(1)?.terminee == false)
        e.cocher(1, terminee: true)
        e.creerSousTache(dans: 1)
        e.saisir("Clés", jeton: try #require(e.edition?.jeton))
        e.finirEdition(garder: true)
        #expect(e.liste.trouver(1)?.terminee == false)
    }

    @Test func modifierUnTitreFermeLAvisDAnnulation() throws {
        let (e, _) = try etat(famille)
        e.supprimer(4)
        #expect(e.avis?.annulable == true)
        e.editer(1)
        #expect(e.avis == nil)
    }

    @Test func lAvisDEchecDisparaitApresUneEcritureReussie() throws {
        let (e, s) = try etat(famille)
        try avecDossierProtege(s.dossier) {
            e.basculerGroupe(1)
            #expect(e.avis?.texte == "Enregistrement impossible")
        }
        e.basculerGroupe(1)
        #expect(e.avis == nil)
    }

    @Test func leNombreDansLaBarreSuitLeCompteur() throws {
        let (e, _) = try etat([Tache(id: 1, texte: "Pain", importance: 5)])
        #expect(e.nombreDansLaBarre == 1)
        e.reglages.nombreDansLaBarre = false
        #expect(e.nombreDansLaBarre == nil)
        e.reglages.nombreDansLaBarre = true
        e.cocher(1, terminee: true)
        #expect(e.nombreDansLaBarre == nil)
    }

    @Test func recocherRelanceLeDelaiDeDepart() async throws {
        let s = Stockage(dossier: dossierDeTest())
        let e = Etat(stockage: s, aujourdhui: vendredi, dureeDepart: .milliseconds(600))
        e.brouillon.texte = "Pain"
        e.validerBrouillon()
        e.cocher(1, terminee: true)
        try await Task.sleep(for: .milliseconds(400))
        e.cocher(1, terminee: false)
        e.cocher(1, terminee: true)
        try await Task.sleep(for: .milliseconds(350))
        #expect(e.partantes == [1])
    }

    @Test func toutFermerIgnoreUnSousGroupeCache() throws {
        let (e, _) = try etat([
            Tache(id: 1, texte: "A", importance: 5), Tache(id: 2, texte: "B", importance: 5, parent: 1), Tache(id: 3, texte: "C", importance: 5, parent: 2),
        ])
        e.toutOuvrirOuFermer()
        e.basculerGroupe(1)
        #expect(!e.unGroupeEstOuvert)
    }

    @Test func unGroupeCompteCeQuiResteAFaire() throws {
        let (e, _) = try etat(famille)
        #expect(e.liste.nombreAFaire(dans: 1) == 2)
        e.cocher(2, terminee: true)
        #expect(e.liste.nombreAFaire(dans: 1) == 1)
    }

    @Test func changerDeJourMetLesEcheancesEnRetard() throws {
        let (e, _) = try etat([Tache(id: 1, texte: "Pain", importance: 5, echeance: vendredi)])
        e.reglages.comptage = .jour
        e.changerDeJour(vendredi.plus(1))
        #expect(e.aujourdhui == vendredi.plus(1))
        #expect(e.compteur == 1)
    }

    @Test func lAvisDisparaitSeul() async throws {
        let e = Etat(stockage: Stockage(dossier: dossierDeTest()), aujourdhui: vendredi, dureeAvis: .milliseconds(20))
        e.brouillon.texte = "Pain"
        e.validerBrouillon()
        e.supprimer(1)
        #expect(e.avis != nil)
        for _ in 0..<200 where e.avis != nil { try await Task.sleep(for: .milliseconds(10)) }
        #expect(e.avis == nil)
    }

    @Test func survolerUnDossierEnGlissantLOuvre() throws {
        var reglages = Reglages()
        reglages.disposition = .dossiers
        let (e, _) = try etat(famille, reglages)
        e.prendre(4)
        e.ouvrirSousLaSouris(.tache(1), estRetour: false)
        #expect(e.dossier == 1)
    }

    @Test func unFiltreVideEstRetire() throws {
        var reglages = Reglages()
        reglages.disposition = .mosaique
        let (e, _) = try etat(famille, reglages)
        e.filtre = 1
        e.supprimer(2)
        #expect(e.filtre == 1)
        e.supprimer(3)
        #expect(e.filtre == nil)
    }
}
