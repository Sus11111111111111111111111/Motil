import Foundation

enum FoodGroup: String, Codable, CaseIterable, Identifiable {
    case vegetables, fruit, grains, legumes, nutsSeeds, protein, dairy, drinks, treats, custom
    var id: String { rawValue }
    var title: String {
        switch self {
        case .vegetables: return tr("Vegetables")
        case .fruit: return tr("Fruit")
        case .grains: return tr("Grains")
        case .legumes: return tr("Beans and lentils")
        case .nutsSeeds: return tr("Nuts and seeds")
        case .protein: return tr("Meat, fish, eggs")
        case .dairy: return tr("Dairy")
        case .drinks: return tr("Drinks")
        case .treats: return tr("Snacks and extras")
        case .custom: return tr("My foods")
        }
    }
}

enum FoodTrait: String, Codable, CaseIterable, Identifiable {
    case lactose, gluten, fodmap, caffeine, alcohol, spicy, fatty, sweetener
    var id: String { rawValue }
    var title: String {
        switch self {
        case .lactose: return tr("Contains lactose")
        case .gluten: return tr("Contains gluten")
        case .fodmap: return tr("High FODMAP")
        case .caffeine: return tr("Caffeine")
        case .alcohol: return tr("Alcohol")
        case .spicy: return tr("Spicy")
        case .fatty: return tr("High fat")
        case .sweetener: return tr("Sugar alcohols")
        }
    }
}

struct Food: Codable, Identifiable, Equatable {
    var id: String
    var name: String
    var serving: String
    var group: FoodGroup
    /// Grams of fiber per serving. Rounded, typical values.
    var fiber: Double
    /// Pull on stool form, in Bristol steps per serving: negative firms, positive loosens.
    var pull: Double = 0
    var color: StoolColor?
    var residue: Residue?
    var traits: [FoodTrait] = []
}

enum FoodLibrary {
    private static let index = PerLanguage { Dictionary(uniqueKeysWithValues: all.map { ($0.id, $0) }) }
    static var byID: [String: Food] { index.value }

