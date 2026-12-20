import AppKit
import Noyau
import SwiftUI

private struct RienAFaire: View {
    @Environment(\.style) private var style

    var body: some View {
        Text("Rien à faire pour l'instant.")
            .font(style.police(13))
            .foregroundStyle(Color(style.palette.doux))
            .padding(EdgeInsets(top: 8, leading: 10, bottom: 8, trailing: 10))
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

extension AnyTransition {
    static var ligne: AnyTransition { .asymmetric(insertion: .opacity.combined(with: .offset(y: -6)), removal: .opacity) }
}

/// Une pile paresseuse n'a qu'une hauteur estimée, or la fenêtre suit la hauteur réelle :
/// elle ne sert qu'aux listes assez longues pour dépasser l'écran.
private struct PileDeLignes<Contenu: View>: View {
    let nombre: Int
    @ViewBuilder let contenu: Contenu

    var body: some View {
        if nombre > 60 {
            LazyVStack(alignment: .leading, spacing: 0) { contenu }
        } else {
            VStack(alignment: .leading, spacing: 0) { contenu }
        }
    }
}

// MARK: - A. Arborescence

struct VueArborescence: View {
    @Environment(Etat.self) private var etat

    var body: some View {
        let lignes = etat.lignesArbre
        if lignes.isEmpty { RienAFaire() }
        PileDeLignes(nombre: lignes.count) {
            ForEach(lignes) { ligne in
                Ligne(ligne: ligne, arborescence: true).transition(.ligne)
            }
        }
    }
}

struct Ligne: View {
    let ligne: LigneArbre
    let arborescence: Bool
    @Environment(Etat.self) private var etat
    @Environment(\.style) private var style
    @State private var survol = false

    var body: some View {
        let tache = ligne.tache
        HStack(spacing: 0) {
            ForEach(0..<ligne.niveau, id: \.self) { niveau in
                Color(style.palette.trait)
                    .frame(width: 1.5)
                    // Très profond : décalage réduit pour garder le texte lisible.
                    .padding(.leading, (niveau > 4 ? 5 : 17) * style.u)
            }
            contenu
                .modifier(FondDeTache(tache: tache, rayon: 12 * style.u, repos: nil, survole: style.palette.voile(0.34), survol: $survol, clic: clic))
        }
        .fixedSize(horizontal: false, vertical: true)
        .id(tache.id)
    }

    private var contenu: some View {
        let u = style.u
        let tache = ligne.tache
        return HStack(spacing: 11 * u) {
            if arborescence { pli }
            CaseACocher(tache: tache)
            VStack(alignment: .leading, spacing: 1 * u) {
                Titre(tache: tache, graisse: ligne.groupe ? .bold : .medium)
                Infos(tache: tache, groupe: ligne.groupe)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Outils(tache: tache, visibles: survol)
            Importance(tache: tache, etat: etat, taille: ligne.niveau == 0 ? 19 : 16)
        }
        .padding(.vertical, etat.reglages.espacement.points * u)
        .padding(.leading, 10 * u)
        .padding(.trailing, 12 * u)
        .frame(minHeight: 26 * u)
    }

    @ViewBuilder private var pli: some View {
        let u = style.u
        if ligne.groupe {
            Button { etat.basculerGroupe(ligne.id) } label: {
                Icone(dessin: .chevron)
                    .tracee(Color(style.palette.doux), taille: 12 * u, epaisseur: 2 * u)
                    .rotationEffect(.degrees(ligne.ouverte ? 90 : 0))
            }
            .buttonStyle(BoutonDiscret(largeur: 24 * u, hauteur: 24 * u, rayon: 6 * u, fond: Color(style.palette.voile(0.6))))
            .padding(.horizontal, -8 * u)
            .accessibilityLabel("\(ligne.ouverte ? "Replier" : "Déplier") \(ligne.tache.texte)")
        } else {
            Color.clear.frame(width: 8 * u, height: 1).allowsHitTesting(false)
        }
    }

    private func clic() {
        if ligne.groupe && arborescence { etat.basculerGroupe(ligne.id) } else { etat.editer(ligne.id) }
    }
}

// MARK: - B. Dossiers

struct VueDossiers: View {
    @Environment(Controleur.self) private var controleur
    @Environment(Etat.self) private var etat
    @Environment(\.style) private var style

    var body: some View {
        let u = style.u
        let taches = etat.enfantsMontres(de: etat.dossier)
        let groupes = taches.filter { etat.estGroupeMontre($0.id) }
        let seules = taches.filter { !etat.estGroupeMontre($0.id) }
        PileDeLignes(nombre: taches.count) {
            if let ouvert = etat.liste.trouver(etat.dossier) { EnteteDossier(tache: ouvert) }
            if !groupes.isEmpty {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8 * u), count: 2), spacing: 8 * u) {
                    ForEach(groupes) { TuileDossier(tache: $0).transition(.ligne) }
                }
                .padding(EdgeInsets(top: 2 * u, leading: 4 * u, bottom: 6 * u, trailing: 4 * u))
            }
            if !seules.isEmpty {
                if etat.dossier == nil, !groupes.isEmpty {
                    Text("Sans dossier")
                        .font(style.police(13, .semibold))
                        .foregroundStyle(Color(style.palette.doux))
                        .padding(EdgeInsets(top: 12 * u, leading: 10 * u, bottom: 4 * u, trailing: 10 * u))
                        .accessibilityAddTraits(.isHeader)
                }
                ForEach(seules) { tache in
                    Ligne(ligne: LigneArbre(tache: tache, niveau: 0, groupe: false, ouverte: false), arborescence: false).transition(.ligne)
                }
            }
            if taches.isEmpty { RienAFaire() }
        }
        .background { if let id = etat.dossier { Zone(depot: .tache(id), registre: controleur.zones) } }
    }
}

