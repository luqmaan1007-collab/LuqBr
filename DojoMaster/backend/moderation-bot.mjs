import { GoogleAuth } from "google-auth-library";
import nodemailer from "nodemailer";

const projectId = process.env.FIREBASE_PROJECT_ID || "studio-1878630589-818dd";
const rawCredentials = process.env.FIREBASE_SERVICE_ACCOUNT;
if (!rawCredentials) throw new Error("FIREBASE_SERVICE_ACCOUNT is required");
const credentials = JSON.parse(rawCredentials);
const auth = new GoogleAuth({ credentials, scopes: ["https://www.googleapis.com/auth/datastore"] });
const client = await auth.getClient();
const tokenResult = await client.getAccessToken();
const token = typeof tokenResult === "string" ? tokenResult : tokenResult.token;
if (!token) throw new Error("Could not obtain Google access token");
const base = `https://firestore.googleapis.com/v1/projects/${projectId}/databases/(default)/documents`;
const headers = { Authorization: `Bearer ${token}`, "Content-Type": "application/json" };
const mailConfig = process.env.SMTP_CREDENTIALS ? JSON.parse(process.env.SMTP_CREDENTIALS) : null;
const ownerEmail = process.env.OWNER_REVIEW_EMAIL || "luqmaan1007@hotmail.com";
const mailer = mailConfig?.host && mailConfig?.user && mailConfig?.pass
  ? nodemailer.createTransport({
      host: mailConfig.host,
      port: Number(mailConfig.port || 587),
      secure: Number(mailConfig.port || 587) === 465,
      auth: { user: mailConfig.user, pass: mailConfig.pass }
    })
  : null;

function field(value) {
  if (typeof value === "string") return { stringValue: value };
  if (typeof value === "boolean") return { booleanValue: value };
  if (typeof value === "number") return { integerValue: String(value) };
  return { nullValue: null };
}
function readString(fields, key) { return fields?.[key]?.stringValue || ""; }

function runSafetyBot(reason, targetName) {
  const text = `${reason} ${targetName}`.toLowerCase();
  const urgent = /\b(threat|kill|hurt|violence|harass|hate|slur|doxx|stalk)\b/.test(text);
  return {
    bot: "SafetyBot",
    priority: urgent || reason === "harassment" ? "high" : "normal",
    decision: urgent || reason === "harassment" ? "urgent_human_review" : "human_review",
    recommendation: urgent || reason === "harassment"
      ? "Owner should assess whether a temporary account restriction or ban is justified after reviewing evidence."
      : "No enforcement recommendation; review the report and context."
  };
}

function runSpamBot(reason, targetName) {
  const text = `${reason} ${targetName}`.toLowerCase();
  const spam = /\b(spam|scam|crypto giveaway|free money|impersonat|phishing)\b/.test(text);
  return {
    bot: "SpamBot",
    priority: spam || reason === "spam" || reason === "impersonation" ? "medium" : "normal",
    decision: spam || reason === "spam" || reason === "impersonation" ? "human_review" : "no_spam_signal",
    recommendation: spam || reason === "spam" || reason === "impersonation"
      ? "Owner should verify whether the account is spamming, scamming or impersonating someone before deciding on action."
      : "No spam enforcement recommendation."
  };
}

const query = {
  structuredQuery: {
    from: [{ collectionId: "moderationQueue" }],
    where: { fieldFilter: { field: { fieldPath: "status" }, op: "EQUAL", value: { stringValue: "pending" } } },
    limit: 50
  }
};
const response = await fetch(`${base}:runQuery`, { method: "POST", headers, body: JSON.stringify(query) });
if (!response.ok) throw new Error(`Firestore query failed: ${response.status} ${await response.text()}`);
const rows = await response.json();
rows.sort((a, b) => {
  const aTime = Date.parse(a.document?.fields?.createdAt?.timestampValue || "") || 0;
  const bTime = Date.parse(b.document?.fields?.createdAt?.timestampValue || "") || 0;
  return aTime - bTime;
});
let processed = 0;
let waitingForEmail = 0;

for (const row of rows) {
  const doc = row.document;
  if (!doc?.name) continue;
  const f = doc.fields || {};
  const targetName = readString(f, "targetName");
  const targetId = readString(f, "targetId");
  const reporterId = readString(f, "reporterId");
  const reason = readString(f, "reason");
  const safety = runSafetyBot(reason, targetName);
  const spam = runSpamBot(reason, targetName);
  const priority = safety.priority === "high" ? "high" : spam.priority === "medium" ? "medium" : "normal";
  const recommendations = [safety.recommendation, spam.recommendation];

  if (!mailer) {
    waitingForEmail++;
    console.warn("SMTP_CREDENTIALS is missing; leaving this report pending for owner review.");
    continue;
  }

  await mailer.sendMail({
    from: mailConfig.from || mailConfig.user,
    to: ownerEmail,
    subject: `Learny report requires human review: ${priority}`,
    text: [
      "A Learny user report requires your human review.",
      `Priority: ${priority}`,
      `Category: ${reason}`,
      `Reported profile: ${targetName}`,
      `Target user ID: ${targetId}`,
      `Reporter user ID: ${reporterId}`,
      `Report document: ${doc.name}`,
      "",
      "SafetyBot assessment:",
      `Priority: ${safety.priority}`,
      `Assessment: ${safety.decision}`,
      safety.recommendation,
      "",
      "SpamBot assessment:",
      `Priority: ${spam.priority}`,
      `Assessment: ${spam.decision}`,
      spam.recommendation,
      "",
      "No ban, suspension, deletion or other enforcement action has been taken. Only the owner can decide after reviewing the evidence."
    ].join("\n")
  });

  const patch = {
    fields: {
      status: field("triaged"),
      triageBot: field("SafetyBot+SpamBot"),
      botPriority: field(priority),
      safetyBotDecision: field(safety.decision),
      spamBotDecision: field(spam.decision),
      humanReviewEmail: field(ownerEmail),
      humanReviewEmailSent: field(true),
      botReviewedAt: { timestampValue: new Date().toISOString() }
    }
  };
  const url = new URL(doc.name, "https://firestore.googleapis.com/");
  for (const name of ["status", "triageBot", "botPriority", "safetyBotDecision", "spamBotDecision", "humanReviewEmail", "humanReviewEmailSent", "botReviewedAt"]) {
    url.searchParams.append("updateMask.fieldPaths", name);
  }
  const update = await fetch(url, { method: "PATCH", headers, body: JSON.stringify(patch) });
  if (!update.ok) throw new Error(`Failed to triage report: ${update.status} ${await update.text()}`);
  processed++;
}
console.log(`SafetyBot and SpamBot emailed the owner about ${processed} report(s); ${waitingForEmail} report(s) remain pending until SMTP is configured.`);
