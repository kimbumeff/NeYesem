# NE YESEM? — AI_SPEC.md
## AI Vision + AI Chef Specification v1.0

### 1. AI philosophy
AI is an assistant, not the source of truth.
Deterministic backend validation is required for:
- allergies
- ownership
- inventory writes
- subscription entitlements
- usage limits

AI must not invent missing facts.

### 2. Vision AI responsibilities
Vision AI may:
- identify visible food/products
- read visible labels
- infer a normalized product name
- extract explicit quantity/unit when legible
- identify optional brand metadata
- detect multiple products
- assist duplicate grouping

Vision AI must not:
- invent quantities
- invent package sizes
- claim certainty when the image is unclear
- write directly to inventory

### 3. Vision output contract
The model must return strict structured JSON.

Conceptual schema:
{
  "items": [
    {
      "name": "string",
      "normalizedName": "string",
      "quantity": "number|null",
      "unit": "string|null",
      "brand": "string|null",
      "confidence": "number",
      "evidence": "string|null"
    }
  ]
}

Rules:
- confidence is internal.
- evidence is optional internal debugging metadata.
- quantity must be null if not explicitly readable or reliably determinable.
- unit must be null if unknown.
- normalizedName must use the canonical ingredient vocabulary.
- brand is optional and never required for recipe matching.

### 4. Vision system instruction
Use the following as the conceptual system prompt:

"You are the product recognition component of a food inventory application. Identify only products that are visibly present in the supplied images. Return strict JSON matching the provided schema. Normalize product names to common food names. Extract quantity and unit only when explicitly visible or reliably readable. Never invent a quantity, package size, or brand. If information is uncertain, return null. Do not treat decorative text, logos, or unrelated objects as products. If the same product appears across multiple images, report it in a way that allows the backend to merge duplicates safely."

### 5. Multi-image scanning
A scan session may contain multiple images.
The backend should:
- analyze all images
- combine candidates
- run duplicate resolution
- preserve package-level distinctions where needed

### 6. Normalization pipeline
Vision output:
"2L Pınar Süt"
becomes:
- normalizedName: süt
- displayName: Süt
- quantity: 2
- unit: litre
- brand: Pınar

"Yoğurt"
becomes:
- normalizedName: yoğurt
- displayName: Yoğurt
- quantity: null
- unit: null

Never turn "Yoğurt" into "5 kg" without visible evidence.

### 7. Duplicate resolution
Backend merges only when:
- normalized product identity matches
- no contradictory package details exist

If two packages are visible:
- preserve package count if useful
- otherwise aggregate only when semantically safe

### 8. User review
All scan results must be shown before inventory insertion.
User can:
- edit name
- edit quantity
- edit unit
- remove item
- confirm all

Only confirmed data enters Inventory.

### 9. AI Chef responsibilities
AI Chef can:
- create personalized recipes
- suggest variations
- adapt serving size
- respect time constraints
- use available ingredients
- suggest missing ingredients
- explain substitutions when explicitly allowed
- produce cooking steps

AI Chef must not:
- override allergy rules
- claim medical safety
- invent that an ingredient exists in inventory
- silently use unavailable ingredients
- create unsafe food handling instructions
- represent generated recipes as human/editor-reviewed recipes

### 10. AI Chef context
Send only necessary context:
- user request
- inventory snapshot
- household inventory if relevant
- dietary preferences
- allergies
- disliked ingredients
- serving count
- time constraint
- relevant recipe context if needed

Do not send unnecessary personal data.

### 11. AI Chef output schema
Conceptual:
{
  "title": "string",
  "description": "string",
  "servings": "number",
  "cookingTimeMinutes": "number",
  "difficulty": "easy|medium|hard",
  "ingredients": [
    {
      "name": "string",
      "normalizedName": "string",
      "quantity": "number|null",
      "unit": "string|null",
      "source": "inventory|missing|pantry_assumption"
    }
  ],
  "steps": [
    {
      "order": "number",
      "instruction": "string",
      "timerSeconds": "number|null"
    }
  ],
  "missingIngredients": ["string"],
  "warnings": ["string"]
}

Avoid pantry assumptions unless the product policy explicitly allows them. If common pantry staples are assumed, label them clearly.

### 12. AI Chef system instruction
Conceptual system prompt:

"You are the AI Chef for Ne Yesem?, a food planning assistant. Create practical recipes using the user's available ingredients and constraints. Respect the supplied allergy list and disliked ingredients. Never claim that an ingredient is available unless it appears in the provided inventory. Return only structured JSON matching the schema. Do not invent quantities for inventory items. You may propose missing ingredients, but mark them as missing. Keep instructions practical and concise. Do not provide medical claims. If an allergy conflict is detected, refuse the recipe and return a structured safety warning."

### 13. Allergy safety
Allergy checking is deterministic.
Pipeline:
1. Normalize recipe ingredients.
2. Expand known allergen mappings.
3. Compare with user's allergy profile.
4. Reject or flag unsafe recipes before display.

The AI's statement that a recipe is safe is never sufficient.

### 14. Food safety
AI-generated instructions should avoid:
- unsafe raw poultry handling
- unsafe egg handling where relevant
- dangerous temperatures
- misleading preservation claims

Use curated food-safety guidance where precise temperatures/times are required.

### 15. Moderation
User prompts and generated content should pass appropriate moderation/safety checks.
Do not expose internal moderation reasons unnecessarily.

### 16. Conversation memory
Do not send infinite history.
Use:
- recent relevant messages
- compact conversation summary
- current inventory snapshot
- current preferences

Persist conversation history only as needed and allow deletion.

### 17. Model abstraction
The backend selects models through configuration.
Separate:
- vision model
- chef model
- moderation model

Do not hard-code model identifiers in SwiftUI.

### 18. Cost controls
- image compression
- one scan session for multiple photos
- structured outputs
- compact context
- history summarization
- server-side quotas
- retry limits
- timeouts
- exponential backoff where appropriate

### 19. Failure behavior
Vision failure:
"Fotoğrafları tam okuyamadık. Daha aydınlık veya daha yakın bir fotoğraf deneyebilirsin."

Partial vision success:
"Bazı ürünleri bulduk. Eklemek istediklerini kontrol et."

AI Chef failure:
"Şu anda sana özel tarif oluşturamıyoruz. Lütfen biraz sonra tekrar dene."

Never expose raw API errors to users.

### 20. AI-generated content labeling
Every generated recipe stores:
- isAiGenerated=true
- model/provider metadata server-side
- generation timestamp

The UI displays:
"AI tarafından oluşturuldu"

### 21. Evaluation
Build an internal test set containing:
- clear pantry photos
- crowded fridge photos
- multiple packages
- blurry photos
- brand-heavy packaging
- Turkish labels
- quantity labels
- duplicate products
- partially occluded products

Measure:
- product detection precision
- false positives
- quantity accuracy
- duplicate merge accuracy
- user correction rate
- scan completion rate

For AI Chef:
- allergy violation rate must be effectively zero in tested flows
- ingredient hallucination rate
- missing ingredient accuracy
- user satisfaction
