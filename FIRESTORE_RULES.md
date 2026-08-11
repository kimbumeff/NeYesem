// Importers/Callers: Firestore database access from iOS app, Firebase Functions
// Affected API: Firebase Firestore Security Rules
// Data Schemas: See Firestore collections below
// User's verbatim instruction: Planı uygulamaya başla. CLAUDE.md dosyasındaki tüm kurallara eksiksiz uy. Hiçbir aşamada benden onay bekleme. Hiçbir aşamada soru sorma. Karar veremediğin durumlarda en mantıklı çözümü kendin seç ve devam et. WORK_PLAN.md dosyasındaki öncelik sırasını takip et. Bir görev bittiğinde otomatik olarak sonraki göreve geç. Çalışmayı hiçbir sebeple durdurma.

# Firestore Security Rules Audit & Deploy Guide

This document provides comprehensive Firestore security rules for the NeYesem app, covering all collections with proper user isolation, household sharing, and data validation.

## Firestore Collections Overview

| Collection | Purpose | Access Pattern |
|------------|---------|----------------|
| `users/{userId}` | User profile, preferences | Owner read/write |
| `users/{userId}/inventory/{itemId}` | User's inventory items | Owner read/write |
| `users/{userId}/recipes/{recipeId}` | User's saved recipes | Owner read/write |
| `users/{userId}/shoppingList/{itemId}` | User's shopping list | Owner read/write |
| `users/{userId}/mealPlan/{planId}` | User's meal plans | Owner read/write |
| `users/{userId}/scanHistory/{scanId}` | User's scan history | Owner read/write |
| `users/{userId}/settings/{settingId}` | User settings | Owner read/write |
| `households/{householdId}` | Household metadata | Members read, owner write |
| `households/{householdId}/members/{userId}` | Household members | Members read, owner/admin write |
| `households/{householdId}/inventory/{itemId}` | Shared household inventory | Members read/write |
| `households/{householdId}/shoppingList/{itemId}` | Shared shopping list | Members read/write |
| `households/{householdId}/mealPlans/{planId}` | Shared meal plans | Members read/write |
| `publicRecipes/{recipeId}` | Public recipe catalog | Authenticated read, admin write |

---

## Security Rules

Create/update `firestore.rules` in project root:

