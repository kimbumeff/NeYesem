import { VertexAI } from '@google-cloud/vertexai';
import * as admin from 'firebase-admin';
import { HttpsError } from 'firebase-functions/v2/https';

admin.initializeApp();

// Initialize Vertex AI client
// The project ID and location can be obtained from environment variables or default to the Firebase project.
const projectId = process.env.GCLOUD_PROJECT || 'neyesem';
const vertexAI = new VertexAI({ project: projectId, location: 'us-central1' });
const generativeModel = vertexAI.getGenerativeModel({ model: 'gemini-pro' });

// Define the InventoryItem interface to match what we receive from the app
interface InventoryItem {
  id: string;
  displayName: string;
  normalizedName: string;
  quantity?: number;
  unit?: string;
  category?: string;
  brand?: string;
  source: number;
  ownerType: string;
  createdBy: string;
  createdAt: string; // ISO string or timestamp
  updatedAt: string; // ISO string or timestamp
  documentID?: string;
}

export const aiChefProcessor = async (data: any, context: any) => {
  // Auth check: only allow authenticated users
  if (!context.auth) {
    throw new HttpsError('failed-precondition', 'Function must be called while authenticated.');
  }

  const { inventory = [], preferences = {} } = data;
  if (!Array.isArray(inventory)) {
    throw new HttpsError('invalid-argument', 'Inventory must be an array.');
  }

  // Build a prompt for the LLM
  const prompt = generatePrompt(inventory, preferences);

  try {
    const result = await generativeModel.generateContent(prompt);
    const response = result.response;
    const text = response.candidates?.[0]?.content?.parts?.[0]?.text ?? '';

    // Parse the generated text into a recipe object.
    // We expect the LLM to return a JSON string.
    let recipe;
    try {
      recipe = JSON.parse(text);
    } catch (e) {
      // If the LLM didn't return JSON, we can try to extract JSON from the text.
      const jsonMatch = text.match(/\{[\s\S]*\}/);
      if (jsonMatch) {
        try {
          recipe = JSON.parse(jsonMatch[0]);
        } catch (e2) {
          throw new HttpsError('internal', 'Failed to parse AI response as JSON.');
        }
      } else {
        throw new HttpsError('internal', 'AI response did not contain JSON.');
      }
    }

    // Validate the recipe structure (basic validation)
    if (!recipe.title || !recipe.summary || !Array.isArray(recipe.ingredients) || !Array.isArray(recipe.steps)) {
      throw new HttpsError('internal', 'AI response missing required recipe fields.');
    }

    // Ensure optional fields have sensible defaults if missing
    if (recipe.nutrition === undefined) {
      recipe.nutrition = null;
    } else if (recipe.nutrition !== null && typeof recipe.nutrition === 'object') {
      // Validate nutrition subfields if present
      const nutrition = recipe.nutrition;
      if (nutrition.calories === undefined) nutrition.calories = 0;
      if (nutrition.protein === undefined) nutrition.protein = 0.0;
      if (nutrition.carbs === undefined) nutrition.carbs = 0.0;
      if (nutrition.fat === undefined) nutrition.fat = 0.0;
      if (nutrition.fiber === undefined) nutrition.fiber = 0.0;
      if (nutrition.sugar === undefined) nutrition.sugar = 0.0;
    }

    if (recipe.dietTags === undefined) {
      recipe.dietTags = [];
    } else if (!Array.isArray(recipe.dietTags)) {
      recipe.dietTags = [];
    } else {
      // Filter out invalid diet tags
      recipe.dietTags = recipe.dietTags.filter((tag: any) =>
        typeof tag === 'string' &&
        ['vegetarian', 'vegan', 'glutenFree', 'lactoseFree', 'nutFree', 'dairyFree', 'lowCarb', 'lowFat', 'highProtein', 'kosher', 'halal'].includes(tag)
      );
    }

    if (recipe.feasibilityScore === undefined) {
      recipe.feasibilityScore = 0.0;
    } else if (typeof recipe.feasibilityScore !== 'number') {
      recipe.feasibilityScore = 0.0;
    } else {
      // Clamp between 0 and 10
      recipe.feasibilityScore = Math.max(0, Math.min(10, recipe.feasibilityScore));
    }

    // Ensure expiryAlert is a boolean
    if (recipe.expiryAlert === undefined) {
      recipe.expiryAlert = false;
    } else if (typeof recipe.expiryAlert !== 'boolean') {
      recipe.expiryAlert = false;
    }

    // Ensure allergens is an array of strings
    if (recipe.allergens === undefined) {
      recipe.allergens = [];
    } else if (!Array.isArray(recipe.allergens)) {
      recipe.allergens = [];
    } else {
      // Filter to ensure each allergen is a string
      recipe.allergens = recipe.allergens.filter((allergen: any) => typeof allergen === 'string');
    }

    return recipe;
  } catch (error: any) {
    console.error('Error in aiChefProcessor:', error);
    if (error instanceof HttpsError) {
      throw error;
    }
    throw new HttpsError('internal', 'Failed to generate recipe.');
  }
};

