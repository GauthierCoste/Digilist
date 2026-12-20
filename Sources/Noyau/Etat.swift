import CoreGraphics
import Foundation
import Observation

public struct Edition: Equatable, Sendable {
    /// Distingue deux modifications successives : un champ qui se ferme en retard ne touche pas la suivante.
    public let jeton: Int
    public let id: Tache.ID
    public var texte: String
    public let pointDuClic: CGPoint?
}

public struct Avis: Equatable, Sendable {
    public let texte: String
    public let annulable: Bool
}

public struct Brouillon: Equatable, Sendable {
    public var texte = ""
    public var importance: Int
    public var echeance: Jour?
}

public struct LigneArbre: Identifiable, Equatable, Sendable {
    public let tache: Tache
    public let niveau: Int
    public let groupe: Bool
    public let ouverte: Bool
    public var id: Tache.ID { tache.id }

    public init(tache: Tache, niveau: Int, groupe: Bool, ouverte: Bool) {
        self.tache = tache
        self.niveau = niveau
        self.groupe = groupe
        self.ouverte = ouverte
    }
}

public enum CibleImportance: Equatable, Sendable {
    case tache(Tache.ID)
    case brouillon
}

@MainActor
@Observable
public final class Etat {
    public private(set) var liste = ListeTaches()
    public private(set) var groupesOuverts: Set<Tache.ID> = []
    public private(set) var dossier: Tache.ID?
    public private(set) var edition: Edition?
    public private(set) var avis: Avis?
    public private(set) var enMain: Tache.ID?
    public private(set) var aujourdhui: Jour
    /// Tâches qu'on vient de cocher, encore visibles un instant.
    public private(set) var partantes: Set<Tache.ID> = []
    /// Tâche à amener sous les yeux et à faire ressortir.
    public private(set) var miseEnEvidence: MiseEnEvidence?
    private var apercuImportance: (cible: CibleImportance, valeur: Int)?

    public var filtre: Tache.ID?
    public var brouillon: Brouillon
    /// Un calendrier ou une échelle est ouvert : les lignes ne doivent pas bouger dessous.
    public var surimpressionOuverte = false

    public var voirTerminees = false { didSet { enregistrer() } }
    public var ancrage: Ancrage? { didSet { enregistrer() } }
    public private(set) var replie = false
    public var reglages = Reglages() {
        didSet {
            if reglages.disposition != oldValue.disposition {
                dossier = nil
                filtre = nil
            }
            if reglages.importanceParDefaut != oldValue.importanceParDefaut, brouillon.texte.isEmpty {
                brouillon.importance = reglages.importanceParDefaut
            }
            enregistrer()
        }
    }

    public struct MiseEnEvidence: Equatable, Sendable {
        public let id: Tache.ID
        public let jeton: Int
    }

    @ObservationIgnored private var historique: [[Tache]] = []
    @ObservationIgnored private var prochainId = 1
    @ObservationIgnored private var compteurJetons = 0
    @ObservationIgnored private var jetonsDepart: [Tache.ID: Int] = [:]
    @ObservationIgnored private var disparitionAvis: Task<Void, Never>?
    @ObservationIgnored private let stockage: Stockage
    private static let avisEchec = Avis(texte: "Enregistrement impossible", annulable: false)
    private enum Ecriture { case pendantChargement, autorisee, bloquee }
    @ObservationIgnored private var ecriture = Ecriture.pendantChargement
    @ObservationIgnored private let dureeAvis: Duration
    @ObservationIgnored private let dureeDepart: Duration

    public init(stockage: Stockage, aujourdhui: Jour = .aujourdhui(), dureeAvis: Duration = .seconds(6), dureeDepart: Duration = .milliseconds(750)) {
        self.stockage = stockage
        self.aujourdhui = aujourdhui
        self.dureeAvis = dureeAvis
        self.dureeDepart = dureeDepart
        brouillon = Brouillon(importance: Reglages().importanceParDefaut)
        charger()
    }

    // MARK: Enregistrement