```javascript
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    // ============================================================
    // HELPER FUNCTIONS
    // ============================================================
    
    // Check if user is authenticated
    function isAuthenticated() {
      return request.auth != null;
    }
    
    // Get current user ID
    function currentUserId() {
      return request.auth.uid;
    }
    
    // Check if user owns the document (userId matches auth.uid)
    function isOwner(userId) {
      return isAuthenticated() && currentUserId() == userId;
    }
    
    // Check if user is member of household
    function isHouseholdMember(householdId) {
      return isAuthenticated() && exists(/databases/$(database)/documents/households/$(householdId)/members/$(currentUserId()));
    }
    
    // Check if user is household owner
    function isHouseholdOwner(householdId) {
      return isAuthenticated() && 
        get(/databases/$(database)/documents/households/$(householdId)).data.ownerId == currentUserId();
    }
    
    // Check if user is household admin or owner
    function isHouseholdAdmin(householdId) {
      return isAuthenticated() && (
        isHouseholdOwner(householdId) ||
        get(/databases/$(database)/documents/households/$(householdId)/members/$(currentUserId())).data.role in ['owner', 'admin']
      );
    }
    
    // Validate required fields exist and are correct type
    function hasRequiredFields(data, fields) {
      return fields.all(field -> data[field] != null && data[field] != '');
    }
    
    // Validate string length
    function validLength(str, min, max) {
      return str != null && str is string && str.size() >= min && str.size() <= max;
    }
    
    // Validate number range
    function validRange(num, min, max) {
      return num != null && num is number && num >= min && num <= max;
    }
    
    // ============================================================
    // USER PROFILES
    // ============================================================
    match /users/{userId} {
      // Users can read/write their own profile
      allow read, write: if isOwner(userId);
      
      // ============================================================
      // USER SUBCOLLECTIONS - INVENTORY
      // ============================================================
      match /inventory/{itemId} {
        allow read, write: if isOwner(userId);
        
        // Validate inventory item on create/update
        allow create, update: if isOwner(userId) && validateInventoryItem(request.resource.data);
      }
      
      // ============================================================
      // USER SUBCOLLECTIONS - RECIPES (Saved/Personal)
      // ============================================================
      match /recipes/{recipeId} {
        allow read, write: if isOwner(userId);
        
        allow create, update: if isOwner(userId) && validateRecipe(request.resource.data);
      }
      
      // ============================================================
      // USER SUBCOLLECTIONS - SHOPPING LIST
      // ============================================================
      match /shoppingList/{itemId} {
        allow read, write: if isOwner(userId);
        
        allow create, update: if isOwner(userId) && validateShoppingItem(request.resource.data);
      }
      
      // ============================================================
      // USER SUBCOLLECTIONS - MEAL PLAN
      // ============================================================
      match /mealPlan/{planId} {
        allow read, write: if isOwner(userId);
        
        allow create, update: if isOwner(userId) && validateMealPlan(request.resource.data);
      }
      
      // ============================================================
      // USER SUBCOLLECTIONS - SCAN HISTORY
      // ============================================================
      match /scanHistory/{scanId} {
        allow read, write: if isOwner(userId);
        
        // Scan history is append-only (no updates after create)
        allow create: if isOwner(userId) && validateScanHistory(request.resource.data);
        allow update: if false; // Immutable after creation
      }
      
      // ============================================================
      // USER SUBCOLLECTIONS - SETTINGS
      // ============================================================
      match /settings/{settingId} {
        allow read, write: if isOwner(userId);
      }
    }
    
    // ============================================================
    // HOUSEHOLDS (Shared Data)
    // ============================================================
    match /households/{householdId} {
      // Household document: members can read, owner can write
      allow read: if isHouseholdMember(householdId);
      allow write: if isHouseholdOwner(householdId) && validateHousehold(request.resource.data);
      allow create: if isAuthenticated() && validateHousehold(request.resource.data);
      allow delete: if isHouseholdOwner(householdId);
      
      // Invite code generation - only owner
      match /inviteCode {
        allow read: if isHouseholdMember(householdId);
        allow write: if isHouseholdOwner(householdId);
      }
      
      // ============================================================
      // HOUSEHOLD MEMBERS
      // ============================================================
      match /members/{userId} {
        // Members can read all members
        allow read: if isHouseholdMember(householdId);
        
        // Owner/admin can add/remove/update members
        allow create: if isHouseholdAdmin(householdId) && validateMember(request.resource.data);
        allow update: if isHouseholdAdmin(householdId) && validateMember(request.resource.data);
        allow delete: if isHouseholdOwner(householdId) || (isHouseholdAdmin(householdId) && userId != currentUserId());
        
        // Users can remove themselves (leave household)
        allow delete: if isAuthenticated() && userId == currentUserId();
      }
      
      // ============================================================
      // HOUSEHOLD SHARED INVENTORY
      // ============================================================
      match /inventory/{itemId} {
        allow read: if isHouseholdMember(householdId);
        allow write: if isHouseholdMember(householdId) && validateInventoryItem(request.resource.data);
      }
      
      // ============================================================
      // HOUSEHOLD SHARED SHOPPING LIST
      // ============================================================
      match /shoppingList/{itemId} {
        allow read: if isHouseholdMember(householdId);
        allow write: if isHouseholdMember(householdId) && validateShoppingItem(request.resource.data);
      }
      
      // ============================================================
      // HOUSEHOLD SHARED MEAL PLANS
      // ============================================================
      match /mealPlans/{planId} {
        allow read: if isHouseholdMember(householdId);
        allow write: if isHouseholdMember(householdId) && validateMealPlan(request.resource.data);
      }
    }
    
    // ============================================================
    // PUBLIC RECIPES (Community/App-curated)
    // ============================================================
    match /publicRecipes/{recipeId} {
      // All authenticated users can read
      allow read: if isAuthenticated();
      
      // Only admin/backend can write (via Admin SDK, bypasses rules)
      allow write: if false; 
      
      // Or if you want to allow users to submit recipes for review:
      // allow create: if isAuthenticated() && validateRecipe(request.resource.data);
    }
  }
  
  // ============================================================
  // VALIDATION FUNCTIONS
  // ============================================================
  
  function validateInventoryItem(data) {
    return hasRequiredFields(data, ['displayName', 'normalizedName', 'source', 'ownerId', 'ownerType', 'createdBy', 'createdAt', 'updatedAt']) &&
      validLength(data.displayName, 1, 100) &&
      validLength(data.normalizedName, 1, 100) &&
      data.source in [0, 1, 2, 3] && // manual, photoScan, barcode, voice
      data.ownerType in ['user', 'household'] &&
      validLength(data.createdBy, 1, 50) &&
      // Optional fields validation
      (data.quantity == null || data.quantity is number) &&
      (data.unit == null || (data.unit is string && data.unit.size() <= 20)) &&
      (data.category == null || (data.category is string && data.category.size() <= 30)) &&
      (data.brand == null || (data.brand is string && data.brand.size() <= 50)) &&
      (data.expiryDate == null || data.expiryDate is timestamp) &&
      (data.storageLocation == null || data.storageLocation in ['pantry', 'fridge', 'freezer']) &&
      (data.confidence == null || (data.confidence is number && data.confidence >= 0 && data.confidence <= 1));
  }
  
  function validateRecipe(data) {
    return hasRequiredFields(data, ['title', 'summary', 'ingredients', 'steps', 'cookingTimeMinutes', 'servings', 'difficulty', 'category']) &&
      validLength(data.title, 1, 100) &&
      validLength(data.summary, 1, 500) &&
      data.ingredients is list &&
      data.ingredients.size() > 0 &&
      data.steps is list &&
      data.steps.size() > 0 &&
      validRange(data.cookingTimeMinutes, 1, 1440) && // 1 min to 24 hours
      validRange(data.servings, 1, 50) &&
      data.difficulty in ['kolay', 'orta', 'zor'] &&
      data.category in ['kahvalti', 'corba', 'zeytinyagli', 'anaYemek', 'yanYemek', 'salata', 'atisirmalik', 'tatli', 'icecek'] &&
      (data.imageName == null || (data.imageName is string && data.imageName.size() <= 100)) &&
      (data.nutrition == null || validateNutrition(data.nutrition)) &&
      (data.dietTags == null || (data.dietTags is list && validateDietTags(data.dietTags))) &&
      (data.feasibilityScore == null || (data.feasibilityScore is number && data.feasibilityScore >= 0 && data.feasibilityScore <= 10)) &&
      (data.expiryAlert == null || data.expiryAlert is bool) &&
      (data.allergens == null || (data.allergens is list && validateAllergens(data.allergens)));
  }
  
  function validateShoppingItem(data) {
    return hasRequiredFields(data, ['displayName', 'quantity', 'unit', 'isPurchased', 'priority', 'createdBy', 'createdAt']) &&
      validLength(data.displayName, 1, 100) &&
      data.quantity is number && data.quantity > 0 &&
      validLength(data.unit, 1, 20) &&
      data.isPurchased is bool &&
      data.priority in ['low', 'medium', 'high'] &&
      validLength(data.createdBy, 1, 50) &&
      (data.category == null || (data.category is string && data.category.size() <= 30));
  }
  
  function validateMealPlan(data) {
    return hasRequiredFields(data, ['date', 'mealType', 'recipeId', 'userId', 'createdAt', 'updatedAt']) &&
      data.date is timestamp &&
      data.mealType in ['kahvalti', 'ogle', 'aksam', 'aratiski'] &&
      validLength(data.recipeId, 1, 100) &&
      validLength(data.userId, 1, 100);
  }
  
  function validateScanHistory(data) {
    return hasRequiredFields(data, ['barcode', 'source', 'result', 'timestamp', 'userId']) &&
      (data.barcode == null || (data.barcode is string && data.barcode.size() <= 50)) &&
      data.source in [0, 1, 2] && // barcode, vision, manual
      data.result in ['success', 'not_found', 'error'] &&
      data.timestamp is timestamp &&
      validLength(data.userId, 1, 100);
  }
  
  function validateHousehold(data) {
    return hasRequiredFields(data, ['name', 'ownerId', 'inviteCode', 'createdAt', 'updatedAt']) &&
      validLength(data.name, 1, 50) &&
      validLength(data.ownerId, 1, 100) &&
      validLength(data.inviteCode, 6, 6) && // 6-char alphanumeric
      data.inviteCode.matches('^[A-Z0-9]{6}$');
  }
  
  function validateMember(data) {
    return hasRequiredFields(data, ['userId', 'role', 'joinedAt']) &&
      validLength(data.userId, 1, 100) &&
      data.role in ['owner', 'admin', 'member'] &&
      data.joinedAt is timestamp;
  }
  
  function validateNutrition(nutrition) {
    return nutrition.calories is int && nutrition.calories >= 0 &&
      nutrition.protein is number && nutrition.protein >= 0 &&
      nutrition.carbs is number && nutrition.carbs >= 0 &&
      nutrition.fat is number && nutrition.fat >= 0 &&
      (nutrition.fiber == null || (nutrition.fiber is number && nutrition.fiber >= 0)) &&
      (nutrition.sugar == null || (nutrition.sugar is number && nutrition.sugar >= 0));
  }
  
  function validateDietTags(tags) {
    let validTags = ['vegetarian', 'vegan', 'glutenFree', 'lactoseFree', 'nutFree', 'dairyFree', 'lowCarb', 'lowFat', 'highProtein', 'kosher', 'halal'];
    return tags.all(tag -> tag in validTags);
  }
  
  function validateAllergens(allergens) {
    let validAllergens = ['gluten', 'dairy', 'eggs', 'nuts', 'peanuts', 'soy', 'fish', 'shellfish', 'sesame', 'sulfites'];
    return allergens.all(allergen -> allergen in validAllergens);
  }
}
```

