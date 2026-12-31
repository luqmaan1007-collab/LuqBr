# LuqOS

LuqOS is an early SaaS workspace for service businesses. The current preview includes an interactive lead-management UI and a RevenueCat Web Billing subscription page.

## Current implementation status

- Interactive dashboard and sample lead management.
- Initial multi-tenant Supabase SQL schema.
- RevenueCat Web SDK initialization using a persistent anonymous browser App User ID.
- RevenueCat offering and package loading.
- Hosted RevenueCat checkout for configured packages.
- Client-side display of the `luqos_pro` entitlement.
- GitHub Actions type-check and production build workflow.

The dashboard's lead data is still sample data held in browser memory. Authentication, persistent lead CRUD, organization billing ownership, server-side subscription enforcement, webhook synchronization, and production deployment are not implemented. Do not use this preview to store real customer data or accept live payments yet.

## Requirements

- Node.js 22 or newer
- npm

## Run locally

```bash
cd luqos
cp .env.example .env.local
npm install
npm run dev
```

Open http://localhost:3000 and choose Plans & billing from the dashboard.

## RevenueCat setup

LuqOS uses the RevenueCat Web SDK. For a business-to-business SaaS, configure RevenueCat's **Stripe Billing integration** rather than RevenueCat Billing's own billing engine: RevenueCat's documentation currently notes that RevenueCat Billing does not support selling to businesses. Stripe Billing products are created in Stripe and imported into RevenueCat.

1. Create a RevenueCat project and add a Web Billing configuration.
2. Connect Stripe and choose the Stripe Billing integration.
3. Create monthly subscription products in Stripe for your intended plans.
4. Import those products into RevenueCat.
5. Create an entitlement with the exact identifier `luqos_pro`.
6. Attach the subscription products to that entitlement.
7. Add the products to the current/default offering.
8. Copy the RevenueCat Web Billing **sandbox public key** (starts with `rcb_sb_`) into `NEXT_PUBLIC_RC_WEB_BILLING_KEY` in your local `.env.local`.
9. Use the RevenueCat sandbox and Stripe test mode to complete test checkouts.
10. Add the production Web Billing public key to the hosting provider's environment settings only after end-to-end testing.

Do not put RevenueCat secret API keys or Stripe secret keys in any `NEXT_PUBLIC_` variable or browser code.

The app currently generates and stores an anonymous RevenueCat App User ID in the browser so the checkout can be exercised before authentication exists. This is a development bridge only. Before a public SaaS launch, implement Supabase authentication and use the stable authenticated user or organization billing-owner ID as the RevenueCat App User ID. Add server-side webhook synchronization and enforce subscription entitlements on server-side data access; client-side entitlement checks alone are not a security boundary.

## Verify

```bash
npm run typecheck
npm run build
```

## Database foundation

The initial multi-tenant schema is in `database/schema.sql`. It includes organizations, memberships, leads, customers, tasks, indexes, and row-level security policies. Review and test the policies in a Supabase staging project before connecting real data.

## GitHub Actions

The workflow runs TypeScript checks and a production build on pushes and pull requests. Add hosting-provider deployment only after authentication, persistent data, server-side billing enforcement, and production security review are complete.