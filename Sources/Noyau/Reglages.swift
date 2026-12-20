import Foundation

public protocol Choix: RawRepresentable, CaseIterable, Codable, Hashable, Sendable where RawValue == String {
    var titre: String { get }
}

public enum Disposition: String, Choix {
    case arborescence, dossiers, mosaique
    public var titre: String {
        switch self {
        case .arborescence: "Arborescence"
        case .dossiers: "Dossiers"
        case .mosaique: "Mosaïque"
        }
    }
}

public enum OrdreDeTri: String, Choix {
    case importance, echeance, nom, creation
    public var titre: String {
        switch self {
        case .importance: "Importance"
        case .echeance: "Échéance"
        case .nom: "Nom"
        case .creation: "Ordre de création"
        }
    }
}

public enum Espacement: String, Choix {
    case serre, normal, aere
    public var titre: String {
        switch self {
        case .serre: "Serré"
        case .normal: "Normal"
        case .aere: "Aéré"
        }
    }
    public var points: Double {
        switch self {
        case .serre: 3
        case .normal: 7
        case .aere: 11
        }
    }
}

public enum SeuilImportance: String, Choix {
    case six, sept, huit, neuf, dix, jamais
    public var titre: String { valeur.map { String($0) } ?? "Jamais" }
    public var valeur: Int? {
        switch self {
        case .six: 6
        case .sept: 7
        case .huit: 8
        case .neuf: 9
        case .dix: 10
        case .jamais: nil
        }
    }
    public func estAtteint(par importance: Int) -> Bool { valeur.map { importance >= $0 } ?? false }
}

public enum FormatEcheance: String, Choix {
    case relatif, date
    public var titre: String {
        switch self {
        case .relatif: "Demain, Mardi..."
        case .date: "21 déc."
        }
    }
}

public enum MiseEnAvantEcheance: String, Choix {
    case jourMeme, veille, troisJours, semaine
    public var titre: String {
        switch self {
        case .jourMeme: "Le jour même"
        case .veille: "La veille"
        case .troisJours: "3 jours avant"
        case .semaine: "1 semaine avant"
        }
    }
    public var jours: Int {
        switch self {
        case .jourMeme: 0
        case .veille: 1
        case .troisJours: 3
        case .semaine: 7
        }
    }
}

public enum Comptage: String, Choix {
    case toutes, jour, importantes
    public var titre: String {
        switch self {
        case .toutes: "Toutes les tâches"
        case .jour: "Aujourd'hui, retards"
        case .importantes: "Les importantes"
        }
    }
    public func libelle(pour nombre: Int) -> String {
        switch self {
        case .toutes: "à faire"
        case .jour: "pour aujourd'hui"
        case .importantes: nombre < 2 ? "importante" : "importantes"
        }
    }
}

public enum TailleAffichage: String, Choix {
    case compact, standard, confort, grand
    public var titre: String { rawValue.premiereLettreEnMajuscule }
    public var echelle: Double {
        switch self {
        case .compact: 0.88
        case .standard: 1
        case .confort: 1.14
        case .grand: 1.3
        }
    }
}

public enum Theme: String, Choix {
    case auto, clair, sombre
    public var titre: String {
        switch self {
        case .auto: "Comme le Mac"
        case .clair: "Clair"
        case .sombre: "Sombre"
        }
    }
}

public enum CouleurAccent: String, Choix {
    case lagon, cobalt, violet, olive, framboise
    public var titre: String { rawValue.premiereLettreEnMajuscule }
    public var rvb: RVB {
        switch self {
        case .lagon: RVB(0x0b5c78)
        case .cobalt: RVB(0x1f36c7)
        case .violet: RVB(0x6b30b5)
        case .olive: RVB(0x3f6212)
        case .framboise: RVB(0x9d174d)
        }
    }
}

public enum Verre: String, Choix {
    case transparent, normal, opaque
    public var titre: String { rawValue.premiereLettreEnMajuscule }
    public var opacite: Double {
        switch self {
        case .transparent: 0.82
        case .normal: 0.88
        case .opaque: 1
        }
    }
}

public enum Largeur: String, Choix {
    case etroite, normale, large
    public var titre: String {
        switch self {
        case .etroite: "Étroite"
        case .normale: "Normale"
        case .large: "Large"
        }
    }
    public var points: Double {
        switch self {
        case .etroite: 320
        case .normale: 360
        case .large: 440
        }
    }
}

public enum PositionFenetre: String, Choix {
    case sousLesFenetres, auDessus
    public var titre: String {
        switch self {
        case .sousLesFenetres: "Sous les fenêtres"
        case .auDessus: "Au-dessus des fenêtres"
        }
    }
}

public struct Reglages: Equatable, Sendable {
    public var disposition = Disposition.arborescence
    public var tri = OrdreDeTri.importance
    public var espacement = Espacement.normal
    public var seuil = SeuilImportance.huit
    public var importanceParDefaut = 5
    public var afficherEcheances = true
    public var formatEcheance = FormatEcheance.relatif
    public var miseEnAvant = MiseEnAvantEcheance.veille
    public var comptage = Comptage.toutes
    public var afficherLibelle = true
    public var taille = TailleAffichage.standard
    public var theme = Theme.auto
    public var couleur = CouleurAccent.lagon
    public var verre = Verre.normal
    public var largeur = Largeur.normale
    public var surLeBureau = true
    public var nombreDansLaBarre = true
    public var position = PositionFenetre.sousLesFenetres

    public init() {}
}

extension Reglages: Codable {
    private enum CodingKeys: String, CodingKey {
        case disposition, tri, espacement, seuil, importanceParDefaut, afficherEcheances, formatEcheance, miseEnAvant
        case comptage, afficherLibelle, taille, theme, couleur, verre, largeur, surLeBureau, nombreDansLaBarre, position
    }

    // Un réglage absent ou inconnu reprend sa valeur par défaut sans faire perdre les autres.
    public init(from decoder: Decoder) throws {
        self.init()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func lire<T: Decodable>(_ cle: CodingKeys, _ defaut: T) -> T {
            (try? c.decodeIfPresent(T.self, forKey: cle)) ?? defaut
        }
        disposition = lire(.disposition, disposition)
        tri = lire(.tri, tri)
        espacement = lire(.espacement, espacement)
        seuil = lire(.seuil, seuil)
        importanceParDefaut = Tache.borner(lire(.importanceParDefaut, importanceParDefaut))
        afficherEcheances = lire(.afficherEcheances, afficherEcheances)
        formatEcheance = lire(.formatEcheance, formatEcheance)
        miseEnAvant = lire(.miseEnAvant, miseEnAvant)
        comptage = lire(.comptage, comptage)
        afficherLibelle = lire(.afficherLibelle, afficherLibelle)
        taille = lire(.taille, taille)
        theme = lire(.theme, theme)
        couleur = lire(.couleur, couleur)
        verre = lire(.verre, verre)
        largeur = lire(.largeur, largeur)
        surLeBureau = lire(.surLeBureau, surLeBureau)
        nombreDansLaBarre = lire(.nombreDansLaBarre, nombreDansLaBarre)
        position = lire(.position, position)
    }
}