    private func charger() {
        switch stockage.lire() {
        case .premierLancement:
            ecriture = .autorisee
        case .lu(let contenu):
            liste = ListeTaches(contenu.taches)
            prochainId = contenu.prochainId
            reglages = contenu.reglages
            groupesOuverts = contenu.groupesOuverts
            voirTerminees = contenu.voirTerminees
            replie = contenu.replie
            ancrage = contenu.ancrage
            brouillon = Brouillon(importance: contenu.reglages.importanceParDefaut)
            ecriture = .autorisee
        case .misDeCote(let nom):
            ecriture = .autorisee
            avis = Avis(texte: "Fichier illisible, mis de côté : \(nom)", annulable: false)
        case .bloque:
            ecriture = .bloquee
            signalerBlocage()
        }
    }

    private func signalerBlocage() {
        disparitionAvis?.cancel()
        avis = Avis(texte: "Fichier illisible : rien ne sera enregistré", annulable: false)
    }

    public func enregistrer() {
        switch ecriture {
        case .pendantChargement: return
        case .bloquee: return signalerBlocage()
        case .autorisee: break
        }
        var contenu = Contenu()
        contenu.taches = liste.taches.filter { !$0.enCreation }
        contenu.prochainId = prochainId
        contenu.reglages = reglages
        contenu.groupesOuverts = groupesOuverts.filter { liste.trouver($0) != nil }
        contenu.voirTerminees = voirTerminees
        contenu.replie = replie
        contenu.ancrage = ancrage
        do {
            try stockage.ecrire(contenu)
            if avis == Self.avisEchec { fermerAvis() }
        } catch {
            disparitionAvis?.cancel()
            avis = Self.avisEchec
        }
    }

    // MARK: Ce qui s'affiche

    public func estMontree(_ tache: Tache) -> Bool { voirTerminees || !tache.terminee || partantes.contains(tache.id) }

    public func enfantsMontres(de id: Tache.ID?) -> [Tache] {
        liste.trier(liste.enfants(de: id).filter { estMontree($0) }, par: reglages.tri, gardeesEnPlace: partantes)
    }

    public var lignesArbre: [LigneArbre] { lignes(sous: nil, niveau: 0) }

    private func lignes(sous id: Tache.ID?, niveau: Int) -> [LigneArbre] {
        enfantsMontres(de: id).flatMap { tache -> [LigneArbre] in
            let groupe = estGroupeMontre(tache.id)
            let ouverte = groupe && groupesOuverts.contains(tache.id)
            let ligne = LigneArbre(tache: tache, niveau: niveau, groupe: groupe, ouverte: ouverte)
            return [ligne] + (ouverte ? lignes(sous: tache.id, niveau: niveau + 1) : [])
        }
    }

    public func estGroupeMontre(_ id: Tache.ID) -> Bool { liste.enfants(de: id).contains { estMontree($0) } }

    public var tuilesMosaique: [Tache] {
        let choisies = liste.taches.filter { tache in
            guard estMontree(tache), !tache.enCreation else { return false }
            guard liste.compteCommeAFaire(tache) || (tache.terminee && liste.enfants(de: tache.id).isEmpty) else { return false }
            guard let filtre else { return true }
            return liste.ancetres(de: tache.id).contains { $0.id == filtre }
        }
        return liste.trier(choisies, par: reglages.tri, gardeesEnPlace: partantes)
    }

    public struct OptionFiltre: Identifiable, Equatable, Sendable {
        public let tache: Tache
        public let niveau: Int
        public var id: Tache.ID { tache.id }
    }

    public var optionsFiltre: [OptionFiltre] { options(sous: nil, niveau: 0) }

    private func options(sous id: Tache.ID?, niveau: Int) -> [OptionFiltre] {
        let groupes = liste.enfantsAFaire(de: id).filter { !liste.enfantsAFaire(de: $0.id).isEmpty }
        return liste.trier(groupes, par: reglages.tri).flatMap { [OptionFiltre(tache: $0, niveau: niveau)] + options(sous: $0.id, niveau: niveau + 1) }
    }

    public var compteur: Int { listeAffichee.compter(reglages.comptage, seuil: reglages.seuil, aujourdhui: aujourdhui) }
    public var nombreTerminees: Int { liste.taches.filter(\.terminee).count }
    public var groupesMontres: [Tache] { liste.taches.filter { estMontree($0) && estGroupeMontre($0.id) } }
    public var unGroupeEstOuvert: Bool { lignesArbre.contains(where: \.ouverte) }

