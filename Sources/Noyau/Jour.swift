import Foundation

/// Une date sans heure, écrite AAAA-MM-JJ dans le fichier.
public struct Jour: Hashable, Comparable, Sendable {
    public let annee: Int
    public let mois: Int
    public let jour: Int

    // UTC : pas de changement d'heure, donc chaque jour dure 24 h.
    private static let calendrier: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()

    private init(dateUTC: Date) {
        let c = Self.calendrier.dateComponents([.year, .month, .day], from: dateUTC)
        annee = c.year!
        mois = c.month!
        jour = c.day!
    }

    public init?(_ texte: String) {
        let parties = texte.split(separator: "-", omittingEmptySubsequences: false)
        guard parties.count == 3, let a = Int(parties[0]), let m = Int(parties[1]), let j = Int(parties[2]) else { return nil }
        let composants = DateComponents(year: a, month: m, day: j)
        guard composants.isValidDate(in: Self.calendrier), let date = Self.calendrier.date(from: composants) else { return nil }
        self.init(dateUTC: date)
    }

    public static func aujourdhui(_ maintenant: Date = Date(), fuseau: TimeZone = .current) -> Jour {
        Jour(dateUTC: maintenant.addingTimeInterval(TimeInterval(fuseau.secondsFromGMT(for: maintenant))))
    }

    public var dateUTC: Date {
        Self.calendrier.date(from: DateComponents(year: annee, month: mois, day: jour))!
    }

    public var texte: String { String(format: "%04d-%02d-%02d", annee, mois, jour) }

    /// 0 pour lundi, 6 pour dimanche.
    public var rangDansLaSemaine: Int {
        (Self.calendrier.component(.weekday, from: dateUTC) + 5) % 7
    }

    public func plus(_ jours: Int) -> Jour {
        Jour(dateUTC: dateUTC.addingTimeInterval(TimeInterval(jours) * 86_400))
    }

    public func ecart(depuis autre: Jour) -> Int {
        Int((dateUTC.timeIntervalSince(autre.dateUTC) / 86_400).rounded())
    }

    public func premierDuMois(decale: Int = 0) -> Jour {
        let premier = Self.calendrier.date(from: DateComponents(year: annee, month: mois, day: 1))!
        return Jour(dateUTC: Self.calendrier.date(byAdding: .month, value: decale, to: premier)!)
    }

    public var lundiSuivant: Jour { plus(7 - rangDansLaSemaine) }

    /// Les semaines entières, du lundi au dimanche, qui couvrent le mois.
    public var grilleDuMois: [Jour] {
        let premier = premierDuMois()
        let debut = premier.plus(-premier.rangDansLaSemaine)
        let total = debut.plus(35).mois == mois ? 42 : 35
        return (0..<total).map(debut.plus)
    }

    public static func < (a: Jour, b: Jour) -> Bool {
        (a.annee, a.mois, a.jour) < (b.annee, b.mois, b.jour)
    }

    public enum Modele: String {
        case jourEtMois = "d MMM"
        case jourMoisAnnee = "d MMM yyyy"
        case jourDeLaSemaine = "EEEE"
        case complet = "EEEE d MMMM yyyy"
        case moisEtAnnee = "MMMM yyyy"
    }

    public func ecrit(_ modele: Modele) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "fr_FR")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = modele.rawValue
        return f.string(from: dateUTC)
    }
}

extension Jour: Codable {
    public init(from decoder: Decoder) throws {
        let conteneur = try decoder.singleValueContainer()
        let texte = try conteneur.decode(String.self)
        guard let jour = Jour(texte) else {
            throw DecodingError.dataCorruptedError(in: conteneur, debugDescription: "Date invalide : \(texte)")
        }
        self = jour
    }

    public func encode(to encoder: Encoder) throws {
        var conteneur = encoder.singleValueContainer()
        try conteneur.encode(texte)
    }
}

public enum ProximiteEcheance: Sendable {
    case depassee, proche, lointaine
}

extension Jour {
    public func proximite(aujourdhui: Jour, seuil: Int) -> ProximiteEcheance {
        let n = ecart(depuis: aujourdhui)
        return n < 0 ? .depassee : n <= seuil ? .proche : .lointaine
    }

    public func libelle(aujourdhui: Jour, format: FormatEcheance) -> String {
        let n = ecart(depuis: aujourdhui)
        let eloigne = n > 300 || n < -60
        let court = ecrit(eloigne ? .jourMoisAnnee : .jourEtMois)
        if format == .date { return court }
        switch n {
        case 0: return "Aujourd'hui"
        case 1: return "Demain"
        case -1: return "Hier"
        case -60 ..< -1: return "Retard de \(-n) jours"
        case 2...6: return ecrit(.jourDeLaSemaine).premiereLettreEnMajuscule
        default: return court
        }
    }
}

extension String {
    public var premiereLettreEnMajuscule: String { prefix(1).uppercased() + dropFirst() }
}