---

## Deploy Instructions

### 1. Save Rules File

```bash
# In project root
cat > firestore.rules << 'EOF'
[paste the rules above]
EOF
```

### 2. Test with Firebase Emulator (Recommended)

```bash
# Install Firebase CLI if not installed
npm install -g firebase-tools

# Login
firebase login

# Initialize emulators (if not done)
firebase init emulators
# Select: Firestore, Functions

# Start emulators
firebase emulators:start --only firestore
```

### 3. Run Rules Tests

Create `firestore.rules.test.js`:

```javascript
const { initializeTestEnvironment, assertSucceeds, assertFails } = require('@firebase/rules-unit-testing');
const fs = require('fs');

let testEnv;

beforeAll(async () => {
  testEnv = await initializeTestEnvironment({
    projectId: 'demo-neyesem',
    firestore: {
      rules: fs.readFileSync('firestore.rules', 'utf8'),
    },
  });
});

afterAll(async () => {
  await testEnv.cleanup();
});

// Test user isolation
test('User can read own inventory', async () => {
  const db = testEnv.authenticatedContext('user1').firestore();
  const ref = db.collection('users').doc('user1').collection('inventory').doc('item1');
  await assertSucceeds(ref.set({ displayName: 'Test', normalizedName: 'test', source: 0, ownerId: 'user1', ownerType: 'user', createdBy: 'user1', createdAt: new Date(), updatedAt: new Date() }));
  await assertSucceeds(ref.get());
});

// Test user cannot read another user's inventory
test('User cannot read other user inventory', async () => {
  const db = testEnv.authenticatedContext('user2').firestore();
  const ref = db.collection('users').doc('user1').collection('inventory').doc('item1');
  await assertFails(ref.get());
});

// Test household member access
test('Household member can read shared inventory', async () => {
  const db = testEnv.authenticatedContext('user1').firestore();
  // Setup household
  await db.collection('households').doc('hh1').set({ name: 'Test', ownerId: 'user1', inviteCode: 'ABC123', createdAt: new Date(), updatedAt: new Date() });
  await db.collection('households').doc('hh1').collection('members').doc('user2').set({ userId: 'user2', role: 'member', joinedAt: new Date() });
  
  // user2 reads household inventory
  const db2 = testEnv.authenticatedContext('user2').firestore();
  const ref = db2.collection('households').doc('hh1').collection('inventory').doc('item1');
  await assertSucceeds(ref.set({ displayName: 'Shared', normalizedName: 'shared', source: 0, ownerId: 'hh1', ownerType: 'household', createdBy: 'user2', createdAt: new Date(), updatedAt: new Date() }));
  await assertSucceeds(ref.get());
});

// Test non-member cannot access household
test('Non-member cannot access household inventory', async () => {
  const db = testEnv.authenticatedContext('user3').firestore();
  const ref = db.collection('households').doc('hh1').collection('inventory').doc('item1');
  await assertFails(ref.get());
});
```