    private static let shown = PerLanguage { english.map { item in
        var item = item
        item.name = tr(key: item.name)
        item.serving = tr(key: item.serving)
        return item
    } }
    static var all: [Food] { shown.value }
    private static let english: [Food] = [
        // Vegetables
        f("corn", "Sweet corn", "1 cup", .vegetables, 4, residue: .corn),
        f("salad", "Leafy salad", "2 cups", .vegetables, 2, 0.1, .green, .leafyGreens),
        f("spinach", "Spinach, cooked", "½ cup", .vegetables, 2, 0.1, .green, .leafyGreens),
        f("kale", "Kale, cooked", "1 cup", .vegetables, 4.5, 0.1, .green, .leafyGreens),
        f("broccoli", "Broccoli", "1 cup", .vegetables, 5, 0.1),
        f("cauliflower", "Cauliflower", "1 cup", .vegetables, 2, 0.1, traits: [.fodmap]),
        f("sprouts", "Brussels sprouts", "1 cup", .vegetables, 4, 0.1),
        f("peas", "Green peas", "1 cup", .vegetables, 9, 0.2),
        f("carrot", "Carrot, raw", "1 medium", .vegetables, 1.5, 0, .orange, .carrot),
        f("sweetpotato", "Sweet potato", "1 medium", .vegetables, 4, 0.1, .orange),
        f("potato", "Potato with skin", "1 medium", .vegetables, 4),
        f("tomato", "Tomato", "1 medium", .vegetables, 1.5, 0, nil, .tomatoSkin),
        f("tomatosoup", "Tomato soup or juice", "1 cup", .vegetables, 1.5, 0, .red),
        f("pepper", "Bell pepper", "1 medium", .vegetables, 2.5, 0, nil, .pepperSkin),
        f("beet", "Beetroot", "½ cup", .vegetables, 1.7, 0.1, .red),
        f("mushroom", "Mushrooms", "1 cup", .vegetables, 1, 0, nil, .mushrooms, [.fodmap]),
        f("onion", "Onion or garlic", "½ cup", .vegetables, 1.5, 0.1, traits: [.fodmap]),
        // Fruit
        f("prunes", "Prunes", "5 prunes", .fruit, 3.4, 0.6, traits: [.fodmap]),
        f("kiwi", "Kiwifruit", "2 fruits", .fruit, 4, 0.5, nil, .berrySeeds),
        f("raspberry", "Raspberries", "1 cup", .fruit, 8, 0.2, nil, .berrySeeds),
        f("strawberry", "Strawberries", "1 cup", .fruit, 3, 0.1, nil, .berrySeeds),
        f("blueberry", "Blueberries", "1 cup", .fruit, 3.5, 0.1, .darkBrown, .fruitSkin),
        f("pear", "Pear", "1 medium", .fruit, 5.5, 0.3, nil, .fruitSkin, [.fodmap]),
        f("apple", "Apple with skin", "1 medium", .fruit, 4.5, 0.1, nil, .fruitSkin, [.fodmap]),
        f("orange", "Orange", "1 medium", .fruit, 3, 0.1),
        f("banana", "Banana", "1 medium", .fruit, 3),
        f("grapes", "Grapes", "1 cup", .fruit, 1.4, 0.1, nil, .fruitSkin),
        f("watermelon", "Watermelon", "1 cup", .fruit, 0.6, 0.1, traits: [.fodmap]),
        f("dates", "Dates", "2 large", .fruit, 3.2, 0.2, nil, .fruitSkin),
        f("figs", "Dried figs", "3 figs", .fruit, 2.5, 0.3, nil, .berrySeeds, [.fodmap]),
        f("avocado", "Avocado", "½ fruit", .fruit, 6.7, 0.2),
        // Grains
        f("oats", "Oatmeal", "1 cup cooked", .grains, 4, 0),
        f("bran", "Bran flakes", "¾ cup", .grains, 5.5, 0.3, nil, .grains, [.gluten]),
        f("wholebread", "Whole-wheat bread", "1 slice", .grains, 2, 0.1, nil, .grains, [.gluten]),
        f("whitebread", "White bread", "1 slice", .grains, 0.8, -0.1, traits: [.gluten]),
        f("wholepasta", "Whole-wheat pasta", "1 cup", .grains, 6, 0.1, traits: [.gluten]),
        f("pasta", "White pasta", "1 cup", .grains, 2.5, -0.1, traits: [.gluten]),
        f("brownrice", "Brown rice", "1 cup", .grains, 3.5, 0, nil, .grains),
        f("whiterice", "White rice", "1 cup", .grains, 0.6, -0.2),
        f("quinoa", "Quinoa", "1 cup", .grains, 5, 0.1, nil, .grains),
        // Legumes
        f("lentils", "Lentils", "1 cup", .legumes, 15.5, 0.3, nil, .beans, [.fodmap]),
        f("blackbeans", "Black beans", "1 cup", .legumes, 15, 0.3, .darkBrown, .beans, [.fodmap]),
        f("chickpeas", "Chickpeas", "1 cup", .legumes, 12.5, 0.3, nil, .beans, [.fodmap]),
        f("bakedbeans", "Baked beans", "1 cup", .legumes, 10, 0.3, nil, .beans, [.fodmap]),
        f("fava", "Fava beans", "1 cup", .legumes, 9, 0.3, nil, .beans, [.fodmap]),
        f("hummus", "Hummus", "¼ cup", .legumes, 3.5, 0.1, traits: [.fodmap]),
        // Nuts and seeds
        f("popcorn", "Popcorn", "3 cups", .nutsSeeds, 3.5, 0.1, nil, .popcorn),
        f("almonds", "Almonds", "1 oz", .nutsSeeds, 3.5, 0, nil, .nuts),
        f("peanuts", "Peanuts", "1 oz", .nutsSeeds, 2.4, 0, nil, .nuts),
        f("walnuts", "Walnuts", "1 oz", .nutsSeeds, 1.9, 0, nil, .nuts),
        f("pistachios", "Pistachios", "1 oz", .nutsSeeds, 3, 0, nil, .nuts, [.fodmap]),
        f("cashews", "Cashews", "1 oz", .nutsSeeds, 1, 0, nil, .nuts, [.fodmap]),
        f("sunflower", "Sunflower seeds", "¼ cup", .nutsSeeds, 3, 0, nil, .seeds),
        f("chia", "Chia seeds", "1 oz", .nutsSeeds, 9.8, 0.2, nil, .seeds),
        f("flax", "Flaxseed, ground", "1 tbsp", .nutsSeeds, 2, 0.2, nil, .seeds),
        f("sesame", "Sesame seeds", "1 tbsp", .nutsSeeds, 1, 0, nil, .seeds),
        // Protein
        f("chicken", "Chicken", "1 portion", .protein, 0),
        f("beef", "Red meat", "1 portion", .protein, 0, -0.1),
        f("fish", "Fish", "1 portion", .protein, 0),
        f("eggs", "Eggs", "2 eggs", .protein, 0),
        // Dairy
        f("milk", "Milk", "1 cup", .dairy, 0, 0, traits: [.lactose]),
        f("yogurt", "Yogurt", "1 cup", .dairy, 0, 0, traits: [.lactose]),
        f("cheese", "Hard cheese", "1 oz", .dairy, 0, -0.2, traits: [.fatty]),
        f("icecream", "Ice cream", "1 cup", .dairy, 1, 0, traits: [.lactose, .fatty]),
        // Drinks
        f("coffee", "Coffee", "1 cup", .drinks, 0, 0, traits: [.caffeine]),
        f("tea", "Black or green tea", "1 cup", .drinks, 0),
        f("energy", "Energy drink", "1 can", .drinks, 0, 0, traits: [.caffeine]),
        f("alcohol", "Alcohol", "1 drink", .drinks, 0, 0, traits: [.alcohol]),
        f("cranberry", "Cranberry or red juice", "1 cup", .drinks, 0, 0, .red),
        // Treats
        f("fried", "Fried or fast food", "1 meal", .treats, 3, 0, traits: [.fatty, .gluten]),
        f("pizza", "Pizza", "2 slices", .treats, 3, -0.1, traits: [.lactose, .gluten, .fatty]),
        f("spicy", "Spicy dish", "1 meal", .treats, 2, 0, traits: [.spicy]),
        f("chocolate", "Chocolate", "1 oz", .treats, 2, 0, traits: [.fatty]),
        f("sugarfree", "Sugar-free candy or gum", "5 pieces", .treats, 0, 0, traits: [.sweetener]),
        f("licorice", "Black licorice", "1 serving", .treats, 0, 0, .black),
        f("redcolor", "Red-colored candy or gelatin", "1 serving", .treats, 0, 0, .red),
        f("greencolor", "Green or blue frosting", "1 serving", .treats, 0, 0, .green),
    ]

    private static func f(_ id: String, _ name: String, _ serving: String, _ group: FoodGroup, _ fiber: Double,
                          _ pull: Double = 0, _ color: StoolColor? = nil, _ residue: Residue? = nil,
                          _ traits: [FoodTrait] = []) -> Food {
        Food(id: id, name: name, serving: serving, group: group, fiber: fiber, pull: pull,
             color: color, residue: residue, traits: traits)
    }
    private static func f(_ id: String, _ name: String, _ serving: String, _ group: FoodGroup, _ fiber: Double,
                          _ pull: Double = 0, traits: [FoodTrait]) -> Food {
        f(id, name, serving, group, fiber, pull, nil, nil, traits)
    }
    private static func f(_ id: String, _ name: String, _ serving: String, _ group: FoodGroup, _ fiber: Double,
                          residue: Residue) -> Food {
        f(id, name, serving, group, fiber, 0, nil, residue, [])
    }
}
