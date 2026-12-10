import Foundation

/// Text catalogue in Portuguese (Portugal) and English, with the same keys.
/// The language is chosen in Settings and does not follow the system after that.
enum L10n {
    /// The three authorship lines. Fixed, in English, in both languages.
    static let developedBy = "Developed by David Arsénio Martins"
    static let website = "https://ividi.dev/"
    static let github = "https://github.com/VidiPT89/"
    static let privacyURL = "https://github.com/VidiPT89/iMarble/blob/main/PRIVACY.md"

    enum Key: String, CaseIterable, Sendable {
        case play, modes, collection, records, settings, rules, again, home, pause, resume, leave
        case language, portuguese, english, appearance, dark, light, system
        case sound, haptics, sensitivity, aim, aimShort, aimLong, hand, right, left
        case ring, hole, line, triangle, daily
        case kid, rival, champion, friendly, keeps
        case pull, rivalAims, coach, out, sunk, burnt, miss, yourShooter
        case emptyRecords, emptyPouch, dailyDone, saveFailed, privacy
        case decade60, decade70, decade80, decade90

        case rulesRing, rulesHole, rulesLine, rulesTriangle
        case tagRing, tagHole, tagLine, tagTriangle, tagDaily
        case level, stake, stakeKeeps, stakeFriendly, decade, today, dailyNote, dailyWonToday
        case designMilk, designAmber, designCatsEye, designGalaxy, designClay, designAgate
        case designOnion, designSteel, designSun, designSchoolyard, designNight, designClearGlass
        case unlockMilk, unlockAmber, unlockCatsEye, unlockGalaxy, unlockClay, unlockAgate
        case unlockOnion, unlockSteel, unlockSun, unlockSchoolyard, unlockNight, unlockClearGlass
        case recHands, recWins, recLosses, recDraws, recOut, recHoles, recBurnt
        case recBestStreak, recDaily, recDayStreak, recKeeps
        case resultWin, resultLose, resultDraw, lastHand, points, hands
        case pouchUp, pouchDown, pouchSame, pouchFriendly, newGlass
        case you, yourTurn, rivalTurn, sudden, suddenHole
        case handYours, handRival, handDraw
        case pouch, pouchCount, close, privacyPolicy, about, inUse, tapToUse, game
        case shootHint, version, matchPoint
    }

    static func text(_ key: Key, _ lang: Language) -> String {
        let table = lang == .pt ? pt : en
        return table[key] ?? en[key] ?? key.rawValue
    }

