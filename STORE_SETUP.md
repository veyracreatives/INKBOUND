# Google Play purchases for INKBOUND (VIP and paid looks)

The game sells two kinds of things for real money through Google Play Billing
(`services/store.gd` + the `InkBilling` Android plugin in `android_plugins/ink_billing`):

- **VIP**: a monthly subscription. 2x ink to spend, and a golden profile badge,
  profile card and leaderboard row (with a crown) that every player can see.
- **Paid looks**: the shimmering shop items (Gold, Galaxy, Lava, Rainbow). Solid colors
  stay ink-only.

Prices are set in the Play Console, not in the game. The game shows whatever Play
returns, in the player's own currency.

Purchases only work once the app is installed **from Google Play** (internal testing is
enough). A build installed with adb shows the shop, but the buttons say the items aren't
available yet.

## 1. Payments profile
Play Console, then Settings, then Payments profile. This needs your legal/business details
and a bank account, so only the account owner can do it.

## 2. Upload a build to internal testing
1. Create the app in the Play Console (package `com.veyra.inkbound`), if it isn't there yet.
2. Make a release keystore and point the Android export preset at it (release signing).
3. Export an **Android App Bundle** (`gradle_build/export_format=1`) and upload it to
   **Testing, then Internal testing**. Add yourself (and testers) to the tester list.
4. Add the release key's SHA-1 to Firebase (Project settings, then your Android app) so
   Google sign-in keeps working in the Play build.

Play only lets you create in-app products after a build that includes the billing
library has been uploaded.

## 3. Create the products
**Monetize, then Products, then Subscriptions**
| Product ID | Base plan | Suggested price |
|---|---|---|
| `vip_monthly` | monthly, auto-renewing (any base plan ID, e.g. `monthly`) | ~$2.99 / ₹249 |

**Monetize, then Products, then In-app products** (all one-time, non-consumable)
| Product ID | Item | Suggested price |
|---|---|---|
| `look_inky_gold` | Golden Inky | ~$0.99 |
| `look_inky_galaxy` | Galaxy Inky | ~$1.49 |
| `look_inky_rainbow` | Rainbow Inky | ~$1.99 |
| `look_ribbon_gold` | Gold ribbon | ~$0.79 |
| `look_ribbon_lava` | Lava ribbon | ~$0.99 |
| `look_ribbon_rainbow` | Rainbow ribbon | ~$1.29 |
| `look_track_gold` | Gold Leaf track | ~$0.99 |
| `look_track_lava` | Lava track | ~$1.29 |
| `look_track_galaxy` | Galaxy track | ~$1.49 |
| `look_track_rainbow` | Rainbow track | ~$1.49 |

The IDs must match exactly. They come from `game/shop.gd` (`look_` + item id) and
`Store.VIP_ID`. Activate each product.

## 4. Test without being charged
Play Console, then Settings, then **License testing**: add the Gmail accounts that will
test. Those accounts get test cards ("always approves", "always declines") and test
subscriptions renew every few minutes.

## How it behaves
- Purchases are acknowledged right away, so Play doesn't refund them after 3 days.
- On every start and every return to the app, the game asks Play what's owned. VIP
  switches off by itself when the subscription ends, and paid looks come back after a
  reinstall.
- Purchases belong to the **Google Play account on the phone**.
- "Manage" on the VIP banner opens Play's subscription page, where players can cancel.

## 5. Server-side purchase checks (stops hacked apps faking VIP)
The code is ready: `functions/index.js` holds two Cloud Functions.
- **`verifyPurchase`** is called by the game after every purchase and on every start. It
  asks the Google Play Developer API whether the purchase is real, records it in
  `entitlements/<uid>`, and sets the public VIP flag on the leaderboard itself.
- **`expireVip`** runs every 6 hours and turns VIP off when a subscription has run out.

Each purchase belongs to the first game account that verifies it. To switch it on:
1. **Blaze plan.** Go to Firebase console, then Usage and billing, and upgrade. Add a budget
   alert (e.g. $5). At INKBOUND's size this should stay inside the free allowance.
2. **Google Play Android Developer API.** Turn it on in Google Cloud console for project
   `inkbound-94055` (APIs and services, then Library).
3. **Deploy the functions** (Node 20 and the Firebase CLI installed):
   ```
   firebase login
   cd functions
   npm install
   cd ..
   firebase deploy --only functions
   ```
4. **Let the functions read purchases.** Play Console, then Users and permissions, then
   invite `286143016975-compute@developer.gserviceaccount.com`. Give it "View financial
   data" and "Manage orders and subscriptions" for INKBOUND.
5. **Switch the game over.**
   - Publish `services/firestore.verified.rules` as the Firestore rules. After this, only the
     server can set VIP.
   - Set `"verify_purchases": true` in `services/firebase_config.json`.
   - Rebuild the game.

Until then, the game trusts Google Play's answer on the phone, as it does now.

## Still worth adding later
- **Real-time developer notifications** (Pub/Sub). Refunds would then switch VIP off right
  away, instead of at the next 6-hourly check.
- Google Play's Families policy applies because kids play the game. Keep the store
  honest and clear about what's bought, with no pressure tactics.
