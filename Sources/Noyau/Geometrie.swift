import CoreGraphics
import Foundation

/// Point fixe du widget, en coordonnées d'écran macOS (origine en bas à gauche).
public struct Ancrage: Codable, Equatable, Sendable {
    public enum Cote: String, Codable, Sendable { case gauche, droite }
    public let cote: Cote
    public let x: Double
    public let haut: Double

    public init(cote: Cote, x: Double, haut: Double) {
        self.cote = cote
        self.x = x
        self.haut = haut
    }

    /// Le bord le plus proche d'un côté de l'écran reste fixe quand la largeur change.
    public init(cadre: CGRect, ecran: CGRect) {
        let aDroite = cadre.midX >= ecran.midX
        self.init(cote: aDroite ? .droite : .gauche, x: aDroite ? cadre.maxX : cadre.minX, haut: cadre.maxY)
    }

    public static func parDefaut(ecran: CGRect) -> Ancrage {
        Ancrage(cote: .droite, x: ecran.maxX - 28, haut: ecran.maxY - 28)
    }

    public func cadre(taille: CGSize, ecran: CGRect) -> CGRect {
        let gauche = cote == .droite ? x - taille.width : x
        return CGRect(origin: CGPoint(x: gauche, y: haut - taille.height), size: taille).ramene(dans: ecran)
    }

    /// Un point pris à l'intérieur du widget : collé à un bord, son coin touche aussi l'écran voisin.
    public func estVisible(sur ecran: CGRect) -> Bool {
        ecran.contains(CGPoint(x: cote == .droite ? x - 4 : x + 4, y: haut - 4))
    }
}

extension CGRect {
    public func ramene(dans ecran: CGRect) -> CGRect {
        var r = self
        r.origin.x = max(ecran.minX, min(r.minX, ecran.maxX - r.width))
        r.origin.y = min(ecran.maxY - r.height, max(r.minY, ecran.minY))
        return r
    }
}

/// Échelle verticale d'importance, en coordonnées qui descendent depuis le haut de l'écran.
/// La valeur de départ est sous la souris. Les crans se resserrent si la place manque.
public struct EchelleImportance: Equatable, Sendable {
    public let depart: Int
    public let centre: Double
    private let pasHaut: Double
    private let pasBas: Double

    public init(depart: Int, centre: Double, hauteurEcran: Double, unite: Double) {
        self.depart = depart
        self.centre = centre
        let marge = 26 * unite
        let pas = 25 * unite
        pasHaut = depart < 10 ? max(1, min(pas, (centre - marge) / Double(10 - depart))) : pas
        pasBas = depart > 0 ? max(1, min(pas, (hauteurEcran - marge - centre) / Double(depart))) : pas
    }

    public func y(de valeur: Double) -> Double {
        let ecart = valeur - Double(depart)
        return centre - ecart * (ecart >= 0 ? pasHaut : pasBas)
    }

    public func valeur(en y: Double) -> Double {
        let ecart = centre - y
        return min(10, max(0, Double(depart) + ecart / (ecart >= 0 ? pasHaut : pasBas)))
    }
}

/// Place des tuiles de largeurs inégales sur 6 colonnes, en comblant les trous.
public enum Mosaique {
    public static let colonnes = 6

    public struct Place: Equatable, Sendable {
        public let rangee: Int
        public let colonne: Int

        public init(rangee: Int, colonne: Int) {
            self.rangee = rangee
            self.colonne = colonne
        }
    }

    public static func largeur(importance: Int, terminee: Bool) -> Int {
        if terminee { return 2 }
        return importance >= 8 ? 6 : importance >= 5 ? 3 : 2
    }

    public static func placer(largeurs: [Int]) -> [Place] {
        var occupation: [[Bool]] = []
        return largeurs.map { largeur in
            var rangee = 0
            while true {
                if rangee == occupation.count { occupation.append(Array(repeating: false, count: colonnes)) }
                let libre = (0...(colonnes - largeur)).first { c in !occupation[rangee][c ..< c + largeur].contains(true) }
                if let colonne = libre {
                    for c in colonne ..< colonne + largeur { occupation[rangee][c] = true }
                    return Place(rangee: rangee, colonne: colonne)
                }
                rangee += 1
            }
        }
    }
}