    static let pt: [Key: String] = [
        .play: "Jogar",
        .modes: "Modalidades",
        .collection: "Coleção",
        .records: "Recordes",
        .settings: "Definições",
        .rules: "Regras",
        .again: "Outra vez",
        .home: "Início",
        .pause: "Pausa",
        .resume: "Continuar",
        .leave: "Sair",
        .language: "Idioma",
        .portuguese: "Português",
        .english: "English",
        .appearance: "Aparência",
        .dark: "Escuro",
        .light: "Claro",
        .system: "Sistema",
        .sound: "Som",
        .haptics: "Vibração",
        .sensitivity: "Sensibilidade do piparote",
        .aim: "Linha de mira",
        .aimShort: "Curta",
        .aimLong: "Longa",
        .hand: "Mão",
        .right: "Direita",
        .left: "Esquerda",
        .ring: "A Roda",
        .hole: "O Buraco",
        .line: "A Linha",
        .triangle: "O Triângulo",
        .daily: "Recreio do dia",
        .kid: "Miúdo",
        .rival: "Rival",
        .champion: "Campeão do recreio",
        .friendly: "À amizade",
        .keeps: "A sério",
        .pull: "Puxa para trás",
        .rivalAims: "O rival prepara o piparote",
        .coach: "Puxa o atirador para trás e solta.",
        .out: "Saiu",
        .sunk: "Buraco",
        .burnt: "Queimado",
        .miss: "Falhou",
        .yourShooter: "O teu atirador",
        .emptyRecords: "Ainda não há mãos.",
        .emptyPouch: "A bolsa não tem berlindes para apostar.",
        .dailyDone: "Recreio de hoje fechado.",
        .saveFailed: "Não foi possível guardar neste dispositivo.",
        .privacy: "Os dados ficam neste dispositivo.",
        .decade60: "Anos 60",
        .decade70: "Anos 70",
        .decade80: "Anos 80",
        .decade90: "Anos 90",

        .rulesRing: "Faz sair as berlindes do giz.\nSe o atirador ficar lá dentro, queimas a vez.\nSe ficares de fora e tiveres feito sair alguma, atiras outra vez desse sítio.\nGanha quem fizer duas mãos primeiro.",
        .rulesHole: "Atira as berlindes ao buraco. Cada uma vale um.\nO atirador a cair vale dois e acaba a vez.\nParar colado ao buraco também acaba a vez.\nGanha quem chegar aos cinco pontos.",
        .rulesLine: "Faz passar as berlindes da meta.\nSe o atirador passar a meta, queimas a vez.\nSe marcares e ficares aquém, continuas desse sítio.\nGanha quem fizer duas mãos primeiro.",
        .rulesTriangle: "O mesmo que a roda, com dez berlindes em triângulo.\nFaz sair do anel.\nAtirador lá dentro, vez queimada.\nGanha quem fizer duas mãos primeiro.",
        .tagRing: "Seis berlindes no círculo de giz. Faz-as sair.",
        .tagHole: "Quatro à volta do buraco. Cada uma conta.",
        .tagLine: "Sete em fila. Empurra-as para lá da meta.",
        .tagTriangle: "Dez em triângulo, como no recreio.",
        .tagDaily: "Um jogo por dia, igual em todos os telemóveis.",
        .level: "Nível",
        .stake: "Aposta",
        .stakeKeeps: "Aposta uma berlinde Leite. Quem ganha a partida leva as duas.",
        .stakeFriendly: "Não mexe na bolsa.",
        .decade: "Década",
        .today: "Hoje",
        .dailyNote: "Nível Rival. A data escolhe a modalidade e a década.",
        .dailyWonToday: "Já ganhaste o recreio de hoje.",

        .designMilk: "Leite",
        .designAmber: "Âmbar",
        .designCatsEye: "Olho de gato",
        .designGalaxy: "Galáxia",
        .designClay: "Barro",
        .designAgate: "Ágata",
        .designOnion: "Cebola",
        .designSteel: "Aço",
        .designSun: "Sol",
        .designSchoolyard: "Recreio",
        .designNight: "Noite",
        .designClearGlass: "Vidro limpo",
        .unlockMilk: "Desde o início. É a berlinde da aposta.",
        .unlockAmber: "Desde o início. É o teu atirador.",
        .unlockCatsEye: "Ganha uma mão da Roda.",
        .unlockGalaxy: "Ganha a Roda ao Campeão do recreio.",
        .unlockClay: "Acaba uma partida nos anos 60.",
        .unlockAgate: "Ganha uma partida do Buraco.",
        .unlockOnion: "Ganha uma partida da Linha.",
        .unlockSteel: "Ganha uma partida do Triângulo.",
        .unlockSun: "Ganha um Recreio do dia.",
        .unlockSchoolyard: "Ganha o Recreio do dia três dias seguidos.",
        .unlockNight: "Chega às 10 vitórias.",
        .unlockClearGlass: "Ganha uma partida em cada uma das quatro modalidades.",

        .recHands: "Mãos jogadas",
        .recWins: "Vitórias",
        .recLosses: "Derrotas",
        .recDraws: "Empates",
        .recOut: "Berlindes feitas sair",
        .recHoles: "Buracos",
        .recBurnt: "Piparotes queimados",
        .recBestStreak: "Melhor série de vitórias",
        .recDaily: "Recreios do dia ganhos",
        .recDayStreak: "Série de dias",
        .recKeeps: "Berlindes ganhas a sério",

        .resultWin: "Ganhaste a partida",
        .resultLose: "O rival ganhou a partida",
        .resultDraw: "Partida empatada",
        .lastHand: "Última mão",
        .points: "Pontos",
        .hands: "Mãos",
        .pouchUp: "A bolsa ganhou %d.",
        .pouchDown: "A bolsa perdeu %d.",
        .pouchSame: "A bolsa fica igual.",
        .pouchFriendly: "À amizade: a bolsa não mexe.",
        .newGlass: "Berlinde nova",
        .you: "Tu",
        .yourTurn: "A tua vez",
        .rivalTurn: "Vez do rival",
        .sudden: "Mão súbita",
        .suddenHole: "O próximo buraco decide",
        .handYours: "Mão para ti",
        .handRival: "Mão para o rival",
        .handDraw: "Mão empatada",
        .pouch: "Bolsa",
        .pouchCount: "%d berlindes",
        .close: "Fechar",
        .privacyPolicy: "Política de privacidade",
        .about: "Sobre",
        .inUse: "Em uso",
        .tapToUse: "Toca para usar como atirador.",
        .game: "Jogo",
        .shootHint: "Toca duas vezes para um piparote médio em frente.",
        .version: "Versão",
        .matchPoint: "Ponto de partida",
    ]

