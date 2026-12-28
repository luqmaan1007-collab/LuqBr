# Learny Firebase Spark setup

Firebase project: studio-1878630589-818dd
iOS bundle identifier: com.luqbr.learny

## Spark-only configuration

Keep the Firebase project on the Spark plan. This repository does not deploy Firebase Cloud Functions. Firebase Authentication (Email/Password), Cloud Firestore, Firestore rules/indexes and Firebase Cloud Messaging/APNs configuration can be used without upgrading to Blaze, subject to Firebase Spark quotas and feature limits.

1. Firebase Console → Authentication → Sign-in method → enable Email/Password.
2. Create the Firestore database.
3. Keep the project on Spark; do not enable billing for this setup.
4. Project settings → Cloud Messaging → upload the APNs authentication key (.p8), Key ID and Apple Team ID for the iOS app.
5. For automated moderator triage, create a dedicated Google service account with Firestore data read/write access. Store its JSON as the GitHub Actions secret FIREBASE_SERVICE_ACCOUNT. Never paste the key into chat or commit it.

## Deploy Spark-compatible Firestore configuration

The Learny Firebase workflow validates and deploys Firestore rules/indexes only. It also runs the scheduled moderator bots from GitHub Actions when FIREBASE_SERVICE_ACCOUNT is configured.

Manual deployment:

```sh
npm install --prefix DojoMaster/backend
npx firebase-tools deploy --project studio-1878630589-818dd --only firestore:rules,firestore:indexes
```

## Moderator bots

Two scheduled triage agents review profile reports in `moderationQueue`:
- SafetyBot prioritizes threats, harassment and hate-related reports.
- SpamBot prioritizes spam, scams and impersonation reports.

They label reports for human review and write a bot decision/priority. They do not automatically suspend accounts, delete profiles or punish users based on a single report. Moderators must review before enforcement. The bots run on GitHub Actions every 15 minutes; this is scheduled triage, not an always-on real-time service.

The iOS social user search includes a report-profile action. Firestore rules allow authenticated users to create constrained reports but prevent clients from reading, editing or deleting the moderation queue.

## Important backend limitation

The existing Learny social, wallet, progress and chess REST client still calls the previous Cloud Functions API. Removing Functions deployment does not automatically replace those API endpoints. A complete Spark-only migration of those features requires rewriting their operations to use Firestore client APIs and strict rules, or using a separately hosted backend. This commit makes Firebase deployment Spark-compatible and adds the moderator triage path; it does not claim that every existing REST feature has already been migrated.


## Spark-native iOS migration (current branch)

The iOS client now calls Firestore directly for:
- Profile read/update
- Lesson completion and progress history
- Wallet balance and jewel spending
- Friend lists/requests, follow/unfollow, profile search
- Chess rating and leaderboard reads

No Firebase Cloud Functions URL fallback is used. Firestore rules enforce owner-only progress, one-time lesson reward writes, wallet spending amounts, and authenticated social relationships.

Known Spark limitations:
- Firestore client writes cannot provide trusted server-side chess move validation or anti-cheat Elo settlement. Rated matchmaking, invitations, move submission, server-generated notifications and FCM sending remain disabled until a trusted backend is supplied. Do not treat client-only chess results as secure ratings.
- The moderator bots are scheduled GitHub Actions workers, not always-on Firebase services. They require the repository secret `FIREBASE_SERVICE_ACCOUNT`.
- Firebase Spark quotas and limits apply. No Blaze upgrade is part of this setup.
