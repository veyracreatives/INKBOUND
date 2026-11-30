// Server-side checks for INKBOUND's Google Play purchases.
//
// verifyPurchase (called by the game after a purchase and on every start): asks the
// Google Play Developer API whether a purchase token is real and active, then records it
// in entitlements/<uid> and sets the public VIP flag on scores/<uid>. The game can't set
// VIP itself once firestore.verified.rules is published.
// expireVip (every 6 hours): turns VIP off for subscriptions that have run out.
//
// Needs the Blaze plan, and the functions' service account added in the Play Console
// with "View financial data" (see STORE_SETUP.md).

const {onCall, HttpsError} = require("firebase-functions/v2/https");
const {onSchedule} = require("firebase-functions/v2/scheduler");
const {initializeApp} = require("firebase-admin/app");
const {getFirestore, FieldValue, Timestamp} = require("firebase-admin/firestore");
const {google} = require("googleapis");
const crypto = require("crypto");

initializeApp();
const db = getFirestore();

const PACKAGE = "com.veyra.inkbound";
const VIP_ID = "vip_monthly";
const LOOK_PREFIX = "look_";
const REGION = "asia-south1";
const ACTIVE = ["SUBSCRIPTION_STATE_ACTIVE", "SUBSCRIPTION_STATE_IN_GRACE_PERIOD"];

function playApi() {
  const auth = new google.auth.GoogleAuth({scopes: ["https://www.googleapis.com/auth/androidpublisher"]});
  return google.androidpublisher({version: "v3", auth});
}

exports.verifyPurchase = onCall({region: REGION}, async (req) => {
  if (!req.auth) throw new HttpsError("unauthenticated", "Sign in first.");
  const uid = req.auth.uid;
  const {productId, token} = req.data || {};
  if (typeof productId !== "string" || typeof token !== "string" || token.length > 4096) {
    throw new HttpsError("invalid-argument", "Missing purchase details.");
  }
  const api = playApi();

  if (productId === VIP_ID) {
    let sub;
    try {
      sub = (await api.purchases.subscriptionsv2.get({packageName: PACKAGE, token})).data;
    } catch (e) {
      throw new HttpsError("not-found", "Google Play doesn't know this purchase.");
    }
    const item = (sub.lineItems || []).find((li) => li.productId === VIP_ID);
    if (!item) throw new HttpsError("invalid-argument", "Not a VIP purchase.");
    await claimToken(token, uid);
    const until = item.expiryTime ? Timestamp.fromDate(new Date(item.expiryTime)) : null;
    const vip = ACTIVE.includes(sub.subscriptionState) && until !== null && until.toMillis() > Date.now();
    await setVip(uid, vip, until);
    return {vip, until: until ? until.toMillis() : 0};
  }

  if (!productId.startsWith(LOOK_PREFIX)) throw new HttpsError("invalid-argument", "Unknown product.");
  let buy;
  try {
    buy = (await api.purchases.products.get({packageName: PACKAGE, productId, token})).data;
  } catch (e) {
    throw new HttpsError("not-found", "Google Play doesn't know this purchase.");
  }
  if (buy.purchaseState !== 0) return {owned: false};
  await claimToken(token, uid);
  const look = productId.slice(LOOK_PREFIX.length);
  await db.collection("entitlements").doc(uid).set(
      {looks: FieldValue.arrayUnion(look), updated: FieldValue.serverTimestamp()}, {merge: true});
  return {owned: true, look};
});

// A purchase token belongs to the first game account that verifies it.
async function claimToken(token, uid) {
  const ref = db.collection("purchase_tokens").doc(crypto.createHash("sha256").update(token).digest("hex"));
  await db.runTransaction(async (tx) => {
    const snap = await tx.get(ref);
    if (snap.exists && snap.get("uid") !== uid) {
      throw new HttpsError("permission-denied", "This purchase belongs to another account.");
    }
    if (!snap.exists) tx.set(ref, {uid, at: FieldValue.serverTimestamp()});
  });
}

async function setVip(uid, vip, until) {
  await db.collection("entitlements").doc(uid).set(
      {vip, vip_until: until, updated: FieldValue.serverTimestamp()}, {merge: true});
  const score = db.collection("scores").doc(uid);
  if ((await score.get()).exists) await score.update({vip});
}

exports.expireVip = onSchedule({schedule: "every 6 hours", region: REGION}, async () => {
  const ended = await db.collection("entitlements").where("vip_until", "<", Timestamp.now()).get();
  for (const doc of ended.docs) {
    if (doc.get("vip") === true) await setVip(doc.id, false, doc.get("vip_until"));
  }
});