    static let en: [Key: String] = [
        .play: "Play",
        .modes: "Modes",
        .collection: "Collection",
        .records: "Records",
        .settings: "Settings",
        .rules: "Rules",
        .again: "Rematch",
        .home: "Home",
        .pause: "Pause",
        .resume: "Resume",
        .leave: "Leave",
        .language: "Language",
        .portuguese: "Português",
        .english: "English",
        .appearance: "Appearance",
        .dark: "Dark",
        .light: "Light",
        .system: "System",
        .sound: "Sound",
        .haptics: "Haptics",
        .sensitivity: "Flick sensitivity",
        .aim: "Aim line",
        .aimShort: "Short",
        .aimLong: "Long",
        .hand: "Hand",
        .right: "Right",
        .left: "Left",
        .ring: "The Ring",
        .hole: "The Hole",
        .line: "The Line",
        .triangle: "The Triangle",
        .daily: "Schoolyard of the Day",
        .kid: "Kid",
        .rival: "Rival",
        .champion: "Schoolyard Champion",
        .friendly: "Friendly",
        .keeps: "For keeps",
        .pull: "Pull back",
        .rivalAims: "The rival is lining up",
        .coach: "Pull the shooter back and release.",
        .out: "Out",
        .sunk: "Hole",
        .burnt: "Burnt",
        .miss: "Miss",
        .yourShooter: "Your shooter",
        .emptyRecords: "No hands yet.",
        .emptyPouch: "The pouch has no marbles to stake.",
        .dailyDone: "Today's schoolyard is done.",
        .saveFailed: "Could not save on this device.",
        .privacy: "Data stays on this device.",
        .decade60: "The 60s",
        .decade70: "The 70s",
        .decade80: "The 80s",
        .decade90: "The 90s",

        .rulesRing: "Knock the marbles out of the chalk.\nIf your shooter stops inside, the turn is burnt.\nIf it stops outside and you knocked one out, you shoot again from there.\nFirst to two hands.",
        .rulesHole: "Send the marbles into the hole. Each one is a point.\nYour shooter falling in is two, and the turn ends.\nStopping against the hole ends the turn as well.\nFirst to five.",
        .rulesLine: "Knock the marbles over the far chalk.\nIf your shooter crosses it, the turn is burnt.\nIf you score and stay short, you shoot again from there.\nFirst to two hands.",
        .rulesTriangle: "The ring, with ten marbles in a triangle.\nKnock them out.\nShooter inside, turn burnt.\nFirst to two hands.",
        .tagRing: "Six marbles in a chalk circle. Knock them out.",
        .tagHole: "Four around the hole. Every one counts.",
        .tagLine: "Seven in a row. Push them over the line.",
        .tagTriangle: "Ten in a triangle, schoolyard style.",
        .tagDaily: "One match a day, the same on every phone.",
        .level: "Level",
        .stake: "Stake",
        .stakeKeeps: "Stakes one Milk marble. The match winner takes both.",
        .stakeFriendly: "The pouch is not touched.",
        .decade: "Decade",
        .today: "Today",
        .dailyNote: "Rival level. The date picks the mode and the decade.",
        .dailyWonToday: "You already won today's schoolyard.",

        .designMilk: "Milk",
        .designAmber: "Amber",
        .designCatsEye: "Cat's eye",
        .designGalaxy: "Galaxy",
        .designClay: "Clay",
        .designAgate: "Agate",
        .designOnion: "Onion",
        .designSteel: "Steel",
        .designSun: "Sun",
        .designSchoolyard: "Schoolyard",
        .designNight: "Night",
        .designClearGlass: "Clear glass",
        .unlockMilk: "From the start. The marble you stake.",
        .unlockAmber: "From the start. Your shooter.",
        .unlockCatsEye: "Win a hand of The Ring.",
        .unlockGalaxy: "Beat the Schoolyard Champion at The Ring.",
        .unlockClay: "Finish a match in the 60s.",
        .unlockAgate: "Win a match of The Hole.",
        .unlockOnion: "Win a match of The Line.",
        .unlockSteel: "Win a match of The Triangle.",
        .unlockSun: "Win a Schoolyard of the Day.",
        .unlockSchoolyard: "Win the Schoolyard of the Day three days in a row.",
        .unlockNight: "Reach 10 wins.",
        .unlockClearGlass: "Win a match in each of the four modes.",

        .recHands: "Hands played",
        .recWins: "Wins",
        .recLosses: "Losses",
        .recDraws: "Draws",
        .recOut: "Marbles knocked out",
        .recHoles: "Holes",
        .recBurnt: "Burnt flicks",
        .recBestStreak: "Best win streak",
        .recDaily: "Daily schoolyards won",
        .recDayStreak: "Day streak",
        .recKeeps: "Marbles won for keeps",

        .resultWin: "You won the match",
        .resultLose: "The rival won the match",
        .resultDraw: "Match drawn",
        .lastHand: "Last hand",
        .points: "Points",
        .hands: "Hands",
        .pouchUp: "The pouch gained %d.",
        .pouchDown: "The pouch lost %d.",
        .pouchSame: "The pouch stays the same.",
        .pouchFriendly: "Friendly: the pouch is not touched.",
        .newGlass: "New marble",
        .you: "You",
        .yourTurn: "Your turn",
        .rivalTurn: "Rival's turn",
        .sudden: "Sudden hand",
        .suddenHole: "Next hole wins",
        .handYours: "Your hand",
        .handRival: "Rival's hand",
        .handDraw: "Hand drawn",
        .pouch: "Pouch",
        .pouchCount: "%d marbles",
        .close: "Close",
        .privacyPolicy: "Privacy policy",
        .about: "About",
        .inUse: "In use",
        .tapToUse: "Tap to use as your shooter.",
        .game: "Game",
        .shootHint: "Double tap for a medium flick straight ahead.",
        .version: "Version",
        .matchPoint: "Match point",
    ]
}

