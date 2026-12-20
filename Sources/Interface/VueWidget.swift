import AppKit
import Noyau
import SwiftUI

struct VueWidget: View {
    let controleur: Controleur
    private var etat: Etat { controleur.etat }

    var body: some View {
        Habillage(etat: etat) { Cadre(controleur: controleur) }
            .environment(controleur)
            .environment(etat)
            .onChange(of: controleur.tailleVoulue) { controleur.ajusterFenetre(anime: true) }
            .onChange(of: etat.reglages) { controleur.appliquerReglages() }
    }

    private struct Cadre: View {
        let controleur: Controleur
        @Environment(\.style) private var style
        @Environment(\.accessibilityReduceMotion) private var reduireAnimations

        var body: some View {
            VStack(alignment: .leading, spacing: 0) {
                VueEntete()
                if !controleur.replie {
                    VueCorps()
                        .frame(width: controleur.largeurDeplie)
                        .transition(.opacity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(fond(replie: controleur.replie))
            .clipShape(.rect(cornerRadius: 26 * style.u))
            .animation(reduireAnimations ? nil : .easeOut(duration: 0.2), value: controleur.replie)
        }

        private func fond(replie: Bool) -> some View {
            let p = style.palette
            return Color(p.teinteVerre).opacity(replie ? p.opacitePastille : p.opaciteListe)
        }
    }
}

private struct VueEntete: View {
    @Environment(Controleur.self) private var controleur
    @Environment(Etat.self) private var etat
    @Environment(\.style) private var style

    var body: some View {
        let u = style.u
        let libelle = etat.reglages.comptage.libelle(pour: etat.compteur)
        HStack(spacing: 0) {
            HStack(spacing: 8 * u) {
                Text("\(etat.compteur)").font(style.police(26, .bold)).monospacedDigit().tracking(-0.8 * u)
                if etat.reglages.afficherLibelle || !controleur.replie {
                    Text(libelle).font(style.police(15, .medium))
                }
            }
            .fixedSize()
            .onGeometryChange(for: CGFloat.self, of: \.size.width) { controleur.largeurTete = $0 }
            if !controleur.replie {
                Spacer(minLength: 0)
                Icone(dessin: .chevron).tracee(Color(style.palette.doux), taille: 14 * u, epaisseur: 1.8 * u).rotationEffect(.degrees(-90))
            }
        }
        .padding(.horizontal, 20 * u)
        .frame(width: controleur.replie ? nil : controleur.largeurDeplie, height: Mesures.tete * u)
        .allowsHitTesting(false)
        .background(Zone(pression: { evenement, _ in controleur.presserEntete(evenement) }))
        .focusable(interactions: .activate)
        .onKeyPress(keys: [.return, .space]) { _ in
            controleur.basculerRepli()
            return .handled
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(etat.compteur) \(libelle)")
        .accessibilityHint(controleur.replie ? "Déplier la liste" : "Replier la liste")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { controleur.basculerRepli() }
    }
}

private struct VueCorps: View {
    @Environment(Etat.self) private var etat
    @Environment(\.style) private var style

    var body: some View {
        VStack(spacing: 0) {
            VueSaisie()
                .frame(height: Mesures.saisie * style.u, alignment: .top)
                .overlay(alignment: .top) {
                    if etat.liste.trouver(etat.enMain)?.parent != nil {
                        ZoneDeDepot(depot: .premierNiveau, texte: "Déposer ici pour sortir au premier niveau", couleur: style.palette.accent, fond: style.palette.accentDoux, surCouleur: style.palette.surAccent)
                            .padding(.horizontal, 12 * style.u)
                            .frame(height: 42 * style.u)
                    }
                }
            VueListe()
            VuePied().frame(height: Mesures.pied * style.u)
        }
    }
}

private struct ZoneDeDepot: View {
    let depot: Depot
    let texte: String
    let couleur: RVB
    let fond: RVB
    let surCouleur: RVB
    @Environment(Controleur.self) private var controleur
    @Environment(\.style) private var style

    var body: some View {
        let visee = controleur.cible == depot
        let forme = RoundedRectangle(cornerRadius: 14 * style.u)
        Text(texte)
            .font(style.police(13, .semibold))
            .foregroundStyle(Color(visee ? surCouleur : couleur))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(visee ? couleur : fond), in: forme)
            .overlay(forme.strokeBorder(Color(couleur), style: StrokeStyle(lineWidth: 1.5, dash: [5, 4])))
            .background(Zone(depot: depot, registre: controleur.zones))
    }
}

private struct VueSaisie: View {
    @Environment(Controleur.self) private var controleur
    @Environment(Etat.self) private var etat
    @Environment(\.style) private var style
    @State private var active = false

    var body: some View {
        let u = style.u
        let p = style.palette
        let outilsVisibles = active || !etat.brouillon.texte.isEmpty || etat.brouillon.echeance != nil
        let forme = RoundedRectangle(cornerRadius: 14 * u)
        let invite = etat.destinationSaisie.map { "Ajouter dans \($0.texte)" } ?? "Ajouter une tâche"
        HStack(spacing: 6 * u) {
            ChampSaisie(controleur: controleur, police: .systemFont(ofSize: 14 * u), encre: NSColor(p.encre), accent: NSColor(p.accent), actif: $active)
                .overlay(alignment: .leading) {
                    if etat.brouillon.texte.isEmpty {
                        Text(invite).font(style.police(14)).foregroundStyle(Color(p.doux)).lineLimit(1).padding(.leading, 2).allowsHitTesting(false).accessibilityHidden(true)
                    }
                }
                .padding(.leading, 12 * u)
            if outilsVisibles {
                if etat.reglages.afficherEcheances {
                    BoutonEcheance(id: nil, echeance: etat.brouillon.echeance, proximiteVisible: true)
                }
                Importance(cible: .brouillon, valeur: etat.importanceBrouillonAffichee, reglable: true, terminee: false, taille: 19)
            }
        }
        .padding(.trailing, 12 * u)
        .frame(height: 40 * u)
        .background(Zone(curseur: .iBeam, pression: { _, _ in controleur.activerSaisie() }))
        .background(Color(p.voile(0.5)), in: forme)
        .overlay(forme.strokeBorder(active ? Color(p.accent) : Color(p.voile(0.65)), lineWidth: 1).allowsHitTesting(false))
        .padding(.horizontal, 12 * u)
    }
}

private struct VueListe: View {
    @Environment(Controleur.self) private var controleur
    @Environment(Etat.self) private var etat
    @Environment(\.style) private var style
    @Environment(\.accessibilityReduceMotion) private var reduireAnimations
    @State private var resteAuDessous = false
    @State private var eclat: Tache.ID?

    var body: some View {
        @Bindable var controleur = controleur
        let u = style.u
        ScrollViewReader { lecteur in
            ScrollView {
                contenu
                    .padding(.horizontal, 8 * u)
                    .padding(.bottom, 10 * u)
                    .environment(\.eclat, eclat)
                    .onGeometryChange(for: CGFloat.self, of: \.size.height) { controleur.hauteurListe = $0 }
            }
            .scrollPosition($controleur.defilement)
            .scrollBounceBehavior(.basedOnSize)
            .onScrollGeometryChange(for: [CGFloat].self) { g in
                [g.contentOffset.y, g.contentSize.height - g.containerSize.height - g.contentOffset.y]
            } action: { _, valeurs in
                controleur.decalageListe = max(0, valeurs[0])
                resteAuDessous = valeurs[1] > 2
            }
            .mask { MasqueDefilement(controleur: controleur, resteAuDessous: resteAuDessous) }
            .background(Zone(repere: controleur.zoneListe))
            .onChange(of: etat.miseEnEvidence) { _, nouvelle in
                guard let id = nouvelle?.id else { return }
                eclat = id
                Task {
                    // Laisse la ligne prendre sa place avant de défiler jusqu'à elle.
                    try? await Task.sleep(for: .milliseconds(60))
                    lecteur.scrollTo(id)
                    withAnimation(.easeIn(duration: 0.9)) { eclat = nil }
                }
            }
            .onChange(of: etat.edition?.id) { _, id in
                if let id { lecteur.scrollTo(id) }
            }
        }
    }

    @ViewBuilder private var contenu: some View {
        switch etat.reglages.disposition {
        case .arborescence: VueArborescence().animation(mouvement, value: etat.lignesArbre).transition(.identity)
        case .dossiers: VueDossiers().animation(mouvement, value: etat.enfantsMontres(de: etat.dossier)).transition(.identity)
        case .mosaique: VueMosaique().animation(mouvement, value: etat.tuilesMosaique).transition(.identity)
        }
    }

    private var mouvement: Animation? { reduireAnimations ? nil : .rangement }
}

/// Vue à part : sinon chaque pas de défilement recalculerait toute la liste.
private struct MasqueDefilement: View {
    let controleur: Controleur
    let resteAuDessous: Bool

    var body: some View {
        let hauteur = 14 * controleur.etat.reglages.taille.echelle
        VStack(spacing: 0) {
            LinearGradient(colors: [controleur.decalageListe > 2 ? .clear : .black, .black], startPoint: .top, endPoint: .bottom).frame(height: hauteur)
            Color.black
            LinearGradient(colors: [.black, resteAuDessous ? .clear : .black], startPoint: .top, endPoint: .bottom).frame(height: hauteur)
        }
    }
}

private struct VuePied: View {
    @Environment(Controleur.self) private var controleur
    @Environment(\.accessibilityReduceMotion) private var reduireAnimations
    @Environment(Etat.self) private var etat
    @Environment(\.style) private var style

    var body: some View {
        let u = style.u
        let p = style.palette
        VStack(spacing: 0) {
            Color(p.trait).frame(height: 1)
            if etat.enMain != nil {
                ZoneDeDepot(depot: .corbeille, texte: "Déposer ici pour supprimer", couleur: p.retard, fond: p.retardDoux, surCouleur: p.surRetard)
                    .padding(EdgeInsets(top: 4 * u, leading: 10 * u, bottom: 6 * u, trailing: 10 * u))
            } else {
                commandes
            }
        }
        .overlay(alignment: .top) {
            // Hauteur nulle, contenu aligné en bas : l'avis grandit vers le haut sans recouvrir le pied.
            ZStack {
                if let avis = etat.avis {
                    VueAvis(avis: avis)
                        .padding(.horizontal, 10 * u)
                        .transition(.opacity.combined(with: .offset(y: 8)))
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(height: 0, alignment: .bottom)
            .offset(y: -8 * u)
        }
        .animation(reduireAnimations ? nil : .easeOut(duration: 0.2), value: etat.avis)
        .onChange(of: etat.avis) { _, avis in
            if let avis { AccessibilityNotification.Announcement(avis.texte).post() }
        }
    }

    private var commandes: some View {
        @Bindable var etat = etat
        let u = style.u
        let p = style.palette
        let fond = Color(p.voile(0.6))
        let nombre = etat.nombreTerminees
        return HStack(spacing: 4 * u) {
            Toggle(isOn: $etat.voirTerminees) {
                Text(nombre > 0 ? "Terminées (\(nombre))" : "Terminées")
            }
            .toggleStyle(Bascule())
            .accessibilityLabel("Afficher les terminées")
            Spacer(minLength: 0)
            if etat.reglages.disposition == .arborescence, !etat.groupesMontres.isEmpty {
                Button(etat.unGroupeEstOuvert ? "Tout fermer" : "Tout ouvrir") { etat.toutOuvrirOuFermer() }
                    .buttonStyle(BoutonDiscret(hauteur: 30 * u, rayon: 9 * u, marge: 9 * u, fond: fond))
            }
            Button { controleur.basculerReglages() } label: {
                Icone(dessin: .reglages).tracee(Color(p.doux), taille: 17 * u, epaisseur: 1.5 * u)
            }
            .buttonStyle(BoutonDiscret(largeur: 32 * u, hauteur: 30 * u, rayon: 9 * u, fond: fond, actif: controleur.reglagesOuverts))
            .help("Réglages")
            .accessibilityLabel("Réglages")
        }
        .font(style.police(13, .semibold))
        .foregroundStyle(Color(p.doux))
        .padding(.leading, 18 * u)
        .padding(.trailing, 10 * u)
        .frame(maxHeight: .infinity)
    }
}

/// Interrupteur de la maquette.
struct Bascule: ToggleStyle {
    @Environment(\.style) private var style
    @Environment(\.accessibilityReduceMotion) private var reduireAnimations

    func makeBody(configuration: Configuration) -> some View {
        let u = style.u
        Button { configuration.isOn.toggle() } label: {
            HStack(spacing: 9 * u) {
                Capsule()
                    .fill(configuration.isOn ? Color(style.palette.accent) : Color(style.palette.gris))
                    .frame(width: 38 * u, height: 24 * u)
                    .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                        Circle().fill(.white).shadow(color: .black.opacity(0.3), radius: 1.5 * u, y: 1).padding(2.5 * u)
                    }
                    .animation(reduireAnimations ? nil : .easeOut(duration: 0.2), value: configuration.isOn)
                configuration.label.lineLimit(1)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation { Toggle(isOn: configuration.$isOn) { configuration.label } }
    }
}

private struct VueAvis: View {
    let avis: Avis
    @Environment(Etat.self) private var etat
    @Environment(\.style) private var style

    var body: some View {
        let u = style.u
        let p = style.palette
        HStack(spacing: 12 * u) {
            Text(avis.texte).lineLimit(avis.annulable ? 1 : 2).truncationMode(.middle).help(avis.texte)
            Spacer(minLength: 0)
            Button(avis.annulable ? "Annuler" : "Fermer") { avis.annulable ? etat.annuler() : etat.fermerAvis() }
                .buttonStyle(BoutonDiscret(hauteur: 26 * u, rayon: 11 * u, marge: 10 * u, fond: Color(p.lienAvis).opacity(0.16)))
                .foregroundStyle(Color(p.lienAvis))
                .fontWeight(.semibold)
        }
        .font(style.police(13, .medium))
        .foregroundStyle(Color(p.surAvis))
        .padding(.leading, 14 * u)
        .padding(.trailing, 6 * u)
        .padding(.vertical, 2 * u)
        .frame(minHeight: 36 * u)
        .background(Color(p.avis), in: .rect(cornerRadius: 17 * u))
        .shadow(color: .black.opacity(0.25), radius: 8, y: 4)
    }
}