    /// Absent quand il n'y a rien à faire ou que le réglage est éteint.
    public var nombreDansLaBarre: Int? { reglages.nombreDansLaBarre && compteur > 0 ? compteur : nil }

    /// Où la saisie rapide range la tâche : au premier niveau, dans le dossier ouvert ou dans le groupe filtré.
    public var destinationSaisie: Tache? {
        switch reglages.disposition {
        case .arborescence: nil
        case .dossiers: liste.trouver(dossier)
        case .mosaique: liste.trouver(filtre)
        }
    }

    private var listeAffichee: ListeTaches {
        guard let apercu = apercuImportance, case .tache(let id) = apercu.cible else { return liste }
        var copie = liste
        copie.modifier(id) { $0.importance = apercu.valeur }
        return copie
    }

    public func importanceAffichee(_ tache: Tache) -> Int {
        let source = listeAffichee
        return source.trouver(tache.id).map { source.importance(de: $0) } ?? tache.importance
    }

    public var importanceBrouillonAffichee: Int {
        guard let apercu = apercuImportance, apercu.cible == .brouillon else { return brouillon.importance }
        return apercu.valeur
    }

    // MARK: Annulation

    private func memoriser() {
        fermerAvis()
        historique.append(liste.taches.filter { !$0.enCreation })
        if historique.count > 50 { historique.removeFirst() }
    }

    public var peutAnnuler: Bool { !historique.isEmpty }

    public func annuler() {
        finirEdition(garder: true)
        guard let precedent = historique.popLast() else { return }
        let avant = Dictionary(uniqueKeysWithValues: liste.taches.map { ($0.id, $0) })
        liste = ListeTaches(precedent)
        partantes = []
        fermerAvis()
        if let changee = precedent.first(where: { avant[$0.id] != $0 }) {
            ouvrirJusqua(changee.id)
            mettreEnEvidence(changee.id)
        }
        apresChangement()
    }

    private func avertir(_ texte: String) {
        avis = Avis(texte: texte, annulable: true)
        disparitionAvis?.cancel()
        disparitionAvis = Task { [weak self, dureeAvis] in
            try? await Task.sleep(for: dureeAvis)
            guard !Task.isCancelled else { return }
            self?.avis = nil
        }
    }

    public func fermerAvis() {
        disparitionAvis?.cancel()
        avis = nil
    }

    private func mettreEnEvidence(_ id: Tache.ID) {
        compteurJetons += 1
        miseEnEvidence = MiseEnEvidence(id: id, jeton: compteurJetons)
    }

    private func apresChangement() {
        if let courant = dossier, liste.trouver(courant) == nil { dossier = nil }
        if let courant = filtre, liste.enfants(de: courant).isEmpty { filtre = nil }
        enregistrer()
    }

    // MARK: Actions sur une tâche

    private func nouvelId() -> Tache.ID {
        defer { prochainId += 1 }
        return prochainId
    }

    public func validerBrouillon() {
        let texte = brouillon.texte.nettoye
        guard !texte.isEmpty else { return }
        memoriser()
        let tache = Tache(id: nouvelId(), texte: texte, importance: brouillon.importance, parent: destinationSaisie?.id, echeance: brouillon.echeance)
        liste.ajouter(tache)
        liste.rouvrir(tache.id)
        brouillon = Brouillon(importance: reglages.importanceParDefaut)
        mettreEnEvidence(tache.id)
        apresChangement()
    }

    public func supprimer(_ id: Tache.ID) {
        guard let tache = liste.trouver(id) else { return }
        memoriser()
        let branche = [id] + liste.descendants(de: id).map(\.id)
        if let courant = dossier, branche.contains(courant) { dossier = tache.parent }
        liste.supprimer(id)
        avertir(branche.count > 1 ? "Supprimée avec ses sous-tâches" : "Tâche supprimée")
        apresChangement()
    }

    public func cocher(_ id: Tache.ID, terminee: Bool) {
        finirEdition(garder: true)
        guard let tache = liste.trouver(id), tache.terminee != terminee else { return }
        memoriser()
        guard terminee else {
            liste.rouvrir(id)
            partantes.subtract([id] + liste.ancetres(de: id).map(\.id))
            apresChangement()
            return
        }
        let branche = liste.terminer(id)
        partantes.formUnion(branche)
        compteurJetons += 1
        let jeton = compteurJetons
        for membre in branche { jetonsDepart[membre] = jeton }
        avertir("Tâche terminée")
        apresChangement()
        Task { [weak self, dureeDepart] in
            try? await Task.sleep(for: dureeDepart)
            while self?.estOccupe == true { try? await Task.sleep(for: .milliseconds(200)) }
            self?.retirerPartantes(jeton: jeton)
        }
    }

