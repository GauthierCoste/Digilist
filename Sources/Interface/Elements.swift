import AppKit
import Noyau
import SwiftUI

struct CaseACocher: View {
    let tache: Tache
    var taille: CGFloat = 20
    @Environment(Etat.self) private var etat
    @Environment(\.style) private var style
    @Environment(\.accessibilityReduceMotion) private var reduireAnimations
    @State private var survol = false

    var body: some View {
        let d = taille * style.u
        let p = style.palette
        let accent = Color(p.accent)
        Button { etat.cocher(tache.id, terminee: !tache.terminee) } label: {
            Circle()
                .fill(tache.terminee ? accent : .clear)
                .strokeBorder(tache.terminee || survol ? accent : Color(p.doux), lineWidth: 1.6)
                .background(Circle().fill(accent.opacity(survol ? 0.18 : 0)).padding(-4 * style.u))
                .overlay {
                    if tache.terminee {
                        Coche().stroke(Color(p.surAccent), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round)).padding(d * 0.28)
                    }
                }
                .frame(width: d, height: d)
                .scaleEffect(etat.partantes.contains(tache.id) && !reduireAnimations ? 1.08 : 1)
                .animation(reduireAnimations ? nil : .bouncy(duration: 0.32, extraBounce: 0.25), value: tache.terminee)
                .padding(4 * style.u)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .padding(-4 * style.u)
        .background(Zone(survol: { survol = $0 }))
        .accessibilityRepresentation {
            Toggle("Terminer : \(tache.texte)", isOn: Binding(get: { tache.terminee }, set: { etat.cocher(tache.id, terminee: $0) }))
        }
    }

    private struct Coche: Shape {
        func path(in r: CGRect) -> Path {
            var p = Path()
            p.addLines([CGPoint(x: r.minX, y: r.midY), CGPoint(x: r.minX + r.width * 0.36, y: r.maxY - r.height * 0.12), CGPoint(x: r.maxX, y: r.minY + r.height * 0.12)])
            return p
        }
    }
}

/// Le titre : un clic le modifie sur place, presser et glisser déplace la tâche.
struct Titre: View {
    let tache: Tache
    var taille: CGFloat = 14
    var graisse: Font.Weight = .medium
    var deplacable = true
    @Environment(Controleur.self) private var controleur
    @Environment(Etat.self) private var etat
    @Environment(\.style) private var style
    @Environment(\.accessibilityReduceMotion) private var reduireAnimations

    private static let f2 = KeyEquivalent("\u{F705}")
    @State private var repere = Repere()

    var body: some View {
        if let edition = etat.edition, edition.id == tache.id { editeur(edition) } else { lecture }
    }

    private func editeur(_ edition: Edition) -> some View {
        EditeurTitre(
            etat: etat,
            edition: edition,
            police: .systemFont(ofSize: max(10, taille * style.u), weight: graisse.appKit),
            encre: NSColor(style.palette.encre),
            accent: NSColor(style.palette.accent)
        )
        .id(edition.jeton)
        .frame(maxWidth: .infinity)
        .overlay(alignment: .leading) {
            if edition.texte.isEmpty {
                Text(tache.parent == nil ? "Nouvelle tâche" : "Nouvelle sous-tâche")
                    .font(style.police(taille))
                    .foregroundStyle(Color(style.palette.doux))
                    .allowsHitTesting(false)
            }
        }
        .overlay(alignment: .bottom) { Color(style.palette.accent).frame(height: 2).offset(y: 2) }
    }

