import AppKit
import Noyau
import Observation
import SwiftUI

// MARK: - Étiquette de la tâche en main

struct VueEtiquette: View {
    let texte: String
    @Environment(\.style) private var style

    var body: some View {
        Text(texte)
            .font(style.police(14, .semibold))
            .lineLimit(1)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(maxWidth: 260)
            .background(Color(style.palette.solide), in: .rect(cornerRadius: 12))
    }
}

// MARK: - Calendrier

@Observable
final class ModeleCalendrier {
    let echeance: Jour?
    let aujourdhui: Jour
    let choisir: (Jour?) -> Void
    /// Jour désigné par le clavier ; son mois est celui qui s'affiche.
    private(set) var jour: Jour
    @ObservationIgnored var surHauteur: (CGFloat) -> Void = { _ in }

    init(echeance: Jour?, aujourdhui: Jour, choisir: @escaping (Jour?) -> Void) {
        self.echeance = echeance
        self.aujourdhui = aujourdhui
        self.choisir = choisir
        jour = echeance ?? aujourdhui
    }

    func changerDeMois(_ ecart: Int) { jour = jour.premierDuMois(decale: ecart) }

    func traiter(_ evenement: NSEvent) -> Bool {
        switch evenement.keyCode {
        case Touche.gauche: jour = jour.plus(-1)
        case Touche.droite: jour = jour.plus(1)
        case Touche.haut: jour = jour.plus(-7)
        case Touche.bas: jour = jour.plus(7)
        case Touche.entree, Touche.entreePaveNumerique: choisir(jour)
        default: return false
        }
        return true
    }
}

struct VueCalendrier: View {
    let modele: ModeleCalendrier
    @Environment(\.style) private var style

    static func hauteur(_ modele: ModeleCalendrier, u: CGFloat) -> CGFloat {
        let semaines = CGFloat(modele.jour.grilleDuMois.count / 7)
        return (20 + 38 + 30 + 22 + 32 * semaines + (modele.echeance == nil ? 0 : 36)) * u
    }

    var body: some View {
        let u = style.u
        let p = style.palette
        VStack(spacing: 0) {
            HStack(spacing: 6 * u) {
                rapide("Aujourd'hui", modele.aujourdhui)
                rapide("Demain", modele.aujourdhui.plus(1))
                rapide("Lundi", modele.aujourdhui.lundiSuivant)
            }
            .padding(.bottom, 8 * u)
            HStack {
                mois("Mois précédent", -1)
                Spacer()
                Text(modele.jour.ecrit(.moisEtAnnee).premiereLettreEnMajuscule).fontWeight(.semibold)
                Spacer()
                mois("Mois suivant", 1)
            }
            .frame(height: 30 * u)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 0) {
                ForEach(Array("LMMJVSD".enumerated()), id: \.offset) { _, lettre in
                    Text(String(lettre)).font(style.police(11)).foregroundStyle(Color(p.doux)).frame(height: 22 * u)
                }
                ForEach(modele.jour.grilleDuMois, id: \.self) { CaseJour(jour: $0, modele: modele) }
            }
            if modele.echeance != nil {
                Button("Retirer l'échéance") { modele.choisir(nil) }
                    .buttonStyle(BoutonDiscret(largeur: 244 * u, hauteur: 30 * u, rayon: 9 * u, fond: Color(p.retardDoux)))
                    .foregroundStyle(Color(p.retard))
                    .fontWeight(.semibold)
                    .padding(.top, 6 * u)
            }
        }
        .font(style.police(13))
        .monospacedDigit()
        .padding(10 * u)
        .background(Color(p.solide), in: .rect(cornerRadius: 18 * u))
        .onChange(of: modele.jour) { modele.surHauteur(Self.hauteur(modele, u: u)) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Échéance")
    }

    private func rapide(_ titre: String, _ jour: Jour) -> some View {
        BoutonRapide(titre: titre) { modele.choisir(jour) }
    }

    private func mois(_ titre: String, _ ecart: Int) -> some View {
        let u = style.u
        return Button { modele.changerDeMois(ecart) } label: {
            Icone(dessin: .chevron).tracee(Color(style.palette.doux), taille: 12 * u, epaisseur: 2 * u).rotationEffect(.degrees(ecart < 0 ? 180 : 0))
        }
        .buttonStyle(BoutonDiscret(largeur: 30 * u, hauteur: 30 * u, rayon: 9 * u, fond: Color(style.palette.accentDoux)))
        .accessibilityLabel(titre)
    }
}

private struct BoutonRapide: View {
    let titre: String
    let action: () -> Void
    @Environment(\.style) private var style
    @State private var survol = false

    var body: some View {
        let p = style.palette
        Button(action: action) {
            Text(titre)
                .fontWeight(.semibold)
                .foregroundStyle(Color(survol ? p.surAccent : p.accent))
                .frame(maxWidth: .infinity)
                .frame(height: 30 * style.u)
                .background(Color(survol ? p.accent : p.accentDoux), in: .rect(cornerRadius: 9 * style.u))
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .background(Zone(survol: { survol = $0 }))
    }
}

private struct CaseJour: View {
    let jour: Jour
    let modele: ModeleCalendrier
    @Environment(\.style) private var style
    @State private var survol = false