private struct EnteteDossier: View {
    let tache: Tache
    @Environment(Controleur.self) private var controleur
    @Environment(Etat.self) private var etat
    @Environment(\.style) private var style
    @State private var survol = false

    var body: some View {
        let u = style.u
        let depot = tache.parent.map(Depot.tache) ?? .premierNiveau
        let chemin = etat.liste.ancetres(de: tache.id).map(\.texte).joined(separator: " > ")
        HStack(spacing: 8 * u) {
            Button { etat.remonterDossier() } label: {
                Icone(dessin: .chevron).tracee(Color(style.palette.doux), taille: 12 * u, epaisseur: 2 * u).rotationEffect(.degrees(180))
            }
            .buttonStyle(BoutonDiscret(largeur: 30 * u, hauteur: 32 * u, rayon: 6 * u, fond: Color(style.palette.voile(0.6))))
            .accessibilityLabel("Retour")
            VStack(alignment: .leading, spacing: 1 * u) {
                if !chemin.isEmpty {
                    Text(chemin).font(style.police(12)).foregroundStyle(Color(style.palette.doux)).lineLimit(1).truncationMode(.head)
                }
                Titre(tache: tache, taille: 16, graisse: .bold, deplacable: false)
                Infos(tache: tache, groupe: false)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Outils(tache: tache, visibles: survol)
            Importance(tache: tache, etat: etat, taille: 19)
        }
        .padding(EdgeInsets(top: 4 * u, leading: 4 * u, bottom: 8 * u, trailing: 12 * u))
        .background(Zone(depot: depot, estRetour: true, registre: controleur.zones, survol: { survol = $0 }))
        .background(controleur.cible == depot ? Color(style.palette.voile(0.85)) : .clear, in: .rect(cornerRadius: 12 * u))
        .overlay {
            if controleur.cible == depot {
                RoundedRectangle(cornerRadius: 12 * u).strokeBorder(Color(style.palette.accent), lineWidth: 2).allowsHitTesting(false)
            }
        }
    }
}

private struct TuileDossier: View {
    let tache: Tache
    @Environment(Etat.self) private var etat
    @Environment(\.style) private var style
    @State private var survol = false

    var body: some View {
        let u = style.u
        VStack(alignment: .leading, spacing: 10 * u) {
            Text(tache.texte)
                .font(style.police(14, .bold))
                .strikethrough(tache.terminee)
                .foregroundStyle(Color(tache.terminee ? style.palette.doux : style.palette.encre))
                .fixedSize(horizontal: false, vertical: true)
                .allowsHitTesting(false)
            Spacer(minLength: 0)
            HStack(spacing: 6 * u) {
                VStack(alignment: .leading, spacing: 2 * u) { Infos(tache: tache, groupe: true) }
                Spacer(minLength: 0)
                Importance(tache: tache, etat: etat, taille: 19)
            }
        }
        .padding(EdgeInsets(top: 11 * u, leading: 13 * u, bottom: 11 * u, trailing: 13 * u))
        .frame(maxWidth: .infinity, minHeight: 92 * u, alignment: .topLeading)
        .modifier(FondDeTache(tache: tache, rayon: 16 * u, repos: style.palette.voile(0.46), survole: style.palette.voile(0.7), survol: $survol) {
            etat.entrerDansDossier(tache.id)
        })
        .id(tache.id)
        .focusable(interactions: .activate)
        .onKeyPress(.return) {
            etat.entrerDansDossier(tache.id)
            return .handled
        }
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: "Ouvrir \(tache.texte)") { etat.entrerDansDossier(tache.id) }
    }
}

// MARK: - C. Mosaïque

struct VueMosaique: View {
    @Environment(Etat.self) private var etat
    @Environment(\.style) private var style

