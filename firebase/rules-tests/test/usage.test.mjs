// AI usage quota rules (users/{uid}/usage/{yyyy-MM}, users/{uid}/entitlements/current).
// Runs against the Firestore emulator: `firebase emulators:exec --only firestore "npm test"` (from firebase/).
// Limits mirror NeYesemCore UsageLimits.standard.
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, it } from 'node:test';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  deleteDoc,
  doc,
  getDoc,
  increment,
  runTransaction,
  serverTimestamp,
  setDoc,
  Timestamp,
  updateDoc,
  writeBatch,
} from 'firebase/firestore';

const DAY_MS = 24 * 60 * 60 * 1000;
let env;

const as = (uid) => env.authenticatedContext(uid).firestore();
const anon = () => env.unauthenticatedContext().firestore();
const inDays = (days) => Timestamp.fromMillis(Date.now() + days * DAY_MS);
const fixed = Timestamp.fromDate(new Date('2027-01-15T08:00:00Z'));

/** "yyyy-MM" of `date` in UTC, as the rules derive it from request.time. */
function period(date = new Date()) {
  return `${date.getUTCFullYear()}-${String(date.getUTCMonth() + 1).padStart(2, '0')}`;
}

function shiftedPeriod(months) {
  const now = new Date();
  return period(new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth() + months, 15)));
}

const usagePath = (uid, month = period()) => `users/${uid}/usage/${month}`;
const entitlementPath = (uid) => `users/${uid}/entitlements/current`;

/** Writes documents directly, bypassing the rules. */
async function seed(writes) {
  await env.withSecurityRulesDisabled(async (ctx) => {
    const db = ctx.firestore();
    for (const [path, data] of Object.entries(writes)) {
      await setDoc(doc(db, path), data);
    }
  });
}

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-neyesem',
    firestore: { rules: readFileSync(new URL('../../firestore.rules', import.meta.url), 'utf8') },
  });
});

after(async () => env?.cleanup());

beforeEach(async () => env.clearFirestore());

describe('usage counter: first use of the month', () => {
  it('lets the owner create the current month with one use', async () => {
    const ref = doc(as('alice'), usagePath('alice'));
    await assertSucceeds(setDoc(ref, { chef: 1, updatedAt: serverTimestamp() }));
    await assertSucceeds(getDoc(ref));
  });

  it('accepts a merge write with increment (what a first transaction write looks like)', async () => {
    const ref = doc(as('alice'), usagePath('alice'));
    await assertSucceeds(setDoc(ref, { photoScan: increment(1), updatedAt: serverTimestamp() }, { merge: true }));
  });

  it('rejects a first value other than 1', async () => {
    const ref = doc(as('alice'), usagePath('alice'));
    await assertFails(setDoc(ref, { chef: 0, updatedAt: serverTimestamp() }));
    await assertFails(setDoc(ref, { chef: 2, updatedAt: serverTimestamp() }));
    await assertFails(setDoc(ref, { chef: 1.5, updatedAt: serverTimestamp() }));
    await assertFails(setDoc(ref, { chef: '1', updatedAt: serverTimestamp() }));
  });

  it('rejects two features at once, unknown fields and a missing feature', async () => {
    const ref = doc(as('alice'), usagePath('alice'));
    await assertFails(setDoc(ref, { chef: 1, photoScan: 1, updatedAt: serverTimestamp() }));
    await assertFails(setDoc(ref, { chef: 1, plan: 'premium', updatedAt: serverTimestamp() }));
    await assertFails(setDoc(ref, { magic: 1, updatedAt: serverTimestamp() }));
    await assertFails(setDoc(ref, { updatedAt: serverTimestamp() }));
  });

  it('requires the server timestamp', async () => {
    const ref = doc(as('alice'), usagePath('alice'));
    await assertFails(setDoc(ref, { chef: 1 }));
    await assertFails(setDoc(ref, { chef: 1, updatedAt: Timestamp.now() }));
    await assertFails(setDoc(ref, { chef: 1, updatedAt: fixed }));
  });

  it('only accepts the current UTC month as the document id', async () => {
    const db = as('alice');
    const data = { chef: 1, updatedAt: serverTimestamp() };
    await assertFails(setDoc(doc(db, usagePath('alice', shiftedPeriod(-1))), data));
    await assertFails(setDoc(doc(db, usagePath('alice', shiftedPeriod(1))), data));
    await assertFails(setDoc(doc(db, usagePath('alice', shiftedPeriod(12))), data));
    const now = new Date();
    await assertFails(setDoc(doc(db, usagePath('alice', `${now.getUTCFullYear()}-${now.getUTCMonth() + 1}x`)), data));
    await assertFails(setDoc(doc(db, usagePath('alice', 'current')), data));
  });
});

