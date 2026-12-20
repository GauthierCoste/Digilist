import Foundation

public struct RVB: Equatable, Sendable {
    public let r: Double
    public let v: Double
    public let b: Double

    public init(r: Double, v: Double, b: Double) {
        self.r = r
        self.v = v
        self.b = b
    }

    public init(_ hexa: Int) {
        self.init(r: Double(hexa >> 16 & 0xff) / 255, v: Double(hexa >> 8 & 0xff) / 255, b: Double(hexa & 0xff) / 255)
    }

    public static let blanc = RVB(0xffffff)
    public static let noir = RVB(0x000000)

    /// Cette couleur posée sur un fond avec une opacité donnée.
    public func pose(sur fond: RVB, opacite: Double) -> RVB {
        RVB(r: r * opacite + fond.r * (1 - opacite), v: v * opacite + fond.v * (1 - opacite), b: b * opacite + fond.b * (1 - opacite))
    }

    private var luminance: Double {
        func lineaire(_ c: Double) -> Double { c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4) }
        return 0.2126 * lineaire(r) + 0.7152 * lineaire(v) + 0.0722 * lineaire(b)
    }

    public func contraste(avec autre: RVB) -> Double {
        let clair = max(luminance, autre.luminance)
        let fonce = min(luminance, autre.luminance)
        return (clair + 0.05) / (fonce + 0.05)
    }
}

public struct Teinte: Equatable, Sendable {
    public let rvb: RVB
    public let opacite: Double
}

/// Les couleurs de la maquette, calculées à partir du thème et de la couleur choisie.
public struct Palette: Equatable, Sendable {
    public let sombre: Bool
    public let accent: RVB
    public let surAccent: RVB
    public let encre: RVB
    public let doux: RVB
    public let retard: RVB
    public let surRetard: RVB
    public let solide: RVB
    public let avis: RVB
    public let surAvis: RVB
    public let lienAvis: RVB
    public let trait: Teinte
    public let gris: Teinte
    public let teinteVerre: RVB
    public let opaciteListe: Double
    public let opacitePastille: Double
    private let voileRVB: RVB
    private let forceVoile: Double

    public init(sombre: Bool, couleur: CouleurAccent, verre: Verre, reduireTransparence: Bool = false) {
        self.sombre = sombre
        if sombre {
            accent = couleur.rvb.pose(sur: RVB(0xe2f4fb), opacite: 0.28)
            surAccent = RVB(0x0c1c28)
            encre = RVB(0xf1f6f9)
            doux = RVB(0xb9cad6)
            retard = RVB(0xffa98c)
            surRetard = RVB(0x2b0d04)
            solide = RVB(0x1b303f)
            avis = RVB(0xe8f1f6)
            surAvis = RVB(0x10202e)
            lienAvis = RVB(0x0b5c78)
            trait = Teinte(rvb: RVB(0xc8e1f0), opacite: 0.2)
            gris = Teinte(rvb: RVB(0xc8e1f0), opacite: 0.28)
            teinteVerre = RVB(0x0c1d2a)
            voileRVB = RVB(0xbedcee)
            // Sur un verre transparent, un voile plus fort ferait passer les dates survolées sous 4,5 de contraste.
            forceVoile = verre == .transparent && !reduireTransparence ? 0.08 : 0.13
        } else {
            accent = couleur.rvb
            surAccent = .blanc
            encre = RVB(0x10202e)
            doux = RVB(0x2b3f50)
            retard = RVB(0xa32f0f)
            surRetard = .blanc
            solide = .blanc
            avis = RVB(0x10202e)
            surAvis = .blanc
            lienAvis = RVB(0xa9dcea)
            trait = Teinte(rvb: RVB(0x10202e), opacite: 0.16)
            gris = Teinte(rvb: RVB(0x10202e), opacite: 0.28)
            teinteVerre = .blanc
            voileRVB = .blanc
            forceVoile = 1
        }
        opaciteListe = reduireTransparence ? 1 : min(1, verre.opacite + (sombre ? 0.05 : 0))
        opacitePastille = reduireTransparence ? 0.84 : sombre ? 0.68 : 0.55
    }

    /// Le voile clair posé sur le verre : survols, champ de saisie, tuiles.
    public func voile(_ force: Double) -> Teinte { Teinte(rvb: voileRVB, opacite: force * forceVoile) }

    public var accentDoux: RVB { accent.pose(sur: solide, opacite: 0.16) }
    public var retardDoux: RVB { retard.pose(sur: solide, opacite: 0.18) }
}