    private func retirerPartantes(jeton: Int) {
        let parties = jetonsDepart.filter { $0.value == jeton }.keys
        partantes.subtract(parties)
        for partie in parties { jetonsDepart[partie] = nil }
    }

    private var estOccupe: Bool { edition != nil || enMain != nil || surimpressionOuverte }

    public func importanceEnregistree(_ cible: CibleImportance) -> Int {
        switch cible {
        case .brouillon: brouillon.importance
        case .tache(let id): liste.trouver(id)?.importance ?? reglages.importanceParDefaut
        }
    }

    public func previsualiserImportance(_ valeur: Int, pour cible: CibleImportance) {
        apercuImportance = (cible, Tache.borner(valeur))
    }

    public func abandonnerImportance() { apercuImportance = nil }

    public func reglerImportance(_ valeur: Int, pour cible: CibleImportance) {
        apercuImportance = nil
        let bornee = Tache.borner(valeur)
        guard bornee != importanceEnregistree(cible) else { return }
        switch cible {
        case .brouillon:
            brouillon.importance = bornee
        case .tache(let id):
            guard let tache = liste.trouver(id), liste.importanceEstReglable(tache) else { return }
            if !tache.enCreation { memoriser() }
            liste.modifier(id) { $0.importance = bornee }
            apresChangement()
        }
    }

    /// `id` absent : l'échéance de la saisie rapide.
    public func poserEcheance(_ jour: Jour?, sur id: Tache.ID?) {
        guard let id else {
            brouillon.echeance = jour
            return
        }
        guard let tache = liste.trouver(id), tache.echeance != jour else { return }
        memoriser()
        liste.modifier(id) { $0.echeance = jour }
        apresChangement()
    }

    // MARK: Titre modifié sur place

    public func editer(_ id: Tache.ID, pointDuClic: CGPoint? = nil) {
        guard edition?.id != id else { return }
        finirEdition(garder: true)
        guard let tache = liste.trouver(id) else { return }
        // Le bouton Annuler de l'avis annulerait le nouveau titre, pas l'action annoncée.
        if avis?.annulable == true { fermerAvis() }
        compteurJetons += 1
        edition = Edition(jeton: compteurJetons, id: id, texte: tache.texte, pointDuClic: pointDuClic)
    }

    public func saisir(_ texte: String, jeton: Int) {
        guard edition?.jeton == jeton else { return }
        edition?.texte = texte
    }

    public enum FinEdition: Equatable, Sendable { case creee, abandonnee, changee, inchangee }

    @discardableResult
    public func finirEdition(garder: Bool, jeton: Int? = nil) -> FinEdition? {
        guard let fin = edition, jeton == nil || jeton == fin.jeton else { return nil }
        edition = nil
        guard let tache = liste.trouver(fin.id) else { return nil }
        let texte = fin.texte.nettoye
        if tache.enCreation {
            guard garder, !texte.isEmpty else {
                liste.supprimer(tache.id)
                apresChangement()
                return .abandonnee
            }
            memoriser()
            liste.modifier(tache.id) {
                $0.texte = texte
                $0.enCreation = false
            }
            liste.rouvrir(tache.id)
            apresChangement()
            return .creee
        }
        guard garder, !texte.isEmpty, texte != tache.texte else { return .inchangee }
        memoriser()
        liste.modifier(tache.id) { $0.texte = texte }
        apresChangement()
        return .changee
    }

    public func entreePendantEdition() {
        guard let parent = edition.map({ liste.trouver($0.id)?.parent }) else { return }
        if finirEdition(garder: true) == .creee { creerSousTache(dans: parent) }
    }

    public func retourArriereSurTitreVide() {
        guard let fin = edition, let tache = liste.trouver(fin.id) else { return }
        finirEdition(garder: false)
        if !tache.enCreation { supprimer(tache.id) }
    }

    public func creerSousTache(dans parent: Tache.ID?) {
        finirEdition(garder: true)
        let tache = Tache(id: nouvelId(), texte: "", importance: reglages.importanceParDefaut, parent: parent, enCreation: true)
        liste.ajouter(tache)
        if reglages.disposition == .dossiers { dossier = parent } else { ouvrirJusqua(tache.id) }
        editer(tache.id)
    }

    /// Tab range la tâche dans celle du dessus, Maj+Tab la remonte d'un niveau.
    public func indenter(versLInterieur: Bool) {
        guard reglages.disposition == .arborescence, let cours = edition, let tache = liste.trouver(cours.id) else { return }
        let cible: Tache.ID?
        if versLInterieur {
            let freres = liste.trier(liste.enfants(de: tache.parent).filter { $0.id == tache.id || (!$0.terminee && !$0.enCreation) }, par: reglages.tri)
            guard let rang = freres.firstIndex(where: { $0.id == tache.id }), rang > 0 else { return }
            cible = freres[rang - 1].id
        } else {
            guard let parent = liste.trouver(tache.parent) else { return }
            cible = parent.parent
        }
        if !tache.enCreation { memoriser() }
        let texte = cours.texte.nettoye
        liste.modifier(tache.id) {
            if !texte.isEmpty { $0.texte = texte }
            $0.parent = cible
        }
        ouvrirJusqua(tache.id)
        apresChangement()
    }

    // MARK: Glisser-déposer

    public func prendre(_ id: Tache.ID) {
        finirEdition(garder: true)
        guard liste.trouver(id) != nil else { return }
        enMain = id
    }

    public func lacher(sur depot: Depot?) {
        guard let id = enMain else { return }
        enMain = nil
        guard let depot, liste.peutRanger(id, dans: depot) else { return }
        switch depot {
        case .corbeille:
            supprimer(id)
        case .premierNiveau:
            ranger(id, dans: nil, avis: "Sortie au premier niveau")
        case .tache(let cible):
            ranger(id, dans: cible, avis: "Rangée dans \(liste.trouver(cible)?.texte ?? "")")
        }
    }

    private func ranger(_ id: Tache.ID, dans parent: Tache.ID?, avis: String) {
        memoriser()
        liste.modifier(id) { $0.parent = parent }
        ouvrirJusqua(id)
        mettreEnEvidence(id)
        avertir(avis)
        apresChangement()
    }

    /// Rester au-dessus d'un groupe en glissant l'ouvre.
    public func ouvrirSousLaSouris(_ depot: Depot, estRetour: Bool) {
        guard let id = enMain else { return }
        switch reglages.disposition {
        case .arborescence:
            if case .tache(let cible) = depot, liste.peutRanger(id, dans: depot), estGroupeMontre(cible) { groupesOuverts.insert(cible) }
        case .dossiers:
            if estRetour {
                remonterDossier()
            } else if case .tache(let cible) = depot, liste.peutRanger(id, dans: depot), estGroupeMontre(cible) {
                dossier = cible
            }
        case .mosaique:
            break
        }
    }

    // MARK: Navigation

    private func ouvrirJusqua(_ id: Tache.ID) { groupesOuverts.formUnion(liste.ancetres(de: id).map(\.id)) }

    public func basculerGroupe(_ id: Tache.ID) {
        finirEdition(garder: true)
        groupesOuverts.formSymmetricDifference([id])
        enregistrer()
    }

    public func toutOuvrirOuFermer() {
        finirEdition(garder: true)
        if unGroupeEstOuvert { groupesOuverts = [] } else { groupesOuverts.formUnion(groupesMontres.map(\.id)) }
        enregistrer()
    }

    public func entrerDansDossier(_ id: Tache.ID) {
        finirEdition(garder: true)
        dossier = id
    }

    public func remonterDossier() {
        finirEdition(garder: true)
        dossier = liste.trouver(dossier)?.parent
    }

    public func replier(_ oui: Bool) {
        finirEdition(garder: true)
        replie = oui
        enregistrer()
    }

    public func changerDeJour(_ jour: Jour = .aujourdhui()) {
        if jour != aujourdhui { aujourdhui = jour }
    }
}

extension String {
    /// Les retours à la ligne et espaces répétés d'un texte collé deviennent un seul espace.
    var nettoye: String { split(whereSeparator: \.isWhitespace).joined(separator: " ") }
}
