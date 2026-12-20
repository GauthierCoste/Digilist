import AppKit
import Noyau
import SwiftUI

extension Color {
    init(_ rvb: RVB) { self.init(.sRGB, red: rvb.r, green: rvb.v, blue: rvb.b) }
    init(_ teinte: Teinte) { self.init(.sRGB, red: teinte.rvb.r, green: teinte.rvb.v, blue: teinte.rvb.b, opacity: teinte.opacite) }
}

extension NSColor {
    convenience init(_ rvb: RVB) { self.init(srgbRed: rvb.r, green: rvb.v, blue: rvb.b, alpha: 1) }
}

nonisolated struct Style: Equatable {
    var palette = Palette(sombre: false, couleur: .lagon, verre: .normal)
    /// Échelle de la taille d'affichage : multiplie toutes les dimensions de la maquette.
    var u: CGFloat = 1

    func police(_ taille: CGFloat, _ graisse: Font.Weight = .regular) -> Font {
        .system(size: max(10, taille * u), weight: graisse)
    }
}

private struct CleStyle: nonisolated EnvironmentKey { nonisolated static let defaultValue = Style() }
private struct CleEclat: nonisolated EnvironmentKey { nonisolated static let defaultValue: Tache.ID? = nil }

extension EnvironmentValues {
    var style: Style {
        get { self[CleStyle.self] }
        set { self[CleStyle.self] = newValue }
    }

    /// La tâche qui ressort un instant après un ajout, un rangement ou une annulation.
    var eclat: Tache.ID? {
        get { self[CleEclat.self] }
        set { self[CleEclat.self] = newValue }
    }
}

/// Calcule le style à partir des réglages et des préférences du Mac.
struct Habillage<Contenu: View>: View {
    let etat: Etat
    /// La fenêtre de réglages garde sa taille pendant qu'on change celle du widget.
    var suitLaTaille = true
    @ViewBuilder let contenu: Contenu

    @Environment(\.colorScheme) private var apparence
    @Environment(\.accessibilityReduceTransparency) private var reduireTransparence
    @Environment(\.colorSchemeContrast) private var contraste

    var body: some View {
        let reglages = etat.reglages
        let palette = Palette(
            sombre: apparence == .dark,
            couleur: reglages.couleur,
            verre: reglages.verre,
            reduireTransparence: reduireTransparence || contraste == .increased
        )
        contenu
            .environment(\.style, Style(palette: palette, u: suitLaTaille ? reglages.taille.echelle : 1))
            .foregroundStyle(Color(palette.encre))
            .tint(Color(palette.accent))
    }
}

/// Petite icône au trait, dessinée dans une grille carrée comme dans la maquette.
struct Icone: Shape {
    enum Dessin { case chevron, plus, croix, calendrier, reglages }
    let dessin: Dessin

    private var grille: CGFloat {
        switch dessin {
        case .chevron, .plus, .croix: 12
        case .calendrier: 16
        case .reglages: 18
        }
    }

    func path(in rect: CGRect) -> Path {
        var p = Path()
        func trait(_ points: (CGFloat, CGFloat)...) {
            p.addLines(points.map { CGPoint(x: $0.0, y: $0.1) })
        }
        switch dessin {
        case .chevron:
            trait((4, 2), (8, 6), (4, 10))
        case .plus:
            trait((6, 1), (6, 11))
            trait((1, 6), (11, 6))
        case .croix:
            trait((2, 2), (10, 10))
            trait((10, 2), (2, 10))
        case .calendrier:
            p.addRect(CGRect(x: 2.5, y: 4.5, width: 11, height: 9))
            trait((2.5, 7.5), (13.5, 7.5))
            trait((5.5, 2.5), (5.5, 5.5))
            trait((10.5, 2.5), (10.5, 5.5))
        case .reglages:
            trait((2, 5), (9, 5))
            trait((13, 5), (16, 5))
            trait((2, 13), (5, 13))
            trait((9, 13), (16, 13))
            p.addEllipse(in: CGRect(x: 9, y: 3, width: 4, height: 4))
            p.addEllipse(in: CGRect(x: 5, y: 11, width: 4, height: 4))
        }
        let echelle = min(rect.width, rect.height) / grille
        return p.applying(CGAffineTransform(scaleX: echelle, y: echelle))
    }

    func tracee(_ couleur: Color, taille: CGFloat, epaisseur: CGFloat) -> some View {
        stroke(couleur, style: StrokeStyle(lineWidth: epaisseur, lineCap: .round, lineJoin: .round))
            .frame(width: taille, height: taille)
    }
}

/// Bouton sans décor dont le fond apparaît au survol.
struct BoutonDiscret: ButtonStyle {
    var largeur: CGFloat?
    var hauteur: CGFloat
    var rayon: CGFloat
    var marge: CGFloat = 0
    var fond: Color
    var actif = false

    @State private var survol = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, marge)
            .frame(width: largeur, height: hauteur)
            .background(survol || actif || configuration.isPressed ? fond : .clear, in: .rect(cornerRadius: rayon))
            .contentShape(.rect)
            .background(Zone(survol: { survol = $0 }))
    }
}

extension Animation {
    /// Glissement des lignes vers leur nouvelle place.
    static let rangement = Animation.timingCurve(0.2, 0.8, 0.3, 1, duration: 0.22)
}
