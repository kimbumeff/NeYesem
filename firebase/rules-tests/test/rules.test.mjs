// Runs against the Firestore emulator: `firebase emulators:exec --only firestore "npm test"` (from firebase/).
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, it } from 'node:test';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import { deleteDoc, doc, getDoc, setDoc, Timestamp } from 'firebase/firestore';

const ITEM_ID = '6F9619FF-8B86-D011-B42D-00C04FC964FF';
let env;

const now = Timestamp.fromDate(new Date('2027-01-15T08:00:00Z'));

function pantryItem(overrides = {}) {
  return {
    id: ITEM_ID,
    normalizedName: 'süt',
    displayName: 'Süt',
    quantity: 2,
    unit: 'litre',
    category: 'sut_urunleri',
    source: 'manual',
    createdAt: now,
    updatedAt: now,
    ...overrides,
  };
}

function shoppingItem(overrides = {}) {
  return {
    id: ITEM_ID,
    normalizedName: 'ekmek',
    displayName: 'Ekmek',
    isChecked: false,
    source: 'manual',
    createdAt: now,
    updatedAt: now,
    ...overrides,
  };
}

const prefs = { allergies: ['gluten'], dislikedIngredients: ['patlıcan'], defaultServings: 2 };

const as = (uid) => env.authenticatedContext(uid).firestore();
const anon = () => env.unauthenticatedContext().firestore();

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-neyesem',
    firestore: { rules: readFileSync(new URL('../../firestore.rules', import.meta.url), 'utf8') },
  });
});

after(async () => env?.cleanup());

beforeEach(async () => env.clearFirestore());

describe('ownership', () => {
  it('lets a user write and read their own pantry', async () => {
    const ref = doc(as('alice'), `users/alice/inventory/${ITEM_ID}`);
    await assertSucceeds(setDoc(ref, pantryItem()));
    await assertSucceeds(getDoc(ref));
    await assertSucceeds(deleteDoc(ref));
  });

  it("blocks reading or writing someone else's data", async () => {
    await env.withSecurityRulesDisabled(async (ctx) => {
      await setDoc(doc(ctx.firestore(), `users/alice/inventory/${ITEM_ID}`), pantryItem());
    });
    await assertFails(getDoc(doc(as('mallory'), `users/alice/inventory/${ITEM_ID}`)));
    await assertFails(setDoc(doc(as('mallory'), `users/alice/inventory/${ITEM_ID}`), pantryItem()));
    await assertFails(deleteDoc(doc(as('mallory'), `users/alice/inventory/${ITEM_ID}`)));
  });

  it('blocks signed-out access', async () => {
    await assertFails(getDoc(doc(anon(), `users/alice/inventory/${ITEM_ID}`)));
    await assertFails(setDoc(doc(anon(), `users/alice/inventory/${ITEM_ID}`), pantryItem()));
  });

  it('blocks collections outside the known layout (old top-level paths included)', async () => {
    await assertFails(setDoc(doc(as('alice'), `items/${ITEM_ID}`), pantryItem()));
    await assertFails(setDoc(doc(as('alice'), `users/alice/secrets/x`), { a: 1 }));
    await assertFails(setDoc(doc(as('alice'), 'users/alice'), { a: 1 }));
  });
});

describe('pantry validation', () => {
  it('accepts an item without a quantity (never invent amounts)', async () => {
    const { quantity, unit, ...withoutAmount } = pantryItem();
    await assertSucceeds(setDoc(doc(as('alice'), `users/alice/inventory/${ITEM_ID}`), withoutAmount));
  });

  it('rejects an id that does not match the document id', async () => {
    await assertFails(setDoc(doc(as('alice'), `users/alice/inventory/${ITEM_ID}`), pantryItem({ id: 'other' })));
  });

  it('rejects unknown fields, empty or huge names and negative quantities', async () => {
    const ref = doc(as('alice'), `users/alice/inventory/${ITEM_ID}`);
    await assertFails(setDoc(ref, pantryItem({ isAdmin: true })));
    await assertFails(setDoc(ref, pantryItem({ displayName: '' })));
    await assertFails(setDoc(ref, pantryItem({ displayName: 'x'.repeat(201) })));
    await assertFails(setDoc(ref, pantryItem({ quantity: -1 })));
    await assertFails(setDoc(ref, pantryItem({ createdAt: 'yesterday' })));
  });

  it('accepts an expiry date and a storage place', async () => {
    const ref = doc(as('alice'), `users/alice/inventory/${ITEM_ID}`);
    await assertSucceeds(setDoc(ref, pantryItem({ expiresAt: now, storage: 'buzdolabi' })));
  });

  it('accepts "Tarih yok" (noExpiry) and rejects a non-boolean one', async () => {
    const ref = doc(as('alice'), `users/alice/inventory/${ITEM_ID}`);
    await assertSucceeds(setDoc(ref, pantryItem({ noExpiry: true, storage: 'dolap' })));
    await assertFails(setDoc(ref, pantryItem({ noExpiry: 'yes' })));
  });

  it('rejects a malformed expiry date or storage place', async () => {
    const ref = doc(as('alice'), `users/alice/inventory/${ITEM_ID}`);
    await assertFails(setDoc(ref, pantryItem({ expiresAt: 'tomorrow' })));
    await assertFails(setDoc(ref, pantryItem({ storage: 42 })));
    await assertFails(setDoc(ref, pantryItem({ storage: 'x'.repeat(41) })));
  });
});

describe('shopping validation', () => {
  it('accepts a valid item and requires a boolean isChecked', async () => {
    const ref = doc(as('alice'), `users/alice/shopping/${ITEM_ID}`);
    await assertSucceeds(setDoc(ref, shoppingItem({ recipeTitle: 'Menemen' })));
    await assertFails(setDoc(ref, shoppingItem({ isChecked: 'yes' })));
  });
});

describe('preferences', () => {
  it('accepts the preferences document', async () => {
    await assertSucceeds(setDoc(doc(as('alice'), 'users/alice/settings/preferences'), prefs));
  });

  it('rejects other settings documents and extra fields', async () => {
    await assertFails(setDoc(doc(as('alice'), 'users/alice/settings/other'), prefs));
    await assertFails(setDoc(doc(as('alice'), 'users/alice/settings/preferences'), { ...prefs, plan: 'premium' }));
  });
});
