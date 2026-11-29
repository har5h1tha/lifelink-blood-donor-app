// LifeLink emergency notifier
// Watches Firestore for NEW Critical blood requests and sends a push
// notification to nearby, eligible donors.
// Run:  node index.js   (keep it running during the demo)

const admin = require('firebase-admin');
const serviceAccount = require('./serviceAccountKey.json'); // never commit this file

admin.initializeApp({ credential: admin.credential.cert(serviceAccount) });
const db = admin.firestore();

// Who can donate to a recipient: recipient group -> allowed donor groups
const COMPATIBLE_DONORS = {
  'A+': ['A+', 'A-', 'O+', 'O-'],
  'A-': ['A-', 'O-'],
  'B+': ['B+', 'B-', 'O+', 'O-'],
  'B-': ['B-', 'O-'],
  'AB+': ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'],
  'AB-': ['A-', 'B-', 'AB-', 'O-'],
  'O+': ['O+', 'O-'],
  'O-': ['O-'],
};
const COOLDOWN_DAYS = 90; // donors rest 90 days between donations
const MAX_RECIPIENTS = 200; // safety limit per request

async function notifyDonors(requestId, r) {
  const allowedGroups = COMPATIBLE_DONORS[r.bloodGroup] || [r.bloodGroup];
  const cutoff = Date.now() - COOLDOWN_DAYS * 24 * 60 * 60 * 1000;

  // Step 1: available donors in the same city (equality filters only, no index needed)
  const snap = await db.collection('users')
    .where('isAvailable', '==', true)
    .where('city', '==', r.city)
    .get();

  // Step 2: keep the eligible ones
  const uids = snap.docs
    .filter((d) => {
      const u = d.data();
      if (d.id === r.createdBy) return false; // not the person who asked
      if (!allowedGroups.includes(u.bloodGroup)) return false; // compatible group
      if (u.lastDonated && new Date(u.lastDonated).getTime() > cutoff) return false; // rested
      return true;
    })
    .map((d) => d.id)
    .slice(0, MAX_RECIPIENTS);

  if (uids.length === 0) {
    console.log(`[${requestId}] ${r.bloodGroup} in ${r.city}: no eligible donors`);
    return;
  }

  // Step 3: get the phone tokens of those donors
  const tokenDocs = await db.getAll(...uids.map((id) => db.collection('fcm_tokens').doc(id)));
  const entries = tokenDocs
    .filter((d) => d.exists)
    .map((d) => ({ uid: d.id, token: d.data().token }));

  if (entries.length === 0) {
    console.log(`[${requestId}] ${uids.length} eligible donors, but none has notifications on`);
    return;
  }

  // Step 4: send. Calm wording, no phone number, no patient details beyond the hospital.
  const res = await admin.messaging().sendEachForMulticast({
    tokens: entries.map((e) => e.token),
    notification: {
      title: `${r.bloodGroup} blood needed in ${r.city}`,
      body: `A patient at ${r.hospital} needs blood. Tap to see how you can help.`,
    },
    data: { requestId, type: 'emergency_request' },
    android: { priority: 'high' },
  });
  console.log(`[${requestId}] sent ${res.successCount}, failed ${res.failureCount}`);

  // Step 5: remove tokens that are no longer valid
  res.responses.forEach((resp, i) => {
    const code = resp.error && resp.error.code;
    if (code === 'messaging/registration-token-not-registered' ||
        code === 'messaging/invalid-registration-token') {
      db.collection('fcm_tokens').doc(entries[i].uid).delete();
    }
  });
}

// Watch open + Critical requests. The first snapshot holds the OLD requests,
// so we skip it and react only to new ones.
let first = true;
db.collection('requests')
  .where('status', '==', 'open')
  .where('urgency', '==', 'Critical')
  .onSnapshot(
    (snap) => {
      if (first) {
        first = false;
        console.log(`Watching for new Critical requests (${snap.size} existing ignored)...`);
        return;
      }
      snap.docChanges()
        .filter((c) => c.type === 'added')
        .forEach((c) => notifyDonors(c.doc.id, c.doc.data()).catch(console.error));
    },
    (err) => console.error('Listener error:', err)
  );
