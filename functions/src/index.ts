// Import the vision function from ./vision
// Import the AI chef handler
import * as functions from 'firebase-functions';

import { visionProcessor } from './vision';
import { aiChefProcessor } from './aiChef';

export const processImage = functions.https.onCall(visionProcessor);
export const generateRecipe = functions.https.onCall(aiChefProcessor);