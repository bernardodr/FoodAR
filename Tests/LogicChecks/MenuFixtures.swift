import Foundation

// Fixture builders for the Dish / MenuRepository checks (worker C's types).
// Uses the frozen memberwise initializer order from FoodAR/Models/Dish.swift.

func makeDish(id: String = "fixture-dish",
              name: String = "Fixture Dish",
              originalName: String? = nil,
              category: String = "Mains",
              description: String = "A dish used only by the logic checks.",
              priceMinorUnits: Int = 1250,
              modelFile: String = "fixture-dish.usdz",
              thumbnailAsset: String? = nil,
              targetWidthMeters: Double = 0.30,
              scaleIsVerified: Bool = false,
              yawDegrees: Double = 0,
              ingredients: [String]? = nil,
              allergens: [String]? = nil) -> Dish {
    Dish(id: id,
         name: name,
         originalName: originalName,
         category: category,
         description: description,
         priceMinorUnits: priceMinorUnits,
         modelFile: modelFile,
         thumbnailAsset: thumbnailAsset,
         targetWidthMeters: targetWidthMeters,
         scaleIsVerified: scaleIsVerified,
         yawDegrees: yawDegrees,
         ingredients: ingredients,
         allergens: allergens)
}

func makeMenu(dishes: [Dish], currencyCode: String = "GBP") -> RestaurantMenu {
    RestaurantMenu(id: "demo-restaurant", name: "Fixture Restaurant", currencyCode: currencyCode, dishes: dishes)
}

/// Two valid, distinct dishes. Baseline for the negative validation checks.
func validFixtureDishes() -> [Dish] {
    [
        makeDish(id: "first", name: "First Dish", modelFile: "first.usdz", targetWidthMeters: 0.30),
        makeDish(id: "second", name: "Second Dish", modelFile: "second.usdz", targetWidthMeters: 0.16),
    ]
}

/// JSON menu covering explicit null, absent and empty-array optionals.
let optionalsFixtureJSON = """
{
  "id": "demo-restaurant",
  "name": "Fixture Restaurant",
  "currencyCode": "GBP",
  "dishes": [
    {
      "id": "explicit-null",
      "name": "Explicit Null",
      "originalName": null,
      "category": "Mains",
      "description": "Allergens explicitly null.",
      "priceMinorUnits": 1250,
      "modelFile": "explicit-null.usdz",
      "thumbnailAsset": null,
      "targetWidthMeters": 0.3,
      "scaleIsVerified": false,
      "yawDegrees": 0,
      "ingredients": null,
      "allergens": null
    },
    {
      "id": "absent",
      "name": "Absent Keys",
      "category": "Mains",
      "description": "Optional keys omitted entirely.",
      "priceMinorUnits": 900,
      "modelFile": "absent.usdz",
      "targetWidthMeters": 0.2,
      "scaleIsVerified": false,
      "yawDegrees": 0
    },
    {
      "id": "empty-array",
      "name": "Empty Array",
      "category": "Desserts",
      "description": "Restaurant explicitly listed no allergens.",
      "priceMinorUnits": 650,
      "modelFile": "empty-array.usdz",
      "targetWidthMeters": 0.16,
      "scaleIsVerified": false,
      "yawDegrees": 0,
      "ingredients": ["sponge"],
      "allergens": []
    }
  ]
}
"""
