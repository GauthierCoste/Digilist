import Foundation

public struct Tache: Identifiable, Equatable, Sendable {
    public typealias ID = Int
    public let id: ID
    public var texte: String
    public var importance: Int
    public var parent: ID?
    public var terminee: Bool
    public var echeance: Jour?
    /// Ligne vide en cours de saisie : ni comptée, ni enregistrée.
    public var enCreation: Bool

    public init(id: ID, texte: String, importance: Int, parent: ID? = nil, terminee: Bool = false, echeance: Jour? = nil, enCreation: Bool = false) {
        self.id = id
        self.texte = texte
        self.importance = Self.borner(importance)
        self.parent = parent
        self.terminee = terminee
        self.echeance = echeance
        self.enCreation = enCreation
    }

    public static func borner(_ importance: Int) -> Int { min(10, max(0, importance)) }
}

extension Tache: Codable {
    private enum CodingKeys: String, CodingKey { case id, texte, importance, parent, terminee, echeance }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: try c.decode(Int.self, forKey: .id),
            texte: try c.decode(String.self, forKey: .texte),
            importance: try c.decode(Int.self, forKey: .importance),
            parent: try c.decodeIfPresent(Int.self, forKey: .parent),
            terminee: try c.decode(Bool.self, forKey: .terminee),
            echeance: try c.decodeIfPresent(Jour.self, forKey: .echeance)
        )
    }
}

public enum Depot: Hashable, Sendable {
    case premierNiveau
    case tache(Tache.ID)
    case corbeille
}

/// Les tâches et tous les calculs qui en découlent.
public struct ListeTaches: Equatable, Sendable {
    public private(set) var taches: [Tache]
    private var rangs: [Tache.ID: Int] = [:]
    private var enfantsParParent: [Tache.ID?: [Tache.ID]] = [:]

    public init(_ taches: [Tache] = []) {
        self.taches = taches
        indexer()
    }

    private mutating func indexer() {
        rangs = Dictionary(taches.enumerated().map { ($1.id, $0) }, uniquingKeysWith: { premier, _ in premier })
        enfantsParParent = Dictionary(grouping: taches, by: \.parent).mapValues { $0.map(\.id) }
    }

    // MARK: Lecture

    public func trouver(_ id: Tache.ID?) -> Tache? {
        guard let id, let rang = rangs[id] else { return nil }
        return taches[rang]
    }

    public func enfants(de id: Tache.ID?) -> [Tache] { (enfantsParParent[id] ?? []).compactMap { trouver($0) } }
    public func descendants(de id: Tache.ID) -> [Tache] { enfants(de: id).flatMap { [$0] + descendants(de: $0.id) } }

    public func ancetres(de id: Tache.ID) -> [Tache] {
        var resultat: [Tache] = []
        var courant = trouver(trouver(id)?.parent)
        while let tache = courant {
            resultat.insert(tache, at: 0)
            courant = trouver(tache.parent)
        }
        return resultat
    }

    public func enfantsAFaire(de id: Tache.ID?) -> [Tache] { enfants(de: id).filter { !$0.terminee && !$0.enCreation } }

    /// Un groupe prend la plus haute importance de ses sous-tâches encore à faire.
    public func importance(de tache: Tache) -> Int {
        enfantsAFaire(de: tache.id).map { importance(de: $0) }.max() ?? tache.importance
    }

    public func importanceEstReglable(_ tache: Tache) -> Bool { !tache.terminee && enfantsAFaire(de: tache.id).isEmpty }

    public func compteCommeAFaire(_ tache: Tache) -> Bool {
        !tache.terminee && !tache.enCreation && enfantsAFaire(de: tache.id).isEmpty
    }

    public func nombreAFaire(dans id: Tache.ID) -> Int { descendants(de: id).filter { compteCommeAFaire($0) }.count }

    public func nombreEnRetard(dans id: Tache.ID, aujourdhui: Jour) -> Int {
        descendants(de: id).filter { tache in !tache.terminee && tache.echeance.map { $0 < aujourdhui } ?? false }.count
    }

    public func compter(_ comptage: Comptage, seuil: SeuilImportance, aujourdhui: Jour) -> Int {
        taches.filter { tache in
            guard compteCommeAFaire(tache) else { return false }
            switch comptage {
            case .toutes: return true
            case .jour: return tache.echeance.map { $0 <= aujourdhui } ?? false
            case .importantes: return seuil.estAtteint(par: tache.importance)
            }
        }.count
    }

