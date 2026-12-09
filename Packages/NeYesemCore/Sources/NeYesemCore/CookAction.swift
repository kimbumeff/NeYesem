import Foundation

/// What the hands are doing in a cooking step. Cooking mode draws one looping picture per action
/// (docs/design/screens/cooking-step-visuals.md); `still` shows the subject photo without motion.
public enum CookAction: String, CaseIterable, Codable, Hashable, Sendable {
    case chop, grate, peel, saute, simmer, boil, oven, stir, whisk, add, season, drain, flip, rest,
         dough, melt, char, plate, still
}

/// The picture for one step: the action plus the recipe ingredients the step talks about, in the
/// order they appear (the view uses the first one that has artwork).
public struct StepVisual: Hashable, Sendable {
    public let action: CookAction
    public let subjects: [String]

    public init(action: CookAction, subjects: [String]) {
        self.action = action
        self.subjects = subjects
    }
}

/// Reads a Turkish recipe step and finds its main action and subject. Pure and deterministic.
///
/// Turkish is verb-final, so the step's action is the last imperative of its first sentence that
/// names one ("Soğanı ekleyip pembeleşene kadar kavur" → saute). Converbs (`-ıp`, `-arak`) count
/// only when the sentence has no imperative. Compound verbs read the noun before `et`/`yap`
/// ("servis et" → plate), and `-maya/-meye` + `koy/bırak/başla/devam` reads the infinitive
/// ("haşlamaya koy" → boil). Context refines a few verbs (`fırın` + pişir → oven).
public enum StepVisualParser {

    // MARK: Vocabulary (folded: Turkish lowercase, ç→c ğ→g ı→i ö→o ş→s ü→u)

    static let stems: [String: CookAction] = {
        let table: [CookAction: [String]] = [
            .chop: ["dogra", "kes", "kiy", "bol", "dilimle", "ayikla", "parcala", "ufala"],
            .grate: ["rendele"],
            .peel: ["soy"],
            .saute: ["kavur", "sotele", "kizart", "cizirdat", "muhurle"],
            .simmer: ["pisir", "demle", "bugula"],
            .boil: ["kaynat", "hasla", "kayna"],
            .oven: ["firinla"],
            .stir: ["karistir", "harmanla"],
            .whisk: ["cirp"],
            .add: ["ekle", "dok", "koy", "aktar", "kir", "dagit", "doldur"],
            .season: ["serp", "gezdir", "tatlandir", "tuzla"],
            .drain: ["suz", "suzdur"],
            .flip: ["cevir"],
            .rest: ["dinlendir", "beklet", "demlen", "sogut", "mayalandir", "bekle"],
            .dough: ["yogur", "ac", "yay", "sekillendir", "sar", "yuvarla"],
            .melt: ["erit"],
            .char: ["kozle", "koz"],
            .plate: ["diz", "paylastir", "yerlestir", "sun"]
        ]
        var map: [String: CookAction] = [:]
        for (action, words) in table {
            for word in words { map[word] = action }
        }
        return map
    }()

    /// "<noun> et/yap" compound verbs.
    static let compounds: [String: CookAction] = [
        "servis": .plate, "ilave": .add, "marine": .rest, "kofteler": .dough, "kofte": .dough, "testi": .rest
    ]
    static let compoundHeads: Set<String> = ["et", "edip", "ederek", "yap"]

    static let imperativeEndings: Set<String> = ["", "in", "un", "yin", "yun"]
    static let converbEndings: Set<String> = ["ip", "up", "yip", "yup", "arak", "erek", "yarak", "yerek"]

    /// "-maya/-meye" + one of these: the infinitive carries the action ("demlenmeye bırak").
    static let infinitiveEndings = ["maya", "meye"]
    static let infinitiveHeads: Set<String> = ["koy", "birak", "al", "basla", "devam"]
    /// Stems that only show up before `-maya/-meye` (passive or intransitive forms).
    static let infinitiveStems: [String: CookAction] = [
        "pis": .simmer, "kayna": .boil, "hasla": .boil, "demlen": .rest, "mayalan": .rest,
        "dinlen": .rest, "soguma": .rest, "sogu": .rest, "isin": .saute, "kizar": .saute, "eri": .melt
    ]