describe('usage counter: increments', () => {
  beforeEach(async () => seed({ [usagePath('alice')]: { chef: 2, photoScan: 1, updatedAt: fixed } }));

  it('allows exactly +1 on one feature with the server timestamp', async () => {
    const ref = doc(as('alice'), usagePath('alice'));
    await assertSucceeds(updateDoc(ref, { chef: 3, updatedAt: serverTimestamp() }));
    await assertSucceeds(updateDoc(ref, { chefChat: increment(1), updatedAt: serverTimestamp() }));
    await assertSucceeds(updateDoc(ref, { receiptScan: 1, updatedAt: serverTimestamp() }));
  });

  it('allows the transaction the app runs (read, then set merge)', async () => {
    const db = as('alice');
    const ref = doc(db, usagePath('alice'));
    await assertSucceeds(
      runTransaction(db, async (tx) => {
        const snap = await tx.get(ref);
        const current = snap.exists() ? snap.data().chef ?? 0 : 0;
        tx.set(ref, { chef: current + 1, updatedAt: serverTimestamp() }, { merge: true });
      }),
    );
  });

  it('rejects skipping, decrementing, resetting or repeating a value', async () => {
    const ref = doc(as('alice'), usagePath('alice'));
    await assertFails(updateDoc(ref, { chef: 4, updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(ref, { chef: increment(2), updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(ref, { chef: 1, updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(ref, { chef: 0, updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(ref, { chef: 2, updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(ref, { receiptScan: 2, updatedAt: serverTimestamp() }));
  });

  it('rejects bumping two features in one write', async () => {
    const ref = doc(as('alice'), usagePath('alice'));
    await assertFails(updateDoc(ref, { chef: 3, photoScan: 2, updatedAt: serverTimestamp() }));
  });

  it('rejects removing a feature or overwriting the document', async () => {
    const ref = doc(as('alice'), usagePath('alice'));
    await assertFails(setDoc(ref, { chef: 3, updatedAt: serverTimestamp() }));
    await assertFails(setDoc(ref, { updatedAt: serverTimestamp() }, { merge: true }));
  });

  it('rejects a write without a fresh server timestamp', async () => {
    const ref = doc(as('alice'), usagePath('alice'));
    await assertFails(updateDoc(ref, { chef: 3 }));
    await assertFails(updateDoc(ref, { chef: 3, updatedAt: Timestamp.now() }));
  });

  it('never lets the client delete (reset) a counter', async () => {
    await assertFails(deleteDoc(doc(as('alice'), usagePath('alice'))));
  });
});

describe('usage counter: ownership', () => {
  beforeEach(async () => seed({ [usagePath('alice')]: { chef: 1, updatedAt: fixed } }));

  it("blocks reading or bumping someone else's counter", async () => {
    await assertFails(getDoc(doc(as('mallory'), usagePath('alice'))));
    await assertFails(updateDoc(doc(as('mallory'), usagePath('alice')), { chef: 2, updatedAt: serverTimestamp() }));
    await assertFails(setDoc(doc(as('mallory'), usagePath('bob')), { chef: 1, updatedAt: serverTimestamp() }));
  });

  it('blocks signed-out access', async () => {
    await assertFails(getDoc(doc(anon(), usagePath('alice'))));
    await assertFails(setDoc(doc(anon(), usagePath('bob')), { chef: 1, updatedAt: serverTimestamp() }));
  });
});

describe('usage counter: free limits (UsageLimits.standard)', () => {
  const free = { photoScan: 5, chef: 3, receiptScan: 5, recipeImport: 3, mealPlan: 1, chefChat: 10, dishAnalysis: 5 };

  for (const [feature, limit] of Object.entries(free)) {
    it(`allows ${feature} up to ${limit} and blocks use ${limit + 1}`, async () => {
      await seed({ [usagePath('alice')]: { [feature]: limit - 1, updatedAt: fixed } });
      const ref = doc(as('alice'), usagePath('alice'));
      await assertSucceeds(updateDoc(ref, { [feature]: limit, updatedAt: serverTimestamp() }));
      await assertFails(updateDoc(ref, { [feature]: limit + 1, updatedAt: serverTimestamp() }));
    });
  }

  it('blocks a free user at the limit even after a reinstall (the count lives on the server)', async () => {
    await seed({ [usagePath('alice')]: { mealPlan: 1, updatedAt: fixed } });
    const db = as('alice');
    const ref = doc(db, usagePath('alice'));
    await assertFails(
      runTransaction(db, async (tx) => {
        const snap = await tx.get(ref);
        tx.set(ref, { mealPlan: snap.data().mealPlan + 1, updatedAt: serverTimestamp() }, { merge: true });
      }),
    );
  });
});

describe('usage counter: shared vision allowance', () => {
  it('caps photo scan, receipt scan and dish analysis together for free users', async () => {
    await seed({ [usagePath('alice')]: { photoScan: 2, receiptScan: 1, dishAnalysis: 1, updatedAt: fixed } });
    const ref = doc(as('alice'), usagePath('alice'));
    await assertSucceeds(updateDoc(ref, { receiptScan: 2, updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(ref, { photoScan: 3, updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(ref, { dishAnalysis: 2, updatedAt: serverTimestamp() }));
    // Text features keep their own allowance.
    await assertSucceeds(updateDoc(ref, { chef: 1, updatedAt: serverTimestamp() }));
  });

  it('caps the pool at the premium limit for subscribers', async () => {
    await seed({
      [entitlementPath('alice')]: { premiumUntil: inDays(10), updatedAt: fixed },
      [usagePath('alice')]: { photoScan: 20, receiptScan: 10, dishAnalysis: 9, updatedAt: fixed },
    });
    const ref = doc(as('alice'), usagePath('alice'));
    await assertSucceeds(updateDoc(ref, { dishAnalysis: 10, updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(ref, { photoScan: 21, updatedAt: serverTimestamp() }));
  });
});

describe('usage counter: premium fair-use cap', () => {
  it('lifts the cap while the premium marker is active', async () => {
    await seed({
      [entitlementPath('alice')]: { premiumUntil: inDays(10), updatedAt: fixed },
      [usagePath('alice')]: { chef: 3, updatedAt: fixed },
    });
    await assertSucceeds(updateDoc(doc(as('alice'), usagePath('alice')), { chef: 4, updatedAt: serverTimestamp() }));
  });

  it('still blocks premium users at the premium cap', async () => {
    await seed({
      [entitlementPath('alice')]: { premiumUntil: inDays(10), updatedAt: fixed },
      [usagePath('alice')]: { chef: 99, mealPlan: 8, updatedAt: fixed },
    });
    const ref = doc(as('alice'), usagePath('alice'));
    await assertSucceeds(updateDoc(ref, { chef: 100, updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(ref, { chef: 101, updatedAt: serverTimestamp() }));
    await assertFails(updateDoc(ref, { mealPlan: 9, updatedAt: serverTimestamp() }));
  });

  it('falls back to the free limit once the marker has expired', async () => {
    await seed({
      [entitlementPath('alice')]: { premiumUntil: inDays(-1), updatedAt: fixed },
      [usagePath('alice')]: { chef: 3, updatedAt: fixed },
    });
    await assertFails(updateDoc(doc(as('alice'), usagePath('alice')), { chef: 4, updatedAt: serverTimestamp() }));
  });

  it("ignores someone else's premium marker", async () => {
    await seed({
      [entitlementPath('bob')]: { premiumUntil: inDays(10), updatedAt: fixed },
      [usagePath('alice')]: { chef: 3, updatedAt: fixed },
    });
    await assertFails(updateDoc(doc(as('alice'), usagePath('alice')), { chef: 4, updatedAt: serverTimestamp() }));
  });

  it('accepts the marker and the bump in the same atomic write', async () => {
    await seed({ [usagePath('alice')]: { chef: 3, updatedAt: fixed } });
    const db = as('alice');
    const batch = writeBatch(db);
    batch.set(doc(db, entitlementPath('alice')), { premiumUntil: inDays(30), productId: 'premium.monthly', updatedAt: serverTimestamp() });
    batch.set(doc(db, usagePath('alice')), { chef: 4, updatedAt: serverTimestamp() }, { merge: true });
    await assertSucceeds(batch.commit());
  });
});

describe('premium marker', () => {
  const marker = (overrides = {}) => ({ premiumUntil: inDays(30), updatedAt: serverTimestamp(), ...overrides });

  it('lets the owner set it up to 32 days ahead and read or delete it', async () => {
    const ref = doc(as('alice'), entitlementPath('alice'));
    await assertSucceeds(setDoc(ref, marker({ productId: 'premium.yearly' })));
    await assertSucceeds(setDoc(ref, marker({ premiumUntil: inDays(31.9) })));
    await assertSucceeds(getDoc(ref));
    await assertSucceeds(deleteDoc(ref));
  });

  it('rejects markers too far ahead, in the past or malformed', async () => {
    const ref = doc(as('alice'), entitlementPath('alice'));
    await assertFails(setDoc(ref, marker({ premiumUntil: inDays(33) })));
    await assertFails(setDoc(ref, marker({ premiumUntil: inDays(365) })));
    await assertFails(setDoc(ref, marker({ premiumUntil: inDays(-1) })));
    await assertFails(setDoc(ref, marker({ premiumUntil: 'forever' })));
    await assertFails(setDoc(ref, marker({ updatedAt: Timestamp.now() })));
    await assertFails(setDoc(ref, marker({ tier: 'premium' })));
    await assertFails(setDoc(ref, marker({ productId: '' })));
  });

  it('only allows the single "current" marker document', async () => {
    await assertFails(setDoc(doc(as('alice'), 'users/alice/entitlements/other'), marker()));
  });

  it("blocks reading or writing someone else's marker", async () => {
    await assertFails(setDoc(doc(as('mallory'), entitlementPath('alice')), marker()));
    await assertFails(getDoc(doc(as('mallory'), entitlementPath('alice'))));
    await assertFails(setDoc(doc(anon(), entitlementPath('alice')), marker()));
  });
});
