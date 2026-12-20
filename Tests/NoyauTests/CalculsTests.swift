import Foundation
import Testing
@testable import Noyau

@Suite struct CalculsTests {
    let liste = ListeTaches([
        Tache(id: 1, texte: "Groupe", importance: 1),
        Tache(id: 2, texte: "Sous-groupe", importance: 10, parent: 1),
        Tache(id: 3, texte: "Faite", importance: 9, parent: 2, terminee: true),
        Tache(id: 4, texte: "À faire", importance: 6, parent: 2, echeance: vendredi.plus(-1)),
        Tache(id: 5, texte: "Seule", importance: 6, echeance: vendredi),
    ])

    @Test func importanceDUnGroupe() {
        #expect(liste.importance(de: liste.trouver(1)!) == 6)
        var l = liste
        _ = l.terminer(4)
        #expect(l.importance(de: l.trouver(1)!) == 10, "il ne reste que le sous-groupe, qui reprend sa propre importance")
        _ = l.terminer(2)
        #expect(l.importance(de: l.trouver(1)!) == 1)
    }

    @Test func compteurSansLesGroupes() {
        #expect(liste.compter(.toutes, seuil: .huit, aujourdhui: vendredi) == 2)
        #expect(liste.compter(.jour, seuil: .huit, aujourdhui: vendredi.plus(-1)) == 1)
        #expect(liste.compter(.importantes, seuil: .six, aujourdhui: vendredi) == 2)
        #expect(liste.compter(.importantes, seuil: .jamais, aujourdhui: vendredi) == 0)
        #expect(liste.nombreEnRetard(dans: 1, aujourdhui: vendredi) == 1)
    }

    @Test func terminerEtRouvrir() {
        var l = liste
        #expect(l.terminer(1) == [1, 2, 4])
        l.rouvrir(4)
        #expect(l.taches.filter(\.terminee).map(\.id) == [3])
    }

    @Test func rangementsInterdits() {
        #expect(!liste.peutRanger(1, dans: .tache(1)))
        #expect(!liste.peutRanger(1, dans: .tache(4)), "dans sa propre branche")
        #expect(!liste.peutRanger(5, dans: .tache(3)), "dans une tâche terminée")
        #expect(!liste.peutRanger(4, dans: .tache(2)), "déjà dedans")
        #expect(!liste.peutRanger(5, dans: .premierNiveau))
        #expect(liste.peutRanger(4, dans: .tache(1)))
        #expect(liste.peutRanger(1, dans: .corbeille))
    }

    @Test func tris() {
        let l = ListeTaches([
            Tache(id: 1, texte: "zèbre", importance: 3, echeance: vendredi.plus(9)),
            Tache(id: 2, texte: "Été", importance: 5),
            Tache(id: 3, texte: "eau", importance: 4, echeance: vendredi.plus(2)),
            Tache(id: 4, texte: "Abri", importance: 10, terminee: true),
            Tache(id: 5, texte: "Urgent", importance: 1, parent: 1, echeance: vendredi),
        ])
        func ordre(_ o: OrdreDeTri) -> [Int] { l.trier(l.enfants(de: nil), par: o).map(\.id) }
        #expect(ordre(.importance) == [2, 3, 1, 4])
        #expect(ordre(.echeance) == [1, 3, 2, 4], "le groupe 1 compte comme sa tâche la plus proche")
        #expect(ordre(.nom) == [3, 2, 1, 4])
        #expect(ordre(.creation) == [1, 2, 3, 4])
    }

    @Test func fichierIncoherentAssaini() {
        let l = ListeTaches([
            Tache(id: 1, texte: "A", importance: 5, parent: 2),
            Tache(id: 2, texte: "B", importance: 5, parent: 1),
            Tache(id: 3, texte: "C", importance: 5, parent: 99),
            Tache(id: 3, texte: "Doublon", importance: 5),
            Tache(id: 4, texte: "D", importance: 50, parent: 4),
        ]).assainie()
        #expect(l.taches.map(\.parent) == [nil, 1, nil, nil])
        #expect(l.trouver(4)?.importance == 10)
        #expect(l.descendants(de: 1).map(\.id) == [2])
    }

    @Test func reglageInconnuNeFaitPasPerdreLesAutres() throws {
        let json = #"{"disposition":"spirale","couleur":"violet","importanceParDefaut":42}"#
        let r = try JSONDecoder().decode(Reglages.self, from: Data(json.utf8))
        #expect(r.disposition == .arborescence)
        #expect(r.couleur == .violet)
        #expect(r.importanceParDefaut == 10)
    }

    @Test func libellesDesDates() {
        func libelle(_ n: Int) -> String { vendredi.plus(n).libelle(aujourdhui: vendredi, format: .relatif) }
        #expect([-3, -1, 0, 1, 2, 6].map(libelle) == ["Retard de 3 jours", "Hier", "Aujourd'hui", "Demain", "Dimanche", "Jeudi"])
        #expect(libelle(18) == "5 janv.")
        #expect(libelle(400) == "22 janv. 2028")
        #expect(vendredi.plus(1).libelle(aujourdhui: vendredi, format: .date) == "19 déc.")
    }