    /// "al" means "put into" only after a dative ("tencereye al"), never "ocaktan al".
    static let takeVerbs: Set<String> = ["al", "alip", "alin"]
    static let takeExclusions: Set<String> = ["ocaga", "kenara"]
    /// Where "al" puts things decides the picture: a plate, or a strainer / paper towel to drain.
    static let takeTargets: [(prefix: String, action: CookAction)] = [
        ("tabag", .plate), ("tabak", .plate), ("suzgec", .drain), ("havlu", .drain)
    ]

    /// "Çevir" is a real turn-over only for flat things or with "ters"; "ekleyip 2 dakika çevir"
    /// means keep it moving in the pan.
    static let flipObjects = [
        "ters", "kofte", "balik", "krep", "dilim", "bazlama", "gozleme", "pankek", "omlet", "bonfile",
        "biftek", "fileto", "pirzola", "hamsi", "sucuk", "hellim", "kaygana", "mucver", "spatula", "yuz", "tost"
    ]

    static let softenedFinal: [Character: Character] = ["k": "g", "p": "b", "t": "d"]

    // MARK: API

    /// The picture for every step of `recipe`, in step order.
    public static func visuals(for recipe: Recipe) -> [StepVisual] {
        let names = recipe.ingredients.map(\.name)
        return recipe.steps.map { visual(for: $0.instruction, ingredientNames: names) }
    }

    public static func visual(for step: String, ingredientNames: [String]) -> StepVisual {
        let firstSentence = sentences(step).first ?? step
        let inFirst = subjects(in: firstSentence, ingredientNames: ingredientNames)
        let mentioned = inFirst.isEmpty ? self.subjects(in: step, ingredientNames: ingredientNames) : inFirst
        let stepAction = action(for: step)
        return StepVisual(action: stepAction, subjects: prioritized(mentioned, for: stepAction))
    }

    /// Oil, water, salt and pepper are rarely what a step is about ("yağı ısıt, mantarları sotele"
    /// shows mushrooms); they move behind the real subject unless seasoning or melting is the action.
    static func prioritized(_ subjects: [String], for action: CookAction) -> [String] {
        guard action != .season, action != .melt else { return subjects }
        let isBasic: (String) -> Bool = { basics.contains(words($0).joined(separator: " ")) }
        return subjects.filter { !isBasic($0) } + subjects.filter(isBasic)
    }

    static let basics: Set<String> = ["su", "tuz", "karabiber", "sivi yag", "zeytinyagi", "tereyagi", "yag"]

    /// The step's main action; the first sentence that names one wins. `.still` when none does.
    public static func action(for step: String) -> CookAction {
        for sentence in sentences(step) {
            if let action = action(inSentence: sentence) { return action }
        }
        return .still
    }

    /// Recipe ingredient names mentioned in `text`, ordered by where they first appear.
    /// Matches inflected forms ("soğanı", "domatesleri", "ekmeği") and the head word of
    /// multi-word names ("kırmızı mercimek" ← "mercimeği"); "su bardağı" is a measure, not water.
    public static func subjects(in text: String, ingredientNames: [String]) -> [String] {
        let words = self.words(text)
        var hits: [(position: Int, name: String)] = []
        for name in ingredientNames {
            let nameWords = self.words(name)
            guard !nameWords.isEmpty else { continue }
            if let position = firstMatch(of: nameWords, in: words) {
                hits.append((position, name))
            }
        }
        return hits.sorted { $0.position < $1.position }.map(\.name)
    }

    // MARK: Action

    static func action(inSentence sentence: String) -> CookAction? {
        let words = self.words(sentence)
        var finite: (action: CookAction, stem: String?)?
        var converb: (action: CookAction, stem: String?)?

        for (index, word) in words.enumerated() {
            let previous = index > 0 ? words[index - 1] : nil

            if compoundHeads.contains(word), let previous, let action = compounds[previous] {
                finite = (action, nil)
                continue
            }
            if infinitiveHeads.contains(word), let previous,
               let action = infinitiveAction(previous) {
                finite = (action, nil)
                continue
            }
            if takeVerbs.contains(word), let previous,
               previous.hasSuffix("e") || previous.hasSuffix("a"), !takeExclusions.contains(previous) {
                let target = takeTargets.first { previous.hasPrefix($0.prefix) }?.action ?? .add
                if word == "alip" { converb = (target, nil) } else { finite = (target, nil) }
                continue
            }
            if word == "isit" {
                let ovenFirst = words[..<index].contains { $0.hasPrefix("firin") }
                finite = (ovenFirst ? .oven : .saute, nil)
                continue
            }
            if let match = classify(word) {
                if match.isFinite {
                    finite = (match.action, match.stem)
                } else {
                    converb = (match.action, match.stem)
                }
            }
        }
        if let finite { return refine(finite.action, stem: finite.stem, words: words) }
        if let converb { return refine(converb.action, stem: converb.stem, words: words) }
        return nil
    }

