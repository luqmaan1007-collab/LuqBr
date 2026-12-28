# Learny Firebase setup

Firebase project: studio-1878630589-818dd
iOS bundle identifier: com.luqbr.learny

## One-time Firebase Console setup

1. Open the project in Firebase Console.
2. Authentication → Sign-in method → enable Email/Password.
3. Build → Firestore Database → create the database in production mode.
4. Upgrade the project to the Blaze plan so Cloud Functions can be deployed.
5. Project settings → Cloud Messaging → upload the APNs authentication key for the iOS app.
6. In Google Cloud IAM, create a service account for GitHub Actions with Cloud Functions deployment, Firestore rules/indexes deployment, and service-account impersonation permissions.
7. Copy its JSON key into GitHub repository Settings → Secrets and variables → Actions as FIREBASE_SERVICE_ACCOUNT. Do not paste the key into chat or commit it.

## Deploy

The Firebase workflow runs automatically when Firebase backend files change. It first runs the Node syntax check. It deploys the Cloud Function, Firestore rules and indexes only when FIREBASE_SERVICE_ACCOUNT is configured.

Manual local deployment from the repository root:

\`\`\`sh
npm install --prefix DojoMaster/backend/functions
npm run --prefix DojoMaster/backend/functions check
npx firebase-tools deploy --project studio-1878630589-818dd --only functions,firestore:rules,firestore:indexes
\`\`\`

API health endpoint:

https://us-central1-studio-1878630589-818dd.cloudfunctions.net/learnyApi/health

## What the backend stores

Firebase Auth owns account credentials. Firestore stores profile, completed lessons, activity, jewels, friends, followers, notifications, FCM device registrations, chess ratings, global matchmaking queue, chess matches and invitations. The Cloud Function verifies Firebase ID tokens and owns sensitive writes. Firestore rules allow a player to read only their own private profile and chess matches in which they participate.

## iOS push notifications

The app requests notification permission and registers its FCM token. APNs delivery is not active until the APNs key is uploaded in Firebase Console. The Apple Developer App ID must also have Push Notifications enabled, and the provisioning profile used for signed IPAs must include the push entitlement.
