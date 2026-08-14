import { ImageAnnotatorClient } from '@google-cloud/vision';
import { getStorage } from 'firebase-admin/storage';
import { FieldValue } from 'firebase-admin/firestore';
import { HttpsError } from 'firebase-functions/lib/common/providers/https';

const vision = new ImageAnnotatorClient();

export const visionProcessor = async (data: any, context: any) => {
  // Auth check: only allow authenticated users
  if (!context.auth) {
    throw new HttpsError('failed-precondition', 'Function must be called while authenticated.');
  }

  const imageUrl = data.url;
  if (!imageUrl) {
    throw new HttpsError('invalid-argument', 'Image URL must be provided.');
  }

  try {
    // Extract the object path from the Firebase Storage URL.
    const urlObj = new URL(imageUrl);
    const pathname = urlObj.pathname; // /v0/b/<bucket>/o/<encodedPath>
    const pathParts = pathname.split('/o/');
    if (pathParts.length < 2) {
      throw new HttpsError('invalid-argument', 'Invalid image URL format.');
    }
    const encodedObjectPath = pathParts[1];
    if (!encodedObjectPath) {
      throw new HttpsError('invalid-argument', 'Invalid image URL format: missing object path.');
    }
    const objectPath = decodeURIComponent(encodedObjectPath); // e.g., "images/some-uuid.jpg"

    // Get the file from Firebase Storage
    const bucket = getStorage().bucket();
    const file = bucket.file(objectPath);

    // Download the image as a buffer
    const [fileBuffer] = await file.download();

    // Run Vision API: label detection and text detection (OCR)
    const [labelResult] = await vision.labelDetection(fileBuffer);
    const [textResult] = await vision.textDetection(fileBuffer);

    const labels: any[] = labelResult.labelAnnotations || [];
    const texts: any[] = textResult.textAnnotations || [];

    const labelsText = labels.map((label: any) => label.description?.toLowerCase() || '').filter(Boolean);
    const fullText = (texts.length > 0 && texts[0].description) ? texts[0].description : '';
    const textLines = fullText.split('\n').map((line: string) => line.trim()).filter((line: string) => line.length > 0);

    // Process labels to create item candidates
    const candidates: any[] = [];

    // Helper to normalize a string for matching
    const normalize = (str: string) => str.toLowerCase().trim();

    // Process labels with confidence threshold
    for (const label of labels) {
      const description = label.description?.trim() || '';
      if (!description) continue;
      const score = label.score ?? 0;
      if (score < 0.4) continue; // Slightly lower threshold to catch more possibilities

      const item: any = {
        displayName: description,
        normalizedName: normalize(description),
        quantity: null,
        unit: null,
        category: null,
        brand: null,
        source: 1, // photoScan
        ownerId: context.auth.uid,
        ownerType: 'user', // default; could be extended to support household
        createdBy: context.auth.token?.name ?? context.auth.uid ?? 'unknown',
        createdAt: FieldValue.serverTimestamp(),
        updatedAt: FieldValue.serverTimestamp(),
        confidence: score // Store original confidence
      };
      candidates.push(item);
    }

    // Process text annotations to extract potential brands, product names, quantities, units
    if (texts.length > 0) {
      // Process each line to extract structured information
      for (const line of textLines) {
        if (line.length < 2) continue; // Skip very short lines

        // Try to extract quantity and unit patterns
        const unitPatterns = [
          { regex: /(\d+(?:\.\d+)?)\s*(kg|g|mg|l|ml|liter|litre|tbsp|tsp|cup|oz|lb|piece|pieces|adet|개|개개|그램|킬로그램|밀리리터|리터)/i, unit: '$2' },
          { regex: /(\d+(?:\.\d+)?)\s*(kilogram|gram|milligram|liter|milliliter|tablespoon|teaspoon|cup|ounce|pound)/i, unit: '$2' },
          { regex: /(\d+(?:\.\d+)?)\s*(paket|paket|şişe|kutu|kçe|barset)/i, unit: '$2' } // Turkish units
        ];

        // Look for numbers with units
        let quantity = null;
        let unit = null;
        let productName = line;

        // Try to match unit patterns
        for (const pattern of unitPatterns) {
          const match = line.match(pattern.regex);
          if (match && match[1] && match[2]) {
            quantity = parseFloat(match[1]);
            unit = match[2]!.toLowerCase();

            // Normalize unit
            if (unit === 'gram' || unit === 'gr' || unit === 'grami') unit = 'gram';
            if (unit === 'kilogram' || unit === 'kg' || unit === 'kilo') unit = 'kg';
            if (unit === 'litre' || unit === 'liter' || unit === 'l' || unit === 'lt') unit = 'l';
            if (unit === 'millilitre' || unit === 'milliliter' || unit === 'ml') unit = 'ml';
            if (unit === 'tablespoon' || unit === 'tbsp') unit = 'tbsp';
            if (unit === 'teaspoon' || unit === 'tsp') unit = 'tsp';
            if (unit === 'cup') unit = 'cup';
            if (unit === 'ounce' || unit === 'oz') unit = 'oz';
            if (unit === 'pound' || unit === 'lb') unit = 'lb';
            if (unit === 'piece' || unit === 'pieces' || unit === 'adet' || unit === '개') unit = 'adet';

            // Remove the quantity and unit from the product name
            productName = line.replace(match[0]!, '').trim();
            break;
          }
        }

        // If we found a quantity/unit, create a candidate
        if (quantity !== null && unit !== null) {
          // Clean up product name
          productName = productName.replace(/[^\w\sÀ-ſ]/g, '').trim(); // Remove special chars except letters and spaces
          const words = productName.split(/\s+/).filter((word: string) => word.length > 0);
          productName = words.join(' ');

          if (productName.length >= 2) {
            const item: any = {
              displayName: productName,
              normalizedName: normalize(productName),
              quantity: quantity,
              unit: unit,
              category: null,
              brand: null,
              source: 1, // photoScan
              ownerId: context.auth.uid,
              ownerType: 'user',
              createdBy: context.auth.token?.name ?? context.auth.uid ?? 'unknown',
              createdAt: FieldValue.serverTimestamp(),
              updatedAt: FieldValue.serverTimestamp(),
              confidence: 0.8 // Good confidence for text-based extraction
            };
            candidates.push(item);
          }
        }
      }

      // Try to extract brands from text (look for known brands or capitalized words that might be brands)
      const knownBrands = ['pinar', 'süttaş', 'ekmek', 'şeker', 'un', 'yağ', 'zeytinyağı', 'domates', 'biber', 'peynir', 'yumurta', 'coca-cola', 'pepsi', 'nestle', 'unilever', 'procter', 'gamble'];

      // Also look for words that are all caps or title case which might be brands
      const potentialBrandWords = new Set<string>();
      for (const line of textLines) {
        const words = line.split(/\s+/);
        for (const word of words) {
          const cleanWord = word.replace(/[^\w]/g, '').toLowerCase();
          if (knownBrands.includes(cleanWord)) {
            potentialBrandWords.add(cleanWord);
          }
          // Also consider words that are all caps (likely brand names)
          if (word.length >= 2 && word === word.toUpperCase() && !/[0-9]/.test(word)) {
            potentialBrandWords.add(word.toLowerCase());
          }
        }
      }

      // Apply brand information to candidates
      for (const candidate of candidates) {
        // Check if any known brand is in the product name
        for (const brand of knownBrands) {
          if (candidate.normalizedName.includes(brand)) {
            candidate.brand = brand.charAt(0).toUpperCase() + brand.slice(1);
            break;
          }
        }

        // If still no brand, check if any potential brand word is in the product name
        if (!candidate.brand) {
          for (const brandWord of potentialBrandWords) {
            if (candidate.normalizedName.includes(brandWord)) {
              // Capitalize first letter of each word for brand name
              candidate.brand = brandWord.split('').map((char, index) =>
                index === 0 ? char.toUpperCase() : char
              ).join('');
              break;
            }
          }
        }
      }

      // Try to infer category from labels or text
      const categoryKeywords: Record<string, string[]> = {
        'zeytinyagli': ['zeytinyağı', 'zeytin', 'olive oil', 'olive', 'nar ekşisi', 'pomegranate molasses', 'lahana', 'cabbage', 'havuç', 'carrot', 'patates', 'potato', 'soğan', 'onion', 'sarımsak', 'garlic'],
        'corba': ['çorba', 'soup', 'corba', 'yayla'],
        'turşu': ['turşu', 'pickle', 'turşu suyu', 'pickle juice'],
        'meyve': ['elma', 'apple', 'muz', 'banana', 'portakal', 'orange', 'limon', 'lemon', 'çilek', 'strawberry', 'üzüm', 'grape'],
        'et': ['kıyma', 'ground meat', 'kiymet', 'meat', 'tavuk', 'chicken', 'balık', 'fish'],
        'süt': ['süt', 'milk', 'yoğurt', 'yogurt', 'peynir', 'cheese'],
        'unya': ['un', 'flour', 'şeker', 'sugar', 'tuz', 'salt'],
        'baharat': ['kimyon', 'cumin', 'pul biber', 'red pepper flakes', 'karabiber', 'black pepper'],
        'icecek': ['su', 'water', 'cola', 'cola', 'ayran', 'ayran', 'çay', 'tea', 'kahve', 'coffee']
      };

      // Check if any category keywords match the product name or labels
      for (const candidate of candidates) {
        const nameLower = candidate.normalizedName;
        const labelText = labelsText.join(' ');

        for (const [category, keywords] of Object.entries(categoryKeywords)) {
          for (const keyword of keywords) {
            if (nameLower.includes(keyword) || labelText.includes(keyword)) {
              candidate.category = category;
              break;
            }
          }
          if (candidate.category) break;
        }
      }
    }

    // Deduplicate candidates by normalizedName, keeping the highest confidence
    const dedupedMap = new Map<string, any>();
    for (const candidate of candidates) {
      const key = candidate.normalizedName;
      const existing = dedupedMap.get(key);
      const confidence = candidate.confidence || 0;

      if (!existing || confidence > (existing.confidence || 0)) {
        dedupedMap.set(key, candidate);
      }
    }

    // Return results with confidence field included (needed by ScanViewModel)
    const result = Array.from(dedupedMap.values());

    // If no items detected, return empty array
    return result.length > 0 ? result : [];
  } catch (error: any) {
    console.error('Error in processImage:', error);
    if (error instanceof HttpsError) {
      throw error;
    }
    throw new HttpsError('internal', `Unable to process image: ${error.message}`);
  }
};