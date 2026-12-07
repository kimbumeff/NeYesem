# NE YESEM? — TECHNICAL_SPEC.md
## Master Technical Specification v1.0

### 1. Platform
- iOS-first application.
- SwiftUI.
- Feature-based modular architecture with MVVM.
- Backend: Firebase.
- Authentication: Firebase Authentication.
- Database: Cloud Firestore.
- File storage: Firebase Storage.
- Server logic: Firebase Cloud Functions.
- Push: APNs via Firebase messaging infrastructure.
- Analytics/crash reporting: Firebase Analytics + Crashlytics.
- Subscriptions: StoreKit 2.
- AI access: server-side only; API keys never embedded in iOS.

### 2. Core architecture
The application is split into:
- App
- Core
  - Networking
  - Authentication
  - DesignSystem
  - Analytics
  - Persistence
  - FeatureFlags
- Features
  - Home
  - Recipes
  - Inventory
  - Scan
  - Shopping
  - Household
  - AIChef
  - Profile
  - Subscription
- Models

Use protocols/interfaces around Firebase and AI services so implementations can be replaced or mocked in tests.

### 3. Navigation
Bottom navigation:
1. Home
2. Recipes
3. Add (+)
4. Inventory
5. Shopping

The + action opens:
- Scan with camera
- Select multiple photos
- Add manually
- Add from shopping list

### 4. Authentication
Required account:
- Sign in with Apple
- Google
- Email/password or email-link flow

User data must survive device changes.
Persist authentication state securely.
Do not block the app with an unnecessarily long onboarding.
After authentication, show a short invitation to populate Inventory:
- Scan
- Add manually
- Skip

### 5. Firestore data model
Primary collections:
- users/{userId}
- user_preferences/{userId}
- households/{householdId}
- household_members/{membershipId}
- inventory_items/{itemId}
- recipes/{recipeId}
- recipe_ingredients/{ingredientId}
- shopping_lists/{listId}
- shopping_items/{itemId}
- favorites/{favoriteId}
- scan_sessions/{scanId}
- ai_conversations/{conversationId}
- ai_messages/{messageId}
- ai_generations/{generationId}
- subscriptions/{userId}

Recommended inventory fields:
- id
- normalizedName
- displayName
- quantity
- unit
- category
- brand (optional metadata)
- source: manual | photo_scan | shopping_list
- ownerType: user | household
- ownerId
- createdBy
- createdAt
- updatedAt

Never require brand for recipe matching.

### 6. Personal vs household inventory
Personal inventory:
- ownerType=user
- ownerId=userId

Shared household inventory:
- ownerType=household
- ownerId=householdId

A user leaving a household must not lose personal inventory.

Household roles initially:
- owner
- member

Use Firestore real-time listeners for shared inventory and shopping list synchronization.

### 7. Scan Session
Never write AI scan results directly into inventory.

Flow:
1. Create scan session.
2. Upload images to Firebase Storage.
3. Set status=processing.
4. Backend invokes Vision service.
5. Receive structured JSON.
6. Normalize products.
7. Merge duplicates.
8. Validate fields.
9. Store reviewable results.
10. User edits/deletes.
11. User confirms.
12. Only confirmed items become inventory items.

Statuses:
- uploading
- processing
- review_required
- confirmed
- cancelled
- failed

### 8. Image handling
On-device:
- Resize where appropriate.
- Compress while preserving legibility.
- Strip unnecessary metadata where practical.
- Support multiple images per scan session.

The system must tolerate:
- Refrigerator photos
- Pantry/cabinet photos
- Countertop photos
- Grocery bags
- Market/pazar purchases

### 9. Inventory normalization
Use a canonical ingredient/product vocabulary.

Examples:
- "2L süt" -> normalizedName=süt, quantity=2, unit=litre
- "2000 ml süt" -> normalizedName=süt, quantity=2, unit=litre
- "Pınar 2L süt" -> displayName=Süt, quantity=2, unit=litre, brand=Pınar

If quantity cannot be reliably read:
- quantity=null
- unit=null

Never invent quantities.

Support an ingredient ontology for families and substitutions, but do not automatically substitute every related product. Substitution rules must be explicit and recipe-aware.

### 10. Duplicate merging
When multiple photos contain the same product:
- Detect semantic duplicates.
- Merge when confidence is high.
- Preserve package-level quantities when distinguishable.

Examples:
- 1L milk + 1L milk -> 2 x 1L, or quantity=2/unit=litre if safe.
- Do not merge distinct product variants incorrectly.

### 11. Recipe engine
The deterministic Recipe Engine should operate without an AI call for ordinary recipe matching.

Input:
- Inventory snapshot
- Recipe ingredient requirements
- Ingredient ontology
- Explicit substitution rules

Output:
- owned ingredients
- missing ingredients
- missing count
- match score
- optional notes

Primary user views:
1. Dolabımdakilerle: no required missing ingredients.
2. 1 Malzeme Al: exactly one missing ingredient type.
3. Tüm Tarifler: complete recipe catalog.

Do not show "compatible/incompatible" language to users.

Use natural language:
- "3 malzemen var"
- "1 malzeme eksik"

### 12. Recipe data
Recipes are structured, not raw scraped pages.

Recommended fields:
- title
- description
- category
- mealType
- cookingTime
- difficulty
- servings
- dietaryTags
- imageUrl
- ingredients
- steps
- substitutions
- sourceType
- sourceReference
- isAiGenerated
- createdAt
- updatedAt

Recipe content strategy:
- Original/licensed structured recipes.
- Licensed APIs only within their terms.
- AI-generated recipes clearly labeled.
- Do not bulk-copy third-party recipes or images without rights.

### 13. Recipe detail
Show:
- title
- rating if available
- time
- servings
- ingredients
- owned/missing state
- add missing ingredients to shopping list
- cooking steps
- start cooking mode

Cooking mode:
- One step at a time.
- Large text/buttons.
- Optional timers.
- Prevent screen sleep while active where platform policies allow.

### 14. Shopping
Shopping lists support:
- manual items
- recipe-generated items
- AI-generated recipe items

Each item stores source metadata:
- manual
- recipe
- ai_recipe

Allow:
- check/uncheck
- edit
- delete
- add purchased item to inventory

When a user checks an item as purchased, offer:
"Add to Inventory?"

### 15. Household
Users can create a household and invite members with:
- invite link
- invite code

Shared:
- household inventory
- shared shopping list

Changes sync in real time.

### 16. Preferences
Store:
- allergies
- dislikedIngredients
- dietaryPreferences
- favoriteCategories
- defaultServingCount
- cookingSkill
- preferredCookingTime

Preferences feed recipe filtering and AI Chef context.

### 17. AI provider abstraction
Use a server-side provider abstraction:
- AIProvider
- VisionService
- ChefService
- ModerationService

Do not hard-code a model name into the iOS app.
Model selection should be server-configurable.

### 18. Security
- AI API keys server-side only.
- Firebase Authentication required.
- Firestore Security Rules enforce user/household ownership.
- Validate household membership before shared reads/writes.
- Rate limit AI endpoints.
- Track AI usage quotas.
- Validate all client input server-side.
- Never trust client-provided ownership fields.

### 19. AI cost control
- Optimize image size.
- Batch multiple images into one scan session.
- Avoid sending full conversation history repeatedly.
- Use compact inventory snapshots.
- Keep only relevant recent messages plus a summary.
- Track monthly AI scan and AI Chef usage.
- Premium limits are enforced server-side.

### 20. Subscription
Use StoreKit 2.
Subscription state is validated and synchronized server-side.
Do not rely only on client-side entitlement flags.
Keep product identifiers configurable.

Free:
- Inventory
- Manual entry
- Recipe discovery
- Shopping
- Household
- Favorites

Premium:
- AI scanning
- AI Chef
- advanced personalization
- meal planning
- advanced AI features
- food-waste recommendations

Exact pricing and quotas are to be finalized after cost testing and App Store economics.

### 21. Analytics
Track product events such as:
- app_opened
- scan_started
- scan_completed
- scan_confirmed
- recipe_viewed
- recipe_saved
- recipe_cooked
- shopping_item_added
- shopping_item_completed
- ai_chef_used
- subscription_started

Avoid collecting unnecessary personal data.

### 22. Testing
Unit tests:
- ingredient normalization
- duplicate merging
- recipe matching
- missing ingredient calculation
- substitution rules
- allergy validation
- shopping-to-inventory conversion

Integration tests:
- authentication
- scan session lifecycle
- Firestore security
- household synchronization
- subscription entitlement

UI tests:
- onboarding
- scan review
- inventory editing
- recipe filters
- shopping
- household
- AI Chef

### 23. Error handling
Never silently fail.
Use human language:
- "Fotoğraf okunamadı. Daha aydınlık bir fotoğraf deneyebilirsin."
- "Bazı ürünleri netleştiremedik. Lütfen kontrol et."
- "Şu anda AI Chef'e ulaşılamıyor. Daha sonra tekrar dene."

If AI is uncertain, show the uncertain result for user confirmation rather than inventing data.

### 24. Observability
Use:
- structured server logs
- Crashlytics
- AI latency metrics
- AI error rate
- scan success rate
- recipe match success
- subscription conversion

Do not log sensitive user content unnecessarily.

### 25. Performance
- Paginate recipe catalog.
- Cache images.
- Use async/await.
- Avoid blocking main thread.
- Use optimistic UI only where safe.
- Debounce search.
- Keep inventory updates responsive.

### 26. Definition of done
A feature is complete only when:
- UI works
- data persists
- security rules exist
- loading/error/empty states exist
- analytics events are defined where useful
- unit tests exist for core logic
- accessibility labels exist
- localization-ready strings are used
- no secrets are shipped in the client
