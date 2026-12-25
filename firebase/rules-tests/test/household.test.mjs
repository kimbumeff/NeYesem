// Household ("Evim") rules. Runs against the Firestore emulator:
// `firebase emulators:exec --only firestore "npm test"` (from firebase/).
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, it } from 'node:test';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocFromServer,
  getDocs,
  serverTimestamp,
  setDoc,
  Timestamp,
  updateDoc,
  writeBatch,
} from 'firebase/firestore';

const HID = 'house1';
const OTHER_HID = 'house2';
const CODE = 'ABCD2345';
const NEW_CODE = 'WXYZ6789';
const OTHER_CODE = 'QRST2345';
const ITEM_ID = '6F9619FF-8B86-D011-B42D-00C04FC964FF';
const DAY_MS = 24 * 60 * 60 * 1000;

let env;

const as = (uid) => env.authenticatedContext(uid).firestore();
const anon = () => env.unauthenticatedContext().firestore();
const inDays = (days) => Timestamp.fromMillis(Date.now() + days * DAY_MS);
const fixed = Timestamp.fromDate(new Date('2027-01-15T08:00:00Z'));

function pantryItem(overrides = {}) {
  return {
    id: ITEM_ID,
    normalizedName: 'süt',
    displayName: 'Süt',
    quantity: 2,
    unit: 'litre',
    category: 'sut_urunleri',
    source: 'manual',
    createdAt: fixed,
    updatedAt: fixed,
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
    createdAt: fixed,
    updatedAt: fixed,
    ...overrides,
  };
}

function savedRecipe(overrides = {}) {
  return {
    id: ITEM_ID,
    recipe: { title: 'Menemen', ingredients: [], steps: ['Pişir'] },
    createdAt: fixed,
    updatedAt: fixed,
    ...overrides,
  };
}

// The app's create flow: household + owner membership + invite + pointer in one batch.
function createHouseholdBatch(db, uid, { hid = HID, code = CODE, expiresAt = inDays(7), name = 'Evimiz' } = {}) {
  const batch = writeBatch(db);
  batch.set(doc(db, `households/${hid}`), { name, ownerId: uid, inviteCode: code, createdAt: serverTimestamp() });
  batch.set(doc(db, `households/${hid}/members/${uid}`), {
    uid,
    displayName: 'Ayşe',
    role: 'owner',
    joinedAt: serverTimestamp(),
    inviteCode: code,
  });
  batch.set(doc(db, `invites/${code}`), {
    householdId: hid,
    createdBy: uid,
    createdAt: serverTimestamp(),
    expiresAt,
  });
  batch.set(doc(db, `users/${uid}/settings/household`), { householdId: hid });
  return batch;
}

// The app's join flow: membership + pointer in one batch.
function joinBatch(db, uid, { hid = HID, code = CODE, role = 'member', withPointer = true } = {}) {
  const batch = writeBatch(db);
  batch.set(doc(db, `households/${hid}/members/${uid}`), { uid, role, joinedAt: serverTimestamp(), inviteCode: code });
  if (withPointer) batch.set(doc(db, `users/${uid}/settings/household`), { householdId: hid });
  return batch;
}

function rotateBatch(db, uid, { hid = HID, oldCode = CODE, newCode = NEW_CODE } = {}) {
  const batch = writeBatch(db);
  batch.set(doc(db, `invites/${newCode}`), {
    householdId: hid,
    createdBy: uid,
    createdAt: serverTimestamp(),
    expiresAt: inDays(7),
  });
  batch.update(doc(db, `households/${hid}`), { inviteCode: newCode });
  batch.delete(doc(db, `invites/${oldCode}`));
  return batch;
}

/** alice owns HID; bob is a member. */
async function seedHouseholdWithMember() {
  await assertSucceeds(createHouseholdBatch(as('alice'), 'alice').commit());
  await assertSucceeds(joinBatch(as('bob'), 'bob').commit());
}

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

describe('creating a household', () => {
  it('lets a signed-in user create a household with membership, invite and pointer', async () => {
    await assertSucceeds(createHouseholdBatch(as('alice'), 'alice').commit());
    await assertSucceeds(getDoc(doc(as('alice'), `households/${HID}`)));
    await assertSucceeds(getDocs(collection(as('alice'), `households/${HID}/members`)));
    await assertSucceeds(getDoc(doc(as('alice'), 'users/alice/settings/household')));
  });

  it('rejects a household owned by someone else', async () => {
    const db = as('mallory');
    const batch = createHouseholdBatch(db, 'mallory');
    batch.set(doc(db, `households/${HID}`), {
      name: 'Evimiz',
      ownerId: 'alice',
      inviteCode: CODE,
      createdAt: serverTimestamp(),
    });
    await assertFails(batch.commit());
  });

  it('rejects a household without its invite, or with a malformed code', async () => {
    const db = as('alice');
    await assertFails(
      setDoc(doc(db, `households/${HID}`), { name: 'Evimiz', ownerId: 'alice', inviteCode: CODE, createdAt: serverTimestamp() })
    );
    await assertFails(createHouseholdBatch(db, 'alice', { code: 'ABCD0000' }).commit());
    await assertFails(createHouseholdBatch(db, 'alice', { code: 'abcd2345' }).commit());
  });

  it('rejects invites that live longer than a week (plus clock slack) or are already expired', async () => {
    await assertFails(createHouseholdBatch(as('alice'), 'alice', { expiresAt: inDays(30) }).commit());
    await assertFails(createHouseholdBatch(as('alice'), 'alice', { expiresAt: inDays(-1) }).commit());
  });

  it('rejects an empty or overly long name and unknown fields', async () => {
    await assertFails(createHouseholdBatch(as('alice'), 'alice', { name: '' }).commit());
    await assertFails(createHouseholdBatch(as('alice'), 'alice', { name: 'x'.repeat(61) }).commit());
    const db = as('alice');
    const batch = createHouseholdBatch(db, 'alice');
    batch.set(doc(db, `households/${HID}`), {
      name: 'Evimiz',
      ownerId: 'alice',
      inviteCode: CODE,
      createdAt: serverTimestamp(),
      plan: 'premium',
    });
    await assertFails(batch.commit());
  });

  it('blocks signed-out users', async () => {
    await assertFails(createHouseholdBatch(anon(), 'alice').commit());
  });
});

describe('joining with an invite code', () => {
  beforeEach(async () => {
    await assertSucceeds(createHouseholdBatch(as('alice'), 'alice').commit());
  });

  it('lets a user join with the current, unexpired code', async () => {
    await assertSucceeds(joinBatch(as('bob'), 'bob').commit());
    await assertSucceeds(getDoc(doc(as('bob'), `households/${HID}`)));
    await assertSucceeds(getDocs(collection(as('bob'), `households/${HID}/members`)));
  });

  it('rejects a code that does not exist', async () => {
    await assertFails(joinBatch(as('bob'), 'bob', { code: OTHER_CODE }).commit());
  });

  it("rejects another household's code", async () => {
    await assertSucceeds(createHouseholdBatch(as('carol'), 'carol', { hid: OTHER_HID, code: OTHER_CODE }).commit());
    await assertFails(joinBatch(as('bob'), 'bob', { code: OTHER_CODE }).commit());
  });

  it('rejects an expired invite', async () => {
    await seed({
      [`invites/${CODE}`]: { householdId: HID, createdBy: 'alice', createdAt: fixed, expiresAt: inDays(-1) },
    });
    await assertFails(joinBatch(as('bob'), 'bob').commit());
  });

  it('rejects an old code after rotation even if its invite still exists', async () => {
    await seed({
      [`invites/${NEW_CODE}`]: { householdId: HID, createdBy: 'alice', createdAt: fixed, expiresAt: inDays(7) },
    });
    await env.withSecurityRulesDisabled(async (ctx) => {
      await updateDoc(doc(ctx.firestore(), `households/${HID}`), { inviteCode: NEW_CODE });
    });
    await assertFails(joinBatch(as('bob'), 'bob', { code: CODE }).commit());
    await assertSucceeds(joinBatch(as('bob'), 'bob', { code: NEW_CODE }).commit());
  });

  it('rejects joining as owner, for someone else, or without pointing the pointer here', async () => {
    await assertFails(joinBatch(as('bob'), 'bob', { role: 'owner' }).commit());
    await assertFails(joinBatch(as('mallory'), 'bob').commit());
    await assertFails(joinBatch(as('bob'), 'bob', { withPointer: false }).commit());
  });

  it('rejects joining a second household while still a member of the first', async () => {
    await assertSucceeds(joinBatch(as('bob'), 'bob').commit());
    await assertSucceeds(createHouseholdBatch(as('carol'), 'carol', { hid: OTHER_HID, code: OTHER_CODE }).commit());
    await assertFails(joinBatch(as('bob'), 'bob', { hid: OTHER_HID, code: OTHER_CODE }).commit());
  });

  it('rejects editing a membership after joining', async () => {
    await assertSucceeds(joinBatch(as('bob'), 'bob').commit());
    await assertFails(updateDoc(doc(as('bob'), `households/${HID}/members/bob`), { role: 'owner' }));
  });
});

describe('invites', () => {
  beforeEach(async () => {
    await assertSucceeds(createHouseholdBatch(as('alice'), 'alice').commit());
  });

  it('can be looked up by any signed-in user but never listed', async () => {
    await assertSucceeds(getDoc(doc(as('stranger'), `invites/${CODE}`)));
    await assertSucceeds(getDoc(doc(as('stranger'), `invites/${OTHER_CODE}`)));
    await assertFails(getDocs(collection(as('stranger'), 'invites')));
    await assertFails(getDocs(collection(as('alice'), 'invites')));
    await assertFails(getDoc(doc(anon(), `invites/${CODE}`)));
  });

  it('cannot be created, changed or deleted by members or strangers', async () => {
    await assertSucceeds(joinBatch(as('bob'), 'bob').commit());
    await assertFails(
      setDoc(doc(as('bob'), `invites/${NEW_CODE}`), {
        householdId: HID,
        createdBy: 'bob',
        createdAt: serverTimestamp(),
        expiresAt: inDays(7),
      })
    );
    await assertFails(updateDoc(doc(as('alice'), `invites/${CODE}`), { expiresAt: inDays(8) }));
    await assertFails(deleteDoc(doc(as('bob'), `invites/${CODE}`)));
    await assertFails(deleteDoc(doc(as('stranger'), `invites/${CODE}`)));
  });
});

describe('shared kitchen', () => {
  beforeEach(seedHouseholdWithMember);

  for (const [kind, make] of [
    ['inventory', pantryItem],
    ['shopping', shoppingItem],
    ['recipes', savedRecipe],
  ]) {
    it(`lets members read and write ${kind}`, async () => {
      const path = `households/${HID}/${kind}/${ITEM_ID}`;
      await assertSucceeds(setDoc(doc(as('bob'), path), make()));
      await assertSucceeds(getDoc(doc(as('alice'), path)));
      await assertSucceeds(getDocs(collection(as('alice'), `households/${HID}/${kind}`)));
      await assertSucceeds(deleteDoc(doc(as('alice'), path)));
    });

    it(`blocks non-members from ${kind}`, async () => {
      const path = `households/${HID}/${kind}/${ITEM_ID}`;
      await seed({ [path]: make() });
      await assertFails(getDoc(doc(as('mallory'), path)));
      await assertFails(getDocs(collection(as('mallory'), `households/${HID}/${kind}`)));
      await assertFails(setDoc(doc(as('mallory'), path), make()));
      await assertFails(deleteDoc(doc(as('mallory'), path)));
      await assertFails(getDoc(doc(anon(), path)));
    });
  }

  it('applies the same validation as the personal kitchen', async () => {
    const db = as('bob');
    await assertFails(setDoc(doc(db, `households/${HID}/inventory/${ITEM_ID}`), pantryItem({ isAdmin: true })));
    await assertFails(setDoc(doc(db, `households/${HID}/inventory/${ITEM_ID}`), pantryItem({ id: 'other' })));
    await assertFails(setDoc(doc(db, `households/${HID}/shopping/${ITEM_ID}`), shoppingItem({ isChecked: 'yes' })));
    await assertFails(setDoc(doc(db, `households/${HID}/recipes/${ITEM_ID}`), savedRecipe({ extra: 1 })));
    await assertFails(setDoc(doc(db, `households/${HID}/secrets/x`), { a: 1 }));
  });

  it('accepts the "Tarih yok" freshness flag in the shared pantry', async () => {
    const path = `households/${HID}/inventory/${ITEM_ID}`;
    await assertSucceeds(setDoc(doc(as('bob'), path), pantryItem({ noExpiry: true, storage: 'dolap' })));
    await assertFails(setDoc(doc(as('bob'), path), pantryItem({ noExpiry: 1 })));
  });

  it('cuts a removed member off from the shared kitchen at once', async () => {
    const path = `households/${HID}/inventory/${ITEM_ID}`;
    await seed({ [path]: pantryItem() });
    await assertSucceeds(deleteDoc(doc(as('alice'), `households/${HID}/members/bob`)));
    await assertFails(getDoc(doc(as('bob'), path)));
    await assertFails(setDoc(doc(as('bob'), path), pantryItem()));
    await assertFails(deleteDoc(doc(as('bob'), path)));
  });

  it("keeps a member out of another household's kitchen", async () => {
    await assertSucceeds(createHouseholdBatch(as('carol'), 'carol', { hid: OTHER_HID, code: OTHER_CODE }).commit());
    const otherPath = `households/${OTHER_HID}/inventory/${ITEM_ID}`;
    await seed({ [otherPath]: pantryItem() });
    await assertFails(getDoc(doc(as('bob'), otherPath)));
    await assertFails(setDoc(doc(as('bob'), otherPath), pantryItem()));
  });

  it('blocks non-members from the household and its members', async () => {
    await assertFails(getDoc(doc(as('mallory'), `households/${HID}`)));
    await assertFails(getDocs(collection(as('mallory'), `households/${HID}/members`)));
    await assertFails(getDocs(collection(as('alice'), 'households')));
  });
});