    var body: some View {
        let p = style.palette
        let choisi = jour == modele.echeance
        let estAujourdhui = jour == modele.aujourdhui
        let forme = RoundedRectangle(cornerRadius: 10 * style.u)
        let couleur = choisi ? p.surAccent : estAujourdhui ? p.accent : jour.mois != modele.jour.mois ? p.doux : p.encre
        Button { modele.choisir(jour) } label: {
            Text("\(jour.jour)")
                .fontWeight(choisi || estAujourdhui ? .bold : .regular)
                .foregroundStyle(Color(couleur))
                .frame(maxWidth: .infinity)
                .frame(height: 32 * style.u)
                .background(choisi ? Color(p.accent) : survol ? Color(p.accentDoux) : .clear, in: forme)
                .overlay { if estAujourdhui { forme.strokeBorder(Color(p.accent), lineWidth: 1.5).allowsHitTesting(false) } }
                .overlay { if jour == modele.jour { forme.inset(by: 2).strokeBorder(Color(choisi ? p.surAccent : p.accent).opacity(0.6), lineWidth: 2).allowsHitTesting(false) } }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .background(Zone(survol: { survol = $0 }))
        .accessibilityLabel(jour.ecrit(.complet))
        .accessibilityAddTraits(choisi ? .isSelected : [])
    }
}

// MARK: - Échelle d'importance

@Observable
final class ModeleEchelle {
    let echelle: EchelleImportance
    let haut: Double
    /// Position continue de la souris sur l'échelle.
    var valeur: Double
    @ObservationIgnored var survoler: (NSPoint) -> Void = { _ in }
    @ObservationIgnored var quitter: () -> Void = {}
    @ObservationIgnored var choisir: (NSPoint) -> Void = { _ in }

    init(echelle: EchelleImportance, haut: Double) {
        self.echelle = echelle
        self.haut = haut
        valeur = Double(echelle.depart)
    }

    var entiere: Int { Int(valeur.rounded()) }

    /// Chaque valeur entière retient un peu la souris.
    var crantee: Double { Double(entiere) + pow(valeur - Double(entiere), 3) * 4 }
}

struct VueEchelle: View {
    let modele: ModeleEchelle
    @Environment(\.style) private var style

    var body: some View {
        let u = style.u
        let p = style.palette
        let position = modele.crantee
        GeometryReader { g in
            ZStack(alignment: .topLeading) {
                Color(p.solide)
                Color(p.accent.pose(sur: p.solide, opacite: 0.22))
                    .offset(y: modele.echelle.y(de: position) - modele.haut - 15 * u)
                ForEach(0...10, id: \.self) { n in
                    chiffre(n).position(x: g.size.width / 2, y: modele.echelle.y(de: Double(n)) - modele.haut)
                }
            }
        }
        .allowsHitTesting(false)
        .background(Zone(curseur: .resizeUpDown, survol: { if !$0 { modele.quitter() } }, mouvement: modele.survoler, pression: { evenement, _ in
            modele.choisir(evenement.positionEcran)
        }))
        .clipShape(.rect(cornerRadius: 28 * u))
        .accessibilityHidden(true)
    }

    private func chiffre(_ n: Int) -> some View {
        let ecart = abs(Double(n) - modele.crantee)
        let couleur = n == modele.entiere ? style.palette.accent : style.palette.encre
        return Text("\(n)")
            .font(.system(size: 30 * style.u, weight: .bold))
            .monospacedDigit()
            .foregroundStyle(Color(couleur))
            .scaleEffect(max(0.42, 1 - ecart * 0.4))
            .opacity(max(0.75, 1 - ecart * 0.17))
    }
}

// MARK: - Réglages

struct VueReglages: View {
    let controleur: Controleur
    @Environment(\.style) private var style

    static let hauteur: CGFloat = 1082