    /// Pour le tri, un groupe compte comme sa tâche la plus proche.
    private func echeanceDeTri(_ tache: Tache) -> Jour? {
        ([tache.echeance] + descendants(de: tache.id).filter { !$0.terminee }.map(\.echeance)).compactMap { $0 }.min()
    }

    private struct CleDeTri {
        let tache: Tache
        let rang: Int
        let bloc: Int
        let importance: Int
        let echeance: Jour?
    }

    public func trier(_ liste: [Tache], par ordre: OrdreDeTri, gardeesEnPlace: Set<Tache.ID> = []) -> [Tache] {
        let cles = liste.enumerated().map { rang, tache in
            CleDeTri(
                tache: tache,
                rang: rang,
                bloc: tache.terminee && !gardeesEnPlace.contains(tache.id) ? 2 : tache.enCreation ? 1 : 0,
                importance: importance(de: tache),
                echeance: ordre == .echeance ? echeanceDeTri(tache) : nil
            )
        }
        return cles.sorted { estAvant($0, $1, ordre) }.map(\.tache)
    }

    private func estAvant(_ a: CleDeTri, _ b: CleDeTri, _ ordre: OrdreDeTri) -> Bool {
        if a.bloc != b.bloc { return a.bloc < b.bloc }
        switch ordre {
        case .importance:
            if a.importance != b.importance { return a.importance > b.importance }
        case .echeance:
            if a.echeance != b.echeance {
                guard let x = a.echeance else { return false }
                guard let y = b.echeance else { return true }
                return x < y
            }
            if a.importance != b.importance { return a.importance > b.importance }
        case .nom:
            let sens = a.tache.texte.compare(b.tache.texte, options: [.caseInsensitive, .numeric], locale: Locale(identifier: "fr_FR"))
            if sens != .orderedSame { return sens == .orderedAscending }
        case .creation:
            return a.tache.id < b.tache.id
        }
        return a.rang < b.rang
    }

    public func peutRanger(_ id: Tache.ID, dans depot: Depot) -> Bool {
        guard let tache = trouver(id) else { return false }
        switch depot {
        case .corbeille: return true
        case .premierNiveau: return tache.parent != nil
        case .tache(let cible):
            guard cible != id, cible != tache.parent, let parent = trouver(cible) else { return false }
            return !parent.terminee && !parent.enCreation && !ancetres(de: cible).contains { $0.id == id }
        }
    }

    // MARK: Écriture

    public mutating func modifier(_ id: Tache.ID, _ changement: (inout Tache) -> Void) {
        guard let rang = rangs[id] else { return }
        let parentAvant = taches[rang].parent
        changement(&taches[rang])
        if taches[rang].parent != parentAvant { indexer() }
    }

    public mutating func ajouter(_ tache: Tache) {
        taches.append(tache)
        indexer()
    }

    public mutating func supprimer(_ id: Tache.ID) {
        let partis = Set([id] + descendants(de: id).map(\.id))
        taches.removeAll { partis.contains($0.id) }
        indexer()
    }

    /// Termine toute la branche. Rend les tâches qui viennent de l'être.
    public mutating func terminer(_ id: Tache.ID) -> Set<Tache.ID> {
        let branche = [id] + descendants(de: id).filter { !$0.terminee }.map(\.id)
        for membre in branche { modifier(membre) { $0.terminee = true } }
        return Set(branche)
    }

    /// Rouvre la tâche et celles qui la contiennent.
    public mutating func rouvrir(_ id: Tache.ID) {
        for membre in [id] + ancetres(de: id).map(\.id) { modifier(membre) { $0.terminee = false } }
    }

    /// Un fichier modifié à la main peut contenir un parent absent, une boucle ou un doublon.
    public func assainie() -> ListeTaches {
        var dejaVus = Set<Tache.ID>()
        var resultat = taches.filter { dejaVus.insert($0.id).inserted }
        var parents = Dictionary(uniqueKeysWithValues: resultat.map { ($0.id, $0.parent) })
        for i in resultat.indices {
            var visites: Set<Tache.ID> = [resultat[i].id]
            var courant = resultat[i].parent
            while let id = courant {
                guard let suivant = parents[id], visites.insert(id).inserted else {
                    resultat[i].parent = nil
                    parents[resultat[i].id] = .some(nil)
                    break
                }
                courant = suivant
            }
        }
        return ListeTaches(resultat)
    }
}
