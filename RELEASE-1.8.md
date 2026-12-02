# Olympus 1.8 — Personal Recipes

## How to use
Nutrition → My recipes → Add or import recipe. Enter a recipe manually, paste text, choose a text/PDF file from Files, or choose a recipe photo from Photos. The optional on-device Apple Intelligence organizer extracts fields from source text; review all names, ingredients, quantities, directions and serving counts before saving. Text-only PDFs are supported; scanned PDFs need a page photo. The app stores extracted text, not the original image or PDF. Without Apple Intelligence, copy the imported text into the editor manually.

Enter optional whole-batch calories and protein from a trusted calculator or labels. Olympus divides by the number of servings and supports fractional portions. Unknown nutrition is not zero. A recipe can be saved without nutrition, but cannot be logged until both totals are supplied. A planned recipe also requires ingredients. Automatic ingredient-to-nutrient calculation, website import, automatic selection of user recipes by AI, and carbohydrate/fat/micronutrient calculation are not implemented in this release.

Choose a saved recipe, select a meal slot and add it to the selected date. Personal recipes override that slot, remain in the slot when regenerating the built-in meal plan and appear in daily nutrition and grocery lists. Review the resulting plan totals and dietary compatibility yourself; personal recipes are explicitly selected rather than automatically vetted for allergy safety. The grocery list preserves batch quantities and labels the fraction per serving, rather than parsing and scaling arbitrary units. Alternatively, log a serving as extra food. Do not use both logging pathways for the same serving.

Recipes can be edited or deleted from the personal library. Planned meals are independent snapshots; editing or deleting a recipe does not rewrite existing meal logs. A logged meal cannot be replaced until it is unlogged. Backups include recipes and snapshots. All earlier app features remain in the source tree.

## Validation
159 portable checks passed (145 existing + 14 new). Swift parser and property-list validation passed. The iOS UI, PDF/photo import, Apple Intelligence extraction and other Apple-specific integrations still need Xcode compilation and physical-device testing. No IPA, App Store publication or device testing has been completed.

```sh
swiftc Olympus/Models.swift Olympus/Plan.swift Olympus/Personalization.swift Olympus/Evidence.swift Olympus/Experience.swift Olympus/ReleaseLogic.swift Olympus/PersonalRecipes.swift Tests/main.swift -o /tmp/olympus-tests
/tmp/olympus-tests
swiftc -frontend -parse Olympus/*.swift
```

Open the existing Xcode project for the phone-only app; see RELEASE-1.7.md for the XcodeGen configuration for companion Watch and Live Activity targets.
