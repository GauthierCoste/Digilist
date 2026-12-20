import Foundation

public struct Contenu: Codable, Equatable, Sendable {
    public static let versionActuelle = 1
    public var version = Contenu.versionActuelle
    public var taches: [Tache] = []
    public var prochainId = 1
    public var reglages = Reglages()
    public var groupesOuverts: Set<Tache.ID> = []
    public var voirTerminees = false
    public var replie = false
    public var ancrage: Ancrage?

    public init() {}
}

public enum Lecture: Equatable, Sendable {
    case premierLancement
    case lu(Contenu)
    case misDeCote(nom: String)
    /// Le fichier illisible n'a pas pu être déplacé : écrire le détruirait.
    case bloque
}

public struct Stockage: Sendable {
    public let dossier: URL
    public var fichier: URL { dossier.appendingPathComponent("digilist.json") }

    public init(dossier: URL) { self.dossier = dossier }

    public static var dossierParDefaut: URL {
        URL.applicationSupportDirectory.appendingPathComponent("Digilist", isDirectory: true)
    }

    public func lire(maintenant: Date = Date()) -> Lecture {
        guard FileManager.default.fileExists(atPath: fichier.path) else { return .premierLancement }
        if let donnees = try? Data(contentsOf: fichier),
           var contenu = try? JSONDecoder().decode(Contenu.self, from: donnees),
           contenu.version == Contenu.versionActuelle {
            contenu.taches = ListeTaches(contenu.taches).assainie().taches
            contenu.prochainId = max(contenu.prochainId, (contenu.taches.map(\.id).max() ?? 0) + 1)
            return .lu(contenu)
        }
        let nom = "digilist-illisible-\(Int(maintenant.timeIntervalSince1970)).json"
        do {
            try FileManager.default.moveItem(at: fichier, to: dossier.appendingPathComponent(nom))
            return .misDeCote(nom: nom)
        } catch {
            return .bloque
        }
    }

    public func ecrire(_ contenu: Contenu) throws {
        try FileManager.default.createDirectory(at: dossier, withIntermediateDirectories: true)
        let encodeur = JSONEncoder()
        encodeur.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try encodeur.encode(contenu).write(to: fichier, options: .atomic)
    }
}
