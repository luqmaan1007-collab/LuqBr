# Learny backend

## Firebase Spark services

The Firebase project is intended to remain on Spark. The Firebase deployment workflow publishes Firestore rules and indexes only; it does not deploy Cloud Functions. Authentication and Firestore remain the Firebase data services. APNs setup is handled in Firebase Console by uploading the Apple .p8 authentication key.

## Moderator bots

The scheduled GitHub Actions moderator worker uses a dedicated service account to inspect `moderationQueue`. SafetyBot and SpamBot classify reports and add priority/triage metadata for human review. They do not automatically ban users or delete data. Configure the repository secret `FIREBASE_SERVICE_ACCOUNT`; do not commit service-account JSON.

## Legacy API

The previous Cloud Functions API and the older PostgreSQL/Render API are retained as legacy implementation references. The current iOS REST client still contains calls to the Cloud Functions API. A full Spark-only migration of wallet, progress, social graph and chess endpoints is separate work and must be completed before those online features can operate without Cloud Functions.