    var body: some View {
        @Bindable var etat = controleur.etat
        let p = style.palette
        VStack(spacing: 0) {
            HStack {
                Text("Réglages").font(.system(size: 16, weight: .bold)).accessibilityAddTraits(.isHeader)
                Spacer()
                Button { controleur.fermerReglages() } label: {
                    Icone(dessin: .croix).tracee(Color(p.encre), taille: 12, epaisseur: 1.8)
                }
                .buttonStyle(BoutonDiscret(largeur: 30, hauteur: 30, rayon: 9, fond: Color(p.accentDoux)))
                .accessibilityLabel("Fermer les réglages")
            }
            .padding(.leading, 20)
            .padding(.trailing, 12)
            .frame(height: 54)
            ScrollView {
                VStack(spacing: 12) {
                    Bloc("Liste") {
                        Liste("Disposition", $etat.reglages.disposition)
                        Liste("Trier par", $etat.reglages.tri)
                        Liste("Espacement", $etat.reglages.espacement)
                    }
                    Bloc("Importance") {
                        Liste("Mise en avant dès", $etat.reglages.seuil)
                        Option("Nouvelle tâche") {
                            Picker("Nouvelle tâche", selection: $etat.reglages.importanceParDefaut) {
                                ForEach(0...10, id: \.self) { Text("\($0)").tag($0) }
                            }
                        }
                    }
                    Bloc("Échéances") {
                        Interrupteur("Afficher les échéances", $etat.reglages.afficherEcheances)
                        Group {
                            Liste("Format", $etat.reglages.formatEcheance)
                            Liste("Mettre en avant", $etat.reglages.miseEnAvant)
                        }
                        .disabled(!etat.reglages.afficherEcheances)
                    }
                    Bloc("Widget replié") {
                        Liste("Compter", $etat.reglages.comptage)
                        Interrupteur("Afficher le libellé", $etat.reglages.afficherLibelle)
                    }
                    Bloc("Apparence") {
                        Liste("Taille d'affichage", $etat.reglages.taille)
                        Liste("Thème", $etat.reglages.theme)
                        Liste("Couleur", $etat.reglages.couleur)
                        Liste("Verre", $etat.reglages.verre)
                        Liste("Largeur", $etat.reglages.largeur)
                    }
                    Bloc("Sur le Mac") {
                        Interrupteur("Garder sur le bureau", Binding(get: { etat.reglages.surLeBureau }, set: { controleur.garderSurLeBureau($0) }))
                        Liste("Position", $etat.reglages.position).disabled(!etat.reglages.surLeBureau)
                        Interrupteur("Nombre dans la barre", $etat.reglages.nombreDansLaBarre)
                        OptionDemarrage(demarrage: controleur.demarrage)
                    }
                    Button("Revenir aux réglages par défaut") {
                        etat.reglages = Reglages()
                        controleur.demarrage.regler(false)
                    }
                    .buttonStyle(BoutonDiscret(largeur: 306, hauteur: 34, rayon: 11, fond: Color(p.accentDoux)))
                    .foregroundStyle(Color(p.accent))
                    .fontWeight(.semibold)
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 14)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .font(.system(size: 13))
        .background(Color(p.solide), in: .rect(cornerRadius: 26))
    }

    private struct Bloc<Contenu: View>: View {
        let titre: String
        let contenu: Contenu
        @Environment(\.style) private var style

        init(_ titre: String, @ViewBuilder contenu: () -> Contenu) {
            self.titre = titre
            self.contenu = contenu()
        }

        var body: some View {
            VStack(alignment: .leading, spacing: 0) {
                Text(titre).fontWeight(.bold).foregroundStyle(Color(style.palette.accent)).padding(.top, 8).padding(.bottom, 4).accessibilityAddTraits(.isHeader)
                contenu
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(style.palette.accent).opacity(0.07), in: .rect(cornerRadius: 15))
        }
    }

    private struct Option<Commande: View>: View {
        let titre: String
        let commande: Commande
        @Environment(\.isEnabled) private var actif
        @Environment(\.style) private var style

        init(_ titre: String, @ViewBuilder commande: () -> Commande) {
            self.titre = titre
            self.commande = commande()
        }

        var body: some View {
            HStack(spacing: 12) {
                Text(titre).foregroundStyle(Color(actif ? style.palette.encre : style.palette.doux)).lineLimit(1).fixedSize().accessibilityHidden(true)
                Spacer(minLength: 0)
                commande.labelsHidden()
            }
            .frame(minHeight: 36)
        }
    }

    private struct Liste<T: Choix>: View where T.AllCases: RandomAccessCollection {
        let titre: String
        @Binding var valeur: T

        init(_ titre: String, _ valeur: Binding<T>) {
            self.titre = titre
            _valeur = valeur
        }

        var body: some View {
            Option(titre) {
                Picker(titre, selection: $valeur) {
                    ForEach(T.allCases, id: \.self) { Text($0.titre).tag($0) }
                }
                .fixedSize()
            }
        }
    }

    private struct Interrupteur: View {
        let titre: String
        @Binding var valeur: Bool

        init(_ titre: String, _ valeur: Binding<Bool>) {
            self.titre = titre
            _valeur = valeur
        }

        var body: some View {
            Option(titre) { Toggle(titre, isOn: $valeur).toggleStyle(.switch) }
        }
    }

    private struct OptionDemarrage: View {
        let demarrage: Demarrage
        @Environment(\.style) private var style

        var body: some View {
            Interrupteur("Lancer à l'ouverture", Binding(get: { demarrage.actif }, set: { demarrage.regler($0) }))
            if let message = demarrage.message {
                Text(message).font(.system(size: 12)).foregroundStyle(Color(style.palette.doux)).padding(.bottom, 8)
            }
        }
    }
}
