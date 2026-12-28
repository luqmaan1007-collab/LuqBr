# Learny Firebase backend

Learny uses Firebase Authentication, Cloud Firestore, Cloud Functions (2nd gen) and Firebase Cloud Messaging. The iOS app signs users in directly with Firebase Auth and sends a Firebase ID token to the HTTPS API function. Cloud Functions verify every token and perform wallet, progress, friendship, follower, notification and chess operations using the Admin SDK. Clients cannot directly write rewards, friendship records, notifications, FCM tokens or chess state.

## Firebase project setup

The iOS build validates GoogleService-Info.plist for bundle ID com.luqbr.learny and Firebase project studio-1878630589-818dd. The repository Firebase config targets that project.

1. In Firebase Console, enable Authentication → Sign-in method → Email/Password.
2. Create the Cloud Firestore database.
3. Switch the project to the Blaze plan. Cloud Functions deployment requires billing.
4. In Project settings → Cloud Messaging, upload the APNs authentication key (.p8), Key ID and Apple Team ID for com.luqbr.learny.
5. Create a dedicated deploy service account with permission to deploy Cloud Functions and manage Firestore rules/indexes.

## Deploy from the repository root

\`\`\`sh
npm install --prefix DojoMaster/backend/functions
npm run --prefix DojoMaster/backend/functions check
firebase deploy --project studio-1878630589-818dd --only functions,firestore:rules,firestore:indexes
\`\`\`

API URL: https://us-central1-studio-1878630589-818dd.cloudfunctions.net/learnyApi
Health check: https://us-central1-studio-1878630589-818dd.cloudfunctions.net/learnyApi/health

The iOS client derives the function URL from FirebaseApp's project ID. FIREBASE_FUNCTIONS_URL can override it if the function is deployed under a different URL.

## GitHub Actions

Add an Actions repository secret named FIREBASE_SERVICE_ACCOUNT containing the JSON for the dedicated Firebase deploy service account. Never commit this JSON. The Learny Firebase backend workflow validates the functions and deploys Cloud Functions plus Firestore rules/indexes when this secret exists. If it is absent, validation runs but deployment is skipped.

## Data model

- users/{uid}: profile, email, avatar and selected courses.
- users/{uid}/completedLessons and dailyActivity: server-written progress and streak activity.
- users/{uid}/notifications and devices: notifications and FCM tokens.
- wallets/{uid}: server-controlled jewel balance.
- friendRequests, friendships and follows: social graph.
- chessRatings, chessQueue and chessMatches: worldwide ELO matchmaking and match state.
- chessInvitations and jewelTransfers: friend challenges and transfer history.

Firestore rules deny client writes to economy, progress, social graph, notifications, devices and chess collections. All mutations use authenticated Cloud Functions.

## Supported API

The function exposes the app's REST endpoints for profile, progress, saved videos, wallet, friends, search, followers/following, notifications, FCM token registration, chess rating, global matchmaking, invitations, matches and legal moves. Every endpoint except /health requires Authorization: Bearer <Firebase ID token>.

Global matchmaking uses one worldwide queue and a rating window that expands with wait time up to ±300 ELO. Chess moves are validated server-side with chess.js. Match state is stored in Firestore; the iOS app refreshes the match over HTTPS.

## Push notifications

The app registers its FCM token after permission is granted and login. Upload the APNs key in Firebase Console to deliver notifications to iOS devices. Keep service-account JSON and APNs private keys out of the app bundle and repository.

## Legacy migration

The previous PostgreSQL/Render API remains under DojoMaster/backend/src for rollback reference. The Learny iOS client no longer uses its JWT sessions or Render URL. Do not treat Render/PostgreSQL and Firestore as simultaneous sources of truth.
