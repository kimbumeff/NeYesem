'use strict';
const { initializeApp } = require('firebase-admin/app');
const { getFirestore } = require('firebase-admin/firestore');
const functions = require('firebase-functions/v1');

initializeApp();

// Run after Firebase Authentication confirms deletion. No client-callable reset.
exports.eraseDeletedAccountUsage = functions
  .runWith({ failurePolicy: true, maxInstances: 2, timeoutSeconds: 120 })
  .auth.user().onDelete(async ({ uid }) => {
    if (!uid || uid.includes('/') || uid === '.' || uid === '..') {
      throw new Error('Invalid account identifier');
    }
    const db = getFirestore();
    const usage = db.collection('users').doc(uid).collection('usage');
    for (;;) {
      const page = await usage.limit(400).select().get();
      if (page.empty) return;
      const batch = db.batch();
      for (const record of page.docs) batch.delete(record.ref);
      await batch.commit();
    }
  });