/**
 * Generates a prompt for the LLM based on the user's inventory and preferences.
 * Enhanced to use category information for better recipe generation.
 */
function generatePrompt(inventory: any[], preferences: any): string {
  // Process inventory to extract useful information
  const processedInventory = inventory
    .filter(item => item && item.displayName && item.displayName.trim().length > 0)
    .map(item => {
      const name = item.displayName.trim();
      const normalized = item.normalizedName || name.toLowerCase().replace(/\s+/g, '');
      const category = item.category || 'unknown';
      const brand = item.brand ? `${item.brand} ${name}` : name;
      const quantityInfo = item.quantity !== undefined && item.unit !== undefined
        ? `${item.quantity} ${item.unit}`
        : 'miktar belirsiz';

      return {
        name,
        normalized,
        category,
        brand,
        quantityInfo,
        original: item
      };
    });

  // Group items by category for better organization
  const itemsByCategory: Record<string, any[]> = {};
  processedInventory.forEach(item => {
    const cat = item.category ?? 'unknown';
    if (!itemsByCategory[cat]) {
      itemsByCategory[cat] = [];
    }
    itemsByCategory[cat].push(item);
  });

  // Create a readable inventory list
  const inventoryDetails = processedInventory
    .map(item => `${item.name} (${item.category ?? 'unknown'}${item.brand !== item.name ? `, marka: ${item.brand}` : ''}${item.quantityInfo !== 'miktar belirsiz' ? `, ${item.quantityInfo}` : ''})`)
    .join(', ');

  // Create category summary
  const categorySummary = Object.keys(itemsByCategory)
    .map(category => `${category}: ${itemsByCategory[category]!.length} ürün`)
    .join(', ');

  let prompt = `Sen bir uzman şef yapay zekasıyorsun. Aşağıdaki envanter ürünlerini kullanarak bir tarif oluştur:\n\n${inventoryDetails}\n\n`;

  // Add category information for better context
  if (Object.keys(itemsByCategory).length > 0) {
    prompt += `Kategori dağılımı: ${categorySummary}.\n\n`;
  }

  // Add dietary preferences and restrictions
  if (preferences.dietaryPreferences && preferences.dietaryPreferences.length > 0) {
    prompt += `Diyet tercihleri: ${preferences.dietaryPreferences.join(', ')}.\n`;
  }
  if (preferences.allergies && preferences.allergies.length > 0) {
    prompt += `Kaçınılması gereken allerjenler: ${preferences.allergies.join(', ')}.\n`;
  }
  if (preferences.dislikedIngredients && preferences.dislikedIngredients.length > 0) {
    prompt += `Sevilmeyen malzemeler: ${preferences.dislikedIngredients.join(', ')}.\n`;
  }
  if (preferences.defaultServings) {
    prompt += `Varsayılan porsiyon: ${preferences.defaultServings}.\n`;
  }
  if (preferences.preferredCookingTime) {
    prompt += `Tercih edilen maksimum pişirme süresi (dakika): ${preferences.preferredCookingTime}.\n`;
  }

  prompt += `
Lütfen aşağıdaki formatta bir JSON nesnesi olarak yanıt ver:
- title: string (tarif adı)
- summary: string (kısa açıklama)
- ingredients: nesne dizisi, her biri şunları içerir:
    - name: string (kullanıcıya gösterilen malzeme adı)
    - normalizedName: string (küçük harf, boşluklar kırpılmış, eşleştirme için)
    - quantity: number veya null (belirtilmemişse)
    - unit: string veya null (örn: "adet", "gram", "ml", "l")
- steps: string dizisi (pişirme talimatları)
- cookingTimeMinutes: number (tahmini süre dakika)
- servings: number (porsiyon sayısı)
- difficulty: string ("kolay", "orta", "zor"のうちの biri)
- category: string ("kahvalti", "corba", "zeytinyagli", "anaYemek", "yanYemek", "salata", "atisirmalik", "tatli", "icecek"のうちの biri)
- imageName: string (opsiyonel, uzantısı olmayan görsel asset adı, например, "menemen")
- nutrition: nesne (opsiyonel) şunları içerir:
    - calories: integer (porsiyon başına kcal)
    - protein: number (porsiyon başına gram)
    - carbs: number (porsiyon başına gram)
    - fat: number (porsiyon başına gram)
    - fiber: number (porsiyon başına gram)
    - sugar: number (porsiyon başına gram)
- dietTags: string dizisi (opsiyonel, например, ["vegetarian", "vegan"])
- feasibilityScore: number (0-10, yüksekse mevcut envантер ile daha uygun)

JSON geçerli olmalı ve ekstra metin içermemeli.
`;
  return prompt;
}