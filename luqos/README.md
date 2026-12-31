# LuqOS

LuqOS is a SaaS workspace foundation for service businesses with account authentication, private organization data, lead management, and RevenueCat Web Billing.

## Included

- Supabase email/password sign-up and sign-in.
- Automatic private workspace and owner membership on new account creation.
- Supabase Row Level Security for organization-scoped leads, customers, and tasks.
- Persistent lead creation, listing, and status updates.
- RevenueCat Web SDK linked to the signed-in Supabase user ID.
- RevenueCat webhook endpoint that synchronizes the `luqos_pro` entitlement to a server-side subscription table.
- RevenueCat offering-driven pricing and hosted checkout.
- GitHub Actions type-check and production build workflow.

## Configure Supabase

1. Create a Supabase project.
2. Open SQL Editor and run `database/schema.sql`.
3. In Authentication → URL Configuration, set your site URL and add your local and deployed callback URLs.
4. In Authentication → Providers, enable Email.
5. Copy the project URL and anon/public key into `.env.local`.

## Configure RevenueCat and Stripe

LuqOS uses RevenueCat Web Billing with Stripe Billing. Create the products and prices in Stripe, connect Stripe to RevenueCat, import the products, map them to the `luqos_pro` entitlement, and add them to the current offering. Follow the setup guide in the LuqOS pricing screen or the instructions below.

Set the RevenueCat sandbox Web Billing public key in `NEXT_PUBLIC_RC_WEB_BILLING_KEY`. Configure a RevenueCat webhook to call `/api/revenuecat/webhook` and set its Authorization header to the exact value stored in `REVENUECAT_WEBHOOK_AUTHORIZATION`.

## Environment variables

Copy `.env.example` to `.env.local` and fill in:

- `NEXT_PUBLIC_SUPABASE_URL`
- `NEXT_PUBLIC_SUPABASE_ANON_KEY`
- `SUPABASE_SERVICE_ROLE_KEY` (server only; never expose in browser code)
- `NEXT_PUBLIC_RC_WEB_BILLING_KEY`
- `REVENUECAT_WEBHOOK_AUTHORIZATION`

Never expose Supabase service-role or RevenueCat secret keys through a `NEXT_PUBLIC_` variable.

## Run locally

```bash
cd luqos
cp .env.example .env.local
npm install
npm run dev
```

Open http://localhost:3000 and create an account. Existing users can sign in at /auth. Leads are stored in Supabase and scoped to the signed-in user's workspace by RLS.

## Important deployment steps

- Apply the SQL schema in the Supabase project before using sign-up or lead management.
- Add all environment variables to the hosting provider.
- Configure a RevenueCat webhook with a strong secret Authorization value.
- Test signup, email confirmation, sign-in, lead CRUD, checkout, renewal, cancellation, and expiration in sandbox/test mode.
- The webhook mirrors RevenueCat events into Supabase. Subscription-sensitive server endpoints must consult this server-owned table or verify RevenueCat server-side before granting paid-only operations. The current basic lead endpoints remain available to signed-in users and are not paywalled.
- Review RLS and webhook event handling before accepting live payments or production customer data.

## Verify

```bash
npm run typecheck
npm run build
```