    var body: some View {
        @Bindable var etat = etat
        let u = style.u
        let tuiles = etat.tuilesMosaique
        VStack(spacing: 8 * u) {
            Picker("Filtrer", selection: $etat.filtre) {
                Text("Toutes les tâches").tag(Tache.ID?.none)
                ForEach(etat.optionsFiltre) { option in
                    Text(String(repeating: "\u{2003}", count: option.niveau) + option.tache.texte).tag(Tache.ID?.some(option.id))
                }
            }
            .labelsHidden()
            .buttonSizing(.flexible)
            if tuiles.isEmpty {
                RienAFaire()
            } else {
                GrilleMosaique(espace: 7 * u) {
                    ForEach(tuiles) { tache in
                        TuileMosaique(tache: tache, colonnes: colonnes(tache))
                            .layoutValue(key: Colonnes.self, value: colonnes(tache))
                            .transition(.ligne)
                    }
                }
            }
        }
        .padding(.horizontal, 4 * u)
    }

    private func colonnes(_ tache: Tache) -> Int {
        Mosaique.largeur(importance: tache.importance, terminee: tache.terminee && !etat.partantes.contains(tache.id))
    }
}

nonisolated private struct Colonnes: LayoutValueKey { static let defaultValue = 2 }

private struct GrilleMosaique: Layout {
    let espace: CGFloat

    private func cadres(_ vues: Subviews, largeur: CGFloat) -> (cadres: [CGRect], hauteur: CGFloat) {
        let pas = (largeur + espace) / CGFloat(Mosaique.colonnes)
        let colonnes = vues.map { $0[Colonnes.self] }
        let places = Mosaique.placer(largeurs: colonnes)
        let largeurs = colonnes.map { max(0, pas * CGFloat($0) - espace) }
        var hauteurs = Array(repeating: CGFloat.zero, count: (places.map(\.rangee).max() ?? -1) + 1)
        for (i, vue) in vues.enumerated() {
            hauteurs[places[i].rangee] = max(hauteurs[places[i].rangee], vue.sizeThatFits(ProposedViewSize(width: largeurs[i], height: nil)).height)
        }
        var sommets: [CGFloat] = [0]
        for hauteur in hauteurs { sommets.append(sommets.last! + hauteur + espace) }
        let cadres = places.indices.map { i in
            CGRect(x: pas * CGFloat(places[i].colonne), y: sommets[places[i].rangee], width: largeurs[i], height: hauteurs[places[i].rangee])
        }
        return (cadres, max(0, sommets.last! - espace))
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let largeur = proposal.width ?? 320
        return CGSize(width: largeur, height: cadres(subviews, largeur: largeur).hauteur)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (vue, cadre) in zip(subviews, cadres(subviews, largeur: bounds.width).cadres) {
            vue.place(at: CGPoint(x: bounds.minX + cadre.minX, y: bounds.minY + cadre.minY), proposal: ProposedViewSize(cadre.size))
        }
    }
}

private struct TuileMosaique: View {
    let tache: Tache
    let colonnes: Int
    @Environment(Etat.self) private var etat
    @Environment(\.style) private var style
    @State private var survol = false

    private var titre: (taille: CGFloat, graisse: Font.Weight) {
        switch colonnes {
        case 6: (18, .bold)
        case 3: (14, .semibold)
        default: (12.6, .medium)
        }
    }

    var body: some View {
        let u = style.u
        let voile = colonnes == 6 ? 0.74 : colonnes == 3 ? 0.5 : 0.34
        let chemin = etat.liste.ancetres(de: tache.id).map(\.texte).joined(separator: " > ")
        VStack(alignment: .leading, spacing: 6 * u) {
            HStack(alignment: .top, spacing: 8 * u) {
                CaseACocher(tache: tache, taille: 17)
                VStack(alignment: .leading, spacing: 2 * u) {
                    Titre(tache: tache, taille: titre.taille, graisse: titre.graisse)
                    Infos(tache: tache, groupe: false)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if survol { Outils(tache: tache, visibles: true, avecAjout: false) }
            }
            Spacer(minLength: 0)
            HStack(spacing: 6 * u) {
                Text(chemin).font(style.police(12)).foregroundStyle(Color(style.palette.doux)).lineLimit(1).truncationMode(.tail).allowsHitTesting(false)
                Spacer(minLength: 0)
                Importance(tache: tache, etat: etat, taille: colonnes == 6 ? 26 : 16)
            }
        }
        .padding(EdgeInsets(top: 9 * u, leading: 11 * u, bottom: 9 * u, trailing: 11 * u))
        .frame(maxWidth: .infinity, minHeight: 78 * u, maxHeight: .infinity, alignment: .topLeading)
        .modifier(FondDeTache(tache: tache, rayon: 14 * u, repos: style.palette.voile(voile), survole: style.palette.voile(0.85), accepteDepot: false, survol: $survol) {
            etat.editer(tache.id)
        })
        .id(tache.id)
    }
}