    @Test func calendrier() {
        #expect(vendredi.rangDansLaSemaine == 4)
        #expect(vendredi.lundiSuivant.texte == "2026-12-21")
        #expect(Jour("2026-12-21")!.lundiSuivant.texte == "2026-12-28")
        #expect(Jour("2026-02-30") == nil)
        #expect(vendredi.premierDuMois(decale: 1).texte == "2027-01-01")
        #expect(Jour("2026-08-01")!.grilleDuMois.count == 42)
        #expect(Jour("2026-08-01")!.grilleDuMois.first?.texte == "2026-07-27")
        let presqueMinuitUTC = ISO8601DateFormatter().date(from: "2026-12-18T23:30:00Z")!
        #expect(Jour.aujourdhui(presqueMinuitUTC, fuseau: TimeZone(identifier: "Europe/Paris")!).texte == "2026-12-19")
    }

    @Test func contrasteSurToutFondDEcran() {
        for sombre in [false, true] {
            for couleur in CouleurAccent.allCases {
                for verre in Verre.allCases {
                    let p = Palette(sombre: sombre, couleur: couleur, verre: verre)
                    for fond in [RVB.noir, .blanc, RVB(0xff0000), RVB(0x00ff00), RVB(0x0000ff)] {
                        let liste = p.teinteVerre.pose(sur: fond, opacite: p.opaciteListe)
                        for (nom, texte) in [("encre", p.encre), ("doux", p.doux), ("accent", p.accent), ("retard", p.retard)] {
                            let mesure = texte.contraste(avec: liste)
                            #expect(mesure >= 4.5, "\(nom) \(couleur) \(verre) sombre=\(sombre) fond=\(fond)")
                        }
                        // Une tuile survolée, puis une date survolée dans cette tuile.
                        let tuile = p.voile(0.85).rvb.pose(sur: liste, opacite: p.voile(0.85).opacite)
                        let date = p.voile(0.75).rvb.pose(sur: tuile, opacite: p.voile(0.75).opacite)
                        for (nom, texte) in [("doux", p.doux), ("accent", p.accent), ("retard", p.retard)] {
                            #expect(texte.contraste(avec: tuile) >= 4.5, "\(nom) sur tuile survolée \(couleur) \(verre) sombre=\(sombre) fond=\(fond)")
                            #expect(texte.contraste(avec: date) >= 4.5, "\(nom) sur date survolée \(couleur) \(verre) sombre=\(sombre) fond=\(fond)")
                        }
                        let pastille = p.teinteVerre.pose(sur: fond, opacite: p.opacitePastille)
                        #expect(p.encre.contraste(avec: pastille) >= 4.5, "pastille sombre=\(sombre) fond=\(fond)")
                    }
                    #expect(p.accent.contraste(avec: p.accentDoux) >= 4.5)
                    #expect(p.surAccent.contraste(avec: p.accent) >= 4.5)
                    #expect(p.retard.contraste(avec: p.retardDoux) >= 4.5)
                }
            }
        }
    }
}

@Suite struct GeometrieTests {
    let ecran = CGRect(x: 0, y: 0, width: 1440, height: 900)

    @Test func leBordLePlusProcheResteFixe() {
        let pastille = CGRect(x: 1200, y: 800, width: 130, height: 56)
        let deplie = Ancrage(cadre: pastille, ecran: ecran).cadre(taille: CGSize(width: 360, height: 500), ecran: ecran)
        #expect(deplie.maxX == 1330)
        #expect(deplie.maxY == 856)
        #expect(Ancrage(cadre: CGRect(x: 10, y: 10, width: 130, height: 56), ecran: ecran).cote == .gauche)
    }

    @Test func auBordCommunSeulLEcranDuWidgetLeContient() {
        let voisin = CGRect(x: 1440, y: 0, width: 1440, height: 900)
        let colle = Ancrage(cadre: CGRect(x: 1440, y: 500, width: 360, height: 400), ecran: voisin)
        #expect(!colle.estVisible(sur: ecran))
        #expect(colle.estVisible(sur: voisin))
    }

    @Test func deplieEnBasDEcranRemonteSansPerdreSaPlace() {
        let a = Ancrage(cote: .gauche, x: 20, haut: 100)
        #expect(a.cadre(taille: CGSize(width: 360, height: 500), ecran: ecran).minY == 0)
        #expect(a.cadre(taille: CGSize(width: 130, height: 56), ecran: ecran).maxY == 100)
    }

    @Test func echelleAllerRetourEtPlaceLimitee() {
        for centre in [40.0, 450, 860] {
            for depart in 0...10 {
                let e = EchelleImportance(depart: depart, centre: centre, hauteurEcran: 900, unite: 1)
                #expect(e.y(de: Double(depart)) == centre)
                for v in 0...10 { #expect(abs(e.valeur(en: e.y(de: Double(v))) - Double(v)) < 0.001) }
                #expect(e.y(de: 10) >= 25 && e.y(de: 0) <= 875)
            }
        }
    }

    @Test func mosaiqueCombleLesTrous() {
        let places = Mosaique.placer(largeurs: [6, 3, 2, 3, 2]).map { [$0.rangee, $0.colonne] }
        #expect(places == [[0, 0], [1, 0], [1, 3], [2, 0], [2, 3]])
    }
}