    private var lecture: some View {
        let debord = 3 * style.u
        let enDepart = etat.partantes.contains(tache.id)
        let passee = tache.terminee && !enDepart
        let texte = Text(tache.texte).font(style.police(taille, passee ? .regular : graisse))
        return texte
            .strikethrough(passee || (enDepart && reduireAnimations))
            .foregroundStyle(Color(passee ? style.palette.doux : style.palette.encre))
            .overlay(alignment: .topLeading) {
                if enDepart, !reduireAnimations { TitreBarre(texte: texte) }
            }
            .fixedSize(horizontal: false, vertical: true)
            .allowsHitTesting(false)
            .background(Zone(curseur: .iBeam, pression: { evenement, zone in
                var point = zone.convert(evenement.locationInWindow, from: nil)
                point.y -= debord
                let editer = { etat.editer(tache.id, pointDuClic: point) }
                if deplacable { controleur.presserTache(tache.id, evenement, clic: editer) } else { editer() }
            }).padding(.vertical, -debord))
            .background(Zone(repere: repere))
            .focusable(interactions: .activate)
            .onKeyPress(keys: [.return, Self.f2]) { _ in
                etat.editer(tache.id)
                return .handled
            }
            .accessibilityAddTraits(.isButton)
            .accessibilityHint("Modifier le titre")
            .accessibilityAction { etat.editer(tache.id) }
            .accessibilityAction(named: "Supprimer") { etat.supprimer(tache.id) }
            .accessibilityActions {
                if !tache.terminee, etat.reglages.afficherEcheances {
                    Button(tache.echeance == nil ? "Ajouter une échéance" : "Changer l'échéance") { controleur.ouvrirCalendrier(pour: tache.id, repere: repere) }
                }
                // Une tâche en création n'a pas de tuile en mosaïque.
                if !tache.terminee, etat.reglages.disposition != .mosaique {
                    Button("Ajouter une sous-tâche") { etat.creerSousTache(dans: tache.id) }
                }
            }
    }
}

/// Le trait qui barre le titre de gauche à droite quand on coche.
private struct TitreBarre: View {
    let texte: Text
    @State private var avancee: CGFloat = 0
    @Environment(\.style) private var style

    var body: some View {
        texte.strikethrough()
            .foregroundStyle(Color(style.palette.doux))
            .mask(alignment: .leading) { Rectangle().scaleEffect(x: avancee, anchor: .leading) }
            .onAppear { withAnimation(.easeOut(duration: 0.35).delay(0.08)) { avancee = 1 } }
            .accessibilityHidden(true)
    }
}

extension Font.Weight {
    var appKit: NSFont.Weight {
        switch self {
        case .bold: .bold
        case .semibold: .semibold
        case .medium: .medium
        default: .regular
        }
    }
}

/// Le chiffre d'importance : presser et monter ou descendre, cliquer, ou flèches et chiffres au clavier.
struct Importance: View {
    let cible: CibleImportance
    let valeur: Int
    let reglable: Bool
    let terminee: Bool
    var taille: CGFloat = 16
    @Environment(Controleur.self) private var controleur
    @Environment(Etat.self) private var etat
    @Environment(\.style) private var style
    @State private var survol = false
    @FocusState private var active: Bool

    var body: some View {
        let u = style.u
        let p = style.palette
        let haute = !terminee && etat.reglages.seuil.estAtteint(par: valeur)
        let montreVoisines = reglable && (survol || active) && etat.enMain == nil
        Text("\(valeur)")
            .font(style.police(terminee ? 15 : taille, terminee ? .medium : .bold))
            .monospacedDigit()
            .foregroundStyle(Color(terminee ? p.doux : haute ? p.accent : p.encre))
            .padding(.horizontal, 3 * u)
            .frame(minWidth: taille * 1.45 * u)
            .background {
                if haute { RoundedRectangle(cornerRadius: taille * 0.5 * u).fill(Color(p.accentDoux)) }
            }
            .frame(minWidth: 30 * u, minHeight: 40 * u)
            .background(montreVoisines ? Color(p.voile(0.75)) : .clear, in: .rect(cornerRadius: 9 * u))
            .overlay(alignment: .top) { if montreVoisines, valeur < 10 { voisine(valeur + 1) } }
            .overlay(alignment: .bottom) { if montreVoisines, valeur > 0 { voisine(valeur - 1) } }
            .allowsHitTesting(false)
            .background { if reglable { zone } }
            .padding(.vertical, -10 * u)
            .padding(.trailing, -5 * u)
            .focusable(reglable, interactions: .edit)
            .focused($active)
            .onKeyPress(phases: [.down, .repeat], action: touche)
            .help(reglable || terminee ? "" : "Reprise de la sous-tâche la plus importante")
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Importance")
            .accessibilityValue("\(valeur) sur 10")
            .accessibilityAdjustableAction { sens in
                guard reglable else { return }
                etat.reglerImportance(valeur + (sens == .increment ? 1 : -1), pour: cible)
            }
    }