    static func infinitiveAction(_ word: String) -> CookAction? {
        for ending in infinitiveEndings where word.hasSuffix(ending) {
            let stem = String(word.dropLast(ending.count))
            if let action = infinitiveStems[stem] ?? classify(stem)?.action { return action }
        }
        return nil
    }

    static func classify(_ word: String) -> (action: CookAction, isFinite: Bool, stem: String)? {
        for (stem, action) in stems where word.hasPrefix(stem) {
            let rest = String(word.dropFirst(stem.count))
            if imperativeEndings.contains(rest) { return (action, true, stem) }
            if converbEndings.contains(rest) { return (action, false, stem) }
        }
        return nil
    }

    static func refine(_ action: CookAction, stem: String?, words: [String]) -> CookAction {
        func mentions(_ prefixes: String...) -> Bool {
            words.contains { word in prefixes.contains { word.hasPrefix($0) } }
        }
        if action == .simmer, mentions("firin") { return .oven }
        if action == .flip, stem == "cevir", !words.contains(where: { word in flipObjects.contains { word.hasPrefix($0) } }) {
            return .saute
        }
        if action == .dough, stem == "ac" || stem == "yay",
           !mentions("hamur", "yufka", "beze", "harc", "kofte") {
            return .plate
        }
        return action
    }

    // MARK: Subject

    /// Index of the first word where `nameWords` match, allowing inflection on the last word.
    static func firstMatch(of nameWords: [String], in words: [String]) -> Int? {
        var forms: [[String]] = [nameWords]
        if nameWords.count > 1, let head = nameWords.last { forms.append([head]) }
        // Short names ("un", "su") take only short endings so "un" does not match "unutma".
        let maxSuffix = nameWords.joined(separator: " ").count <= 3 ? 2 : 6
        for form in forms {
            if let index = match(form, in: words, maxSuffix: maxSuffix) { return index }
        }
        return nil
    }

    static func match(_ form: [String], in words: [String], maxSuffix: Int) -> Int? {
        guard let last = form.last, words.count >= form.count else { return nil }
        var stems = [last]
        if let final = last.last, let soft = softenedFinal[final] {
            stems.append(String(last.dropLast()) + String(soft))
        }
        for start in 0...(words.count - form.count) {
            let leading = form.dropLast()
            guard Array(words[start..<(start + leading.count)]) == Array(leading) else { continue }
            let word = words[start + leading.count]
            for stem in stems where word.hasPrefix(stem) && word.count - stem.count <= maxSuffix {
                if last == "su", start + 1 < words.count, words[start + 1].hasPrefix("bardag") { continue }
                return start
            }
        }
        return nil
    }

    // MARK: Text

    /// Sentences split after `.`, `!` or `?` followed by whitespace ("3,5" and "180°C." stay whole).
    static func sentences(_ text: String) -> [String] {
        var result: [String] = []
        var current = ""
        var previous: Character?
        for character in text.trimmingCharacters(in: .whitespacesAndNewlines) {
            if character.isWhitespace, let previous, ".!?".contains(previous) {
                if !current.isEmpty { result.append(current) }
                current = ""
            } else {
                current.append(character)
            }
            previous = character
        }
        if !current.isEmpty { result.append(current) }
        return result
    }

    /// Folded ASCII words (a–z runs).
    static func words(_ text: String) -> [String] {
        TextSearch.fold(text)
            .split { !asciiLetters.contains($0) }
            .map(String.init)
    }

    static let asciiLetters: ClosedRange<Character> = "a"..."z"
}
