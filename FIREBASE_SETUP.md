# Firebase setup for INKBOUND accounts

The game handles guest, Google and email sign-in plus cloud saves through Firebase
(`services/account.gd`). It needs one Firebase project. Fill in its details in
`services/firebase_config.json` and everything switches on. Until then, the game runs
with guest play only.

## 1. Create the project
1. Go to https://console.firebase.google.com and choose **Create a project**.
2. Name it `INKBOUND`. Google Analytics is optional (off is fine).

## 2. Register the apps
- **Android app**
  - Package name: `com.veyra.inkbound`
  - Debug signing SHA-1 (the phone test builds): `D3:79:A7:05:F5:11:0B:8F:E2:6C:02:01:1F:D5:F0:69:C8:DC:86:0C`
  - Debug SHA-256: `6E:72:82:72:5B:82:70:96:BA:B8:FD:25:7A:2F:AE:71:54:C4:FD:DB:95:1A:11:04:B7:9B:4D:86:E4:FA:ED:A7`
  - Add the release key's SHA-1 later, when the Play Store build is signed.
- **Web app** (nickname `inkbound-web`). This gives the API key the game uses.

## 3. Turn on sign-in methods
Go to Authentication, then Sign-in method, and enable:
- **Anonymous** (13+ guests who can upgrade later)
- **Email/Password**
- **Google**. After enabling it, open it again and copy the **Web client ID** (it ends in
  `.apps.googleusercontent.com`).

## 4. Create the Firestore database
1. Go to Firestore Database and choose **Create database**. Use production mode, location `asia-south1` (Mumbai).
2. Paste these rules under **Rules** and publish them. Each player can only read and write
   their own save. Leaderboard entries are public to read, but a player can only write
   their own, and only as name word indexes and numbers (no typed text):

```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {
    match /users/{uid} {
      allow read, write: if request.auth != null && request.auth.uid == uid;
    }
    match /scores/{uid} {
      allow read: if true;
      allow delete: if request.auth != null && request.auth.uid == uid;
      allow create, update: if request.auth != null && request.auth.uid == uid
        && request.resource.data.keys().hasOnly(['na', 'nb', 'avatar', 'level', 'inks', 'endless', 'updated'])
        && request.resource.data.na is int && request.resource.data.na >= 0 && request.resource.data.na < 64
        && request.resource.data.nb is int && request.resource.data.nb >= 0 && request.resource.data.nb < 64
        && request.resource.data.avatar is int && request.resource.data.avatar >= 0 && request.resource.data.avatar < 16
        && request.resource.data.level is int && request.resource.data.level >= 1
        && request.resource.data.inks is int && request.resource.data.inks >= 0
        && request.resource.data.endless is int && request.resource.data.endless >= 0
        && request.resource.data.updated is int;
    }
  }
}
```

## 5. Fill in the game config
Edit `services/firebase_config.json`:

```json
{
 "api_key": "<Web API key from Project settings > General>",
 "project_id": "<Project ID, e.g. inkbound-1234>",
 "web_client_id": "<Web client ID from step 3>"
}
```

Firebase web API keys aren't secret (they're meant to ship inside apps). The rules
above are what protect the data.

## Notes
- Players under 13 (from the first-launch age check) never get an online account.
  Their progress stays on the device.
- Google Play requires an in-app **account deletion** option. It's in Settings,
  under "Delete my account". Play also asks for a web link for deletion requests and a
  privacy policy. Both are needed before release.
- Google sign-in on the phone uses the InkGoogleSignIn Android plugin
  (`android_plugins/ink_google_sign_in`, built into `addons/ink_google_sign_in/bin` with
  `gradlew assemble`). Android exports use the Gradle build for it.
- Leaderboard scores are sent by the game itself, so a modified app could post fake
  numbers. Fine for now; server-side checks (Cloud Functions) would be the next step.