    private var zone: some View {
        Zone(curseur: .resizeUpDown, survol: { survol = $0 }, pression: { evenement, vue in
            controleur.presserImportance(cible, evenement, vue)
        })
    }

    private func voisine(_ n: Int) -> some View {
        Text("\(n)").font(.system(size: max(10, 10 * style.u), weight: .semibold)).monospacedDigit().foregroundStyle(Color(style.palette.doux))
    }

    private func touche(_ touche: KeyPress) -> KeyPress.Result {
        guard reglable else { return .ignored }
        let voulue: Int
        switch touche.key {
        case .upArrow: voulue = valeur + 1
        case .downArrow: voulue = valeur - 1
        default:
            guard touche.modifiers.isDisjoint(with: [.command, .control, .option]), let chiffre = Int(touche.characters), 0...9 ~= chiffre else { return .ignored }
            voulue = chiffre
        }
        etat.reglerImportance(voulue, pour: cible)
        return .handled
    }
}

extension Importance {
    init(tache: Tache, etat: Etat, taille: CGFloat) {
        self.init(
            cible: .tache(tache.id),
            valeur: etat.importanceAffichee(tache),
            reglable: etat.liste.importanceEstReglable(tache),
            terminee: tache.terminee,
            taille: taille
        )
    }
}

/// La date posée, ou l'icône calendrier quand il n'y en a pas.
struct BoutonEcheance: View {
    /// Absent : l'échéance de la saisie rapide.
    let id: Tache.ID?
    let echeance: Jour?
    var proximiteVisible = true
    @Environment(Controleur.self) private var controleur
    @Environment(Etat.self) private var etat
    @Environment(\.style) private var style
    @State private var repere = Repere()

    var body: some View {
        let u = style.u
        let p = style.palette
        if let echeance {
            let proximite = echeance.proximite(aujourdhui: etat.aujourdhui, seuil: etat.reglages.miseEnAvant.jours)
            let couleur = !proximiteVisible || proximite == .lointaine ? p.doux : proximite == .proche ? p.accent : p.retard
            let complet = echeance.ecrit(.complet)
            Button(action: ouvrir) {
                Text(echeance.libelle(aujourdhui: etat.aujourdhui, format: etat.reglages.formatEcheance))
                    .font(style.police(12, couleur == p.doux ? .medium : .bold))
                    .foregroundStyle(Color(couleur))
                    .lineLimit(1)
                    .fixedSize()
            }
            .buttonStyle(BoutonDiscret(hauteur: max(20, 20 * u), rayon: 7 * u, marge: 5 * u, fond: Color(p.voile(0.75))))
            .padding(.horizontal, -5 * u)
            .padding(.vertical, -2 * u)
            .background(Zone(repere: repere))
            .disabled(!proximiteVisible)
            .help(complet)
            .accessibilityLabel(proximiteVisible && echeance < etat.aujourdhui ? "Échéance en retard : \(complet)" : "Échéance : \(complet)")
        } else {
            BoutonOutil(dessin: .calendrier, aide: "Ajouter une échéance", action: ouvrir).background(Zone(repere: repere))
        }
    }

    private func ouvrir() { controleur.ouvrirCalendrier(pour: id, repere: repere) }
}

struct BoutonOutil: View {
    let dessin: Icone.Dessin
    let aide: String
    let action: () -> Void
    @Environment(\.style) private var style

    var body: some View {
        let u = style.u
        Button(action: action) {
            Icone(dessin: dessin).tracee(Color(style.palette.accent), taille: (dessin == .calendrier ? 15 : 13) * u, epaisseur: (dessin == .calendrier ? 1.5 : 2) * u)
        }
        .buttonStyle(BoutonDiscret(largeur: 24 * u, hauteur: 26 * u, rayon: 8 * u, fond: Color(style.palette.voile(0.75))))
        .help(aide)
        .accessibilityLabel(aide)
    }
}