extension Mode {
    var titleKey: L10n.Key {
        switch self {
        case .ring: return .ring
        case .hole: return .hole
        case .line: return .line
        case .triangle: return .triangle
        }
    }

    var rulesKey: L10n.Key {
        switch self {
        case .ring: return .rulesRing
        case .hole: return .rulesHole
        case .line: return .rulesLine
        case .triangle: return .rulesTriangle
        }
    }

    var tagKey: L10n.Key {
        switch self {
        case .ring: return .tagRing
        case .hole: return .tagHole
        case .line: return .tagLine
        case .triangle: return .tagTriangle
        }
    }
}

extension Level {
    var titleKey: L10n.Key {
        switch self {
        case .kid: return .kid
        case .rival: return .rival
        case .champion: return .champion
        }
    }
}

extension Decade {
    var titleKey: L10n.Key {
        switch self {
        case .sixties: return .decade60
        case .seventies: return .decade70
        case .eighties: return .decade80
        case .nineties: return .decade90
        }
    }
}

extension ShotOutcome {
    var titleKey: L10n.Key {
        switch self {
        case .out: return .out
        case .sunk: return .sunk
        case .burnt: return .burnt
        case .miss: return .miss
        }
    }
}

extension MarbleDesign {
    var titleKey: L10n.Key {
        switch self {
        case .milk: return .designMilk
        case .amber: return .designAmber
        case .catsEye: return .designCatsEye
        case .galaxy: return .designGalaxy
        case .clay: return .designClay
        case .agate: return .designAgate
        case .onion: return .designOnion
        case .steel: return .designSteel
        case .sun: return .designSun
        case .schoolyard: return .designSchoolyard
        case .night: return .designNight
        case .clearGlass: return .designClearGlass
        }
    }
}