describe('owner-only management', () => {
  beforeEach(seedHouseholdWithMember);

  it('lets the owner rotate the invite code', async () => {
    await assertSucceeds(rotateBatch(as('alice'), 'alice').commit());
    const household = await getDoc(doc(as('alice'), `households/${HID}`));
    if (household.data().inviteCode !== NEW_CODE) throw new Error('code was not rotated');
    await assertSucceeds(getDoc(doc(as('stranger'), `invites/${NEW_CODE}`)));
  });

  it('blocks members from rotating the code or editing the household', async () => {
    await assertFails(rotateBatch(as('bob'), 'bob').commit());
    await assertFails(updateDoc(doc(as('bob'), `households/${HID}`), { name: 'Benim evim' }));
  });

  it('blocks the owner from pointing the household at a code without an invite, or changing owner', async () => {
    await assertFails(updateDoc(doc(as('alice'), `households/${HID}`), { inviteCode: NEW_CODE }));
    await assertFails(updateDoc(doc(as('alice'), `households/${HID}`), { ownerId: 'bob' }));
    await assertSucceeds(updateDoc(doc(as('alice'), `households/${HID}`), { name: 'Yeni ad' }));
  });

  it('lets the owner remove a member, but not members each other or the owner', async () => {
    await assertSucceeds(joinBatch(as('carol'), 'carol').commit());
    await assertFails(deleteDoc(doc(as('bob'), `households/${HID}/members/carol`)));
    await assertFails(deleteDoc(doc(as('bob'), `households/${HID}/members/alice`)));
    await assertSucceeds(deleteDoc(doc(as('alice'), `households/${HID}/members/carol`)));
    await assertFails(getDoc(doc(as('carol'), `households/${HID}`)));
  });

  it('lets a removed member join another household (stale pointer is replaced)', async () => {
    await assertSucceeds(deleteDoc(doc(as('alice'), `households/${HID}/members/bob`)));
    await assertSucceeds(createHouseholdBatch(as('carol'), 'carol', { hid: OTHER_HID, code: OTHER_CODE }).commit());
    await assertSucceeds(joinBatch(as('bob'), 'bob', { hid: OTHER_HID, code: OTHER_CODE }).commit());
  });
});

