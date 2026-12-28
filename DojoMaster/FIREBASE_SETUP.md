# Learny Firebase Spark setup

Firebase project: studio-1878630589-818dd
iOS bundle identifier: com.luqbr.learny

## Spark-only configuration

Keep the Firebase project on the Spark plan. This repository does not deploy Firebase Cloud Functions. Firebase Authentication (Email/Password), Cloud Firestore, Firestore rules/indexes and Firebase Cloud Messaging/APNs configuration can be used without upgrading to Blaze, subject to Firebase Spark quotas and feature limits.

1. Firebase Console → Authentication → Sign-in method → enable Email/Password.
2. Create the Firestore database.
3. Keep the project on Spark; do not enable billing for this setup.
4. Project settings → Cloud Messaging → upload the APNs authentication key (.p8), Key ID and Apple Team ID for the iOS app.
5. For automated moderator triage and Firestore deployment, create a dedicated Google service account. Store its JSON as the GitHub Actions secret FIREBASE_SERVICE_ACCOUNT. Never paste the key into chat or commit it.

## Owner email for human review

New profile reports are stored in the private Firestore moderation queue. On the scheduled worker run, SafetyBot and SpamBot classify the report, email the report details to luqmaan1007@hotmail.com, and only then mark it triaged. The bots do not ban users or take enforcement action. If SMTP is not configured, reports stay pending and are not marked as reviewed.

Add these GitHub Actions repository secrets:
- SMTP_HOST: your email provider's SMTP hostname.
- SMTP_PORT: usually 587 for STARTTLS or 465 for implicit TLS.
- SMTP_USER: SMTP login.
- SMTP_PASS: SMTP password or provider app-password.
- SMTP_FROM: verified sender address (optional; defaults to SMTP_USER).
- FIREBASE_SERVICE_ACCOUNT: service-account JSON used to read/update the private moderation queue.

The destination is fixed in the workflow to luqmaan1007@hotmail.com. Do not put SMTP credentials or service-account JSON in source code. The workflow runs on its 15-minute schedule or when manually dispatched. A report email is sent when the bot worker processes a pending report.

## Deploy Spark-compatible Firestore configuration

The Learny Firebase workflow validates and deploys Firestore rules/indexes only. It also runs the scheduled moderator bots from GitHub Actions when FIREBASE_SERVICE_ACCOUNT is configured.

Manual deployment:

```sh
npm install --prefix DojoMaster/backend
npx firebase-tools deploy --project studio-1878630589-818dd --only firestore:rules,firestore:indexes
```

## Moderator bots

Two scheduled triage agents review profile reports in moderationQueue:
- SafetyBot prioritizes threats, harassment and hate-related reports.
- SpamBot prioritizes spam, scams and impersonation reports.

They classify reports for human review and send the report to the owner. They do not automatically suspend accounts, delete profiles or punish users based on a single report. The bots run on GitHub Actions every 15 minutes; this is scheduled triage, not an always-on real-time service.

## Spark migration status

Migrated to direct Firestore client operations:
- Profile read/update and public username profiles
- Lesson completion, progress history and one-time jewel rewards
- Wallet balance, fixed-price spending and friend-to-friend jewel transfers
- Friend requests, friend lists, followers/following and username search
- Chess rating and leaderboard reads, plus read-only access to existing matches

Not available on Spark-only:
- Global matchmaking
- Live online chess move submission and trusted check/checkmate validation
- Secure server-side Elo settlement
- Server-generated notifications and FCM push sending

Firestore client writes cannot provide trusted server-side chess move validation or anti-cheat Elo settlement. A separate always-on trusted backend is required before rated matchmaking and online rated friend matches can be enabled safely. Client-only game results must never update Elo. The current branch keeps these features disabled rather than allowing players to forge results.

## Chess rules and game modes

For online games, the trusted server must enforce legal moves, clocks, resignation, timeout, checkmate, stalemate, threefold repetition and the 50-move rule. A friendly friend match must never change Elo. Rated friend matches and global matchmaking may change Elo only after the server verifies the final result. Bot play should be local and must not affect the online rating unless a server-side policy explicitly supports bot ratings.