/// Calendrier et + qui apparaissent au survol de la ligne.
struct Outils: View {
    let tache: Tache
    let visibles: Bool
    var avecAjout = true
    @Environment(Etat.self) private var etat
    @Environment(\.style) private var style
    @FocusState private var outilActif: Outil?

    private enum Outil { case echeance, ajout }

    var body: some View {
        if !tache.terminee, !tache.enCreation {
            HStack(spacing: 0) {
                if tache.echeance == nil, etat.reglages.afficherEcheances {
                    BoutonEcheance(id: tache.id, echeance: nil).focused($outilActif, equals: .echeance)
                }
                if avecAjout {
                    BoutonOutil(dessin: .plus, aide: "Ajouter une sous-tâche") { etat.creerSousTache(dans: tache.id) }.focused($outilActif, equals: .ajout)
                }
            }
            .padding(.horizontal, -6 * style.u)
            .opacity((visibles || outilActif != nil) && etat.enMain == nil ? 1 : 0)
        }
    }
}

/// Sous le titre : reste à faire, retards du groupe, échéance.
struct Infos: View {
    let tache: Tache
    let groupe: Bool
    @Environment(Etat.self) private var etat
    @Environment(\.style) private var style

    var body: some View {
        let avecEcheances = etat.reglages.afficherEcheances
        let resume = groupe && !tache.terminee
        let retards = resume && avecEcheances ? etat.liste.nombreEnRetard(dans: tache.id, aujourdhui: etat.aujourdhui) : 0
        let echeance = avecEcheances ? tache.echeance : nil
        if resume || echeance != nil {
            // Dans une tuile étroite, les retards et l'échéance passent à la ligne au lieu d'être coupés.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8 * style.u) { elements(resume: resume, retards: retards, echeance: echeance) }
                VStack(alignment: .leading, spacing: 1 * style.u) { elements(resume: resume, retards: retards, echeance: echeance) }
            }
            .lineLimit(1)
            .font(style.police(12))
            .foregroundStyle(Color(style.palette.doux))
        }
    }

    @ViewBuilder private func elements(resume: Bool, retards: Int, echeance: Jour?) -> some View {
        if resume {
            let reste = etat.liste.nombreAFaire(dans: tache.id)
            Text(reste > 0 ? "\(reste) à faire" : "Sous-tâches terminées").allowsHitTesting(false)
        }
        if retards > 0 {
            Text("\(retards) en retard").fontWeight(.bold).foregroundStyle(Color(style.palette.retard)).allowsHitTesting(false)
        }
        if let echeance {
            BoutonEcheance(id: tache.id, echeance: echeance, proximiteVisible: !tache.terminee)
        }
    }
}

/// Survol, cible de dépôt, tâche en main et éclat, communs aux lignes et aux tuiles.
struct FondDeTache: ViewModifier {
    let tache: Tache
    let rayon: CGFloat
    let repos: Teinte?
    let survole: Teinte
    var accepteDepot = true
    @Binding var survol: Bool
    let clic: () -> Void
    @Environment(Controleur.self) private var controleur
    @Environment(Etat.self) private var etat
    @Environment(\.style) private var style
    @Environment(\.eclat) private var eclat

    func body(content: Content) -> some View {
        let p = style.palette
        let visee = controleur.cible == .tache(tache.id)
        let fond = visee ? p.voile(0.85) : survol && etat.enMain == nil ? survole : repos
        let forme = RoundedRectangle(cornerRadius: rayon)
        content
            .background(Zone(depot: accepteDepot ? .tache(tache.id) : nil, curseur: .openHand, registre: controleur.zones, survol: { survol = $0 }, pression: { evenement, _ in
                if tache.enCreation { return }
                controleur.presserTache(tache.id, evenement, clic: clic)
            }))
            .background(fond.map { Color($0) } ?? .clear, in: forme)
            .overlay(forme.strokeBorder(Color(p.accent), lineWidth: 2).opacity(visee || eclat == tache.id ? 1 : 0).allowsHitTesting(false))
            .opacity(etat.enMain == tache.id ? 0.38 : 1)
    }
}