describe('account deletion preflight', () => {
  it('confirms the personal kitchen from the server and rejects a different account', async () => {
    const db = as('bob');
    const own = await assertSucceeds(getDocFromServer(doc(db, 'users/bob/settings/household')));
    assert.equal(own.exists(), false);
    assert.equal(own.metadata.fromCache, false);
    await assertFails(getDocFromServer(doc(db, 'users/alice/settings/household')));
  });

  it('confirms departure while preserving the other household members and their pantry', async () => {
    await seedHouseholdWithMember();
    const owner = as('alice');
    const db = as('bob');
    const itemPath = 'households/' + HID + '/inventory/' + ITEM_ID;
    await assertSucceeds(setDoc(doc(owner, itemPath), pantryItem()));
    const pointer = doc(db, 'users/bob/settings/household');
    const before = await assertSucceeds(getDocFromServer(pointer));
    assert.equal(before.data().householdId, HID);
    const batch = writeBatch(db);
    batch.delete(doc(db, 'households/' + HID + '/members/bob'));
    batch.delete(pointer);
    await assertSucceeds(batch.commit());
    const after = await assertSucceeds(getDocFromServer(pointer));
    assert.equal(after.exists(), false);
    assert.equal(after.metadata.hasPendingWrites, false);
    assert.equal((await getDocFromServer(doc(owner, itemPath))).data().quantity, 2);
    await assertFails(getDocFromServer(doc(db, itemPath)));
  });

  it('can verify cleanup when the last owner closes the household', async () => {
    const db = as('alice');
    await assertSucceeds(createHouseholdBatch(db, 'alice').commit());
    const pointer = doc(db, 'users/alice/settings/household');
    assert.equal((await getDocFromServer(pointer)).data().householdId, HID);
    const batch = writeBatch(db);
    batch.delete(doc(db, 'invites/' + CODE));
    batch.delete(doc(db, 'households/' + HID + '/members/alice'));
    batch.delete(doc(db, 'households/' + HID));
    batch.delete(pointer);
    await assertSucceeds(batch.commit());
    const after = await assertSucceeds(getDocFromServer(pointer));
    assert.equal(after.exists(), false);
    assert.equal(after.metadata.fromCache, false);
  });
});

describe('leaving', () => {
  beforeEach(seedHouseholdWithMember);

  it('lets a member leave (membership + pointer) and lose access', async () => {
    const db = as('bob');
    const batch = writeBatch(db);
    batch.delete(doc(db, `households/${HID}/members/bob`));
    batch.delete(doc(db, 'users/bob/settings/household'));
    await assertSucceeds(batch.commit());
    await assertFails(getDoc(doc(db, `households/${HID}`)));
    await assertFails(getDocs(collection(db, `households/${HID}/inventory`)));
  });

  it('blocks the owner from dropping their membership while the household exists', async () => {
    await assertFails(deleteDoc(doc(as('alice'), `households/${HID}/members/alice`)));
  });

  it('blocks members from deleting the household', async () => {
    await assertFails(deleteDoc(doc(as('bob'), `households/${HID}`)));
  });

  it('lets a lone owner delete the household with its kitchen, invite and pointer', async () => {
    await assertSucceeds(deleteDoc(doc(as('alice'), `households/${HID}/members/bob`)));
    const db = as('alice');
    await assertSucceeds(setDoc(doc(db, `households/${HID}/inventory/${ITEM_ID}`), pantryItem()));
    await assertSucceeds(deleteDoc(doc(db, `households/${HID}/inventory/${ITEM_ID}`)));
    const batch = writeBatch(db);
    batch.delete(doc(db, `invites/${CODE}`));
    batch.delete(doc(db, `households/${HID}/members/alice`));
    batch.delete(doc(db, `households/${HID}`));
    batch.delete(doc(db, 'users/alice/settings/household'));
    await assertSucceeds(batch.commit());
  });
});

describe('household pointer', () => {
  beforeEach(seedHouseholdWithMember);

  it('is private to its user', async () => {
    await assertSucceeds(getDoc(doc(as('bob'), 'users/bob/settings/household')));
    await assertFails(getDoc(doc(as('alice'), 'users/bob/settings/household')));
    await assertFails(setDoc(doc(as('alice'), 'users/bob/settings/household'), { householdId: HID }));
    await assertFails(deleteDoc(doc(as('alice'), 'users/bob/settings/household')));
    await assertFails(getDoc(doc(anon(), 'users/bob/settings/household')));
  });

  it('can only name a household the user belongs to, with no extra fields', async () => {
    await assertFails(setDoc(doc(as('mallory'), 'users/mallory/settings/household'), { householdId: HID }));
    await assertFails(
      setDoc(doc(as('bob'), 'users/bob/settings/household'), { householdId: HID, role: 'owner' })
    );
    await assertSucceeds(setDoc(doc(as('bob'), 'users/bob/settings/household'), { householdId: HID }));
  });

  it('can always be deleted by its user', async () => {
    await assertSucceeds(deleteDoc(doc(as('bob'), 'users/bob/settings/household')));
  });
});