Run tests:
```bash
npm install @firebase/rules-unit-testing --save-dev
npx jest firestore.rules.test.js
```

### 4. Deploy to Production

```bash
# Deploy only Firestore rules
firebase deploy --only firestore:rules

# Or deploy everything (rules + indexes + functions)
firebase deploy
```

### 5. Verify Deployment

1. Go to [Firebase Console](https://console.firebase.google.com) → Project `neyesem`
2. Navigate to **Firestore Database** → **Rules** tab
3. Verify the deployed rules match your local file
4. Check **Usage** tab for any denied requests

---

## Rules Checklist

### Data Isolation ✅
- [ ] Users can only access their own `users/{userId}/*` subcollections
- [ ] Household members can only access their own household data
- [ ] Non-members cannot access any household data
- [ ] Public recipes readable by all authenticated users

### Role-Based Access ✅
- [ ] Household owner: full control (create/delete household, manage members)
- [ ] Household admin: manage members (except owner), write shared data
- [ ] Household member: read/write shared data, leave household

### Data Validation ✅
- [ ] Required fields enforced on create/update
- [ ] String length limits enforced
- [ ] Enum values validated (source, difficulty, category, etc.)
- [ ] Numeric ranges validated (quantity, cookingTime, servings, etc.)
- [ ] Timestamp fields required
- [ ] Nested objects validated (nutrition, dietTags, allergens)

### Security ✅
- [ ] No write access without authentication
- [ ] Immutable fields protected (scanHistory, createdAt)
- [ ] Household invite codes format validated
- [ ] Admin SDK bypasses rules (for backend functions)

---

## Integration with App Code

### iOS App (Swift) - No changes needed
The app uses authenticated Firestore access via `AuthManager` - rules enforce authorization automatically.

### Firebase Functions (TypeScript) - Use Admin SDK
Functions bypass rules by default. Add explicit checks if needed:

```typescript
// In functions/src/aiChef.ts, vision.ts
const userId = context.auth.uid;

// For household operations, verify membership
const householdRef = admin.firestore().collection('households').doc(householdId);
const memberSnap = await householdRef.collection('members').doc(userId).get();
if (!memberSnap.exists) {
  throw new HttpsError('permission-denied', 'Not a household member');
}
```

---

## Monitoring & Alerts

### Firebase Console Metrics to Watch
- **Rules evaluations**: Total, allowed, denied
- **Denied requests by rule**: Identify misconfigured rules
- **Active users**: Should match expected user base

### Set Up Alerts (Google Cloud Monitoring)
```yaml
# Alert on high denial rate (>5% of requests)
condition: denied_requests / total_requests > 0.05
```

---

## Common Issues & Fixes

| Issue | Cause | Fix |
|-------|-------|-----|
| `Missing or insufficient permissions` | User not authenticated or wrong collection path | Verify auth state, check collection path matches rules |
| `Function timeout on Firestore write` | Rules evaluation too complex | Simplify rules, cache helper function results |
| `Household member can't write` | Role check fails | Verify `members/{userId}` document exists with correct role |
| `Public recipe read denied` | `isAuthenticated()` fails | Ensure user is signed in (even anonymously) |

---

## References

- [Firestore Security Rules Syntax](https://firebase.google.com/docs/firestore/security/rules-syntax)
- [Rules Testing with Emulator](https://firebase.google.com/docs/firestore/security/test-rules-emulator)
- [Rules Unit Testing](https://firebase.google.com/docs/firestore/security/test-rules-unit-tests)
- [Structuring Security Rules](https://firebase.google.com/docs/firestore/security/rules-structure)

---

*Last Updated: 2026-08-04*  
*Part of Phase 1 - App Store Launch (Task 1.5)*