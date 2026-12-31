# LuqOS

LuqOS is an early SaaS starter for service businesses. The first product slice is lead management: capture enquiries, track quote status, and keep a simple pipeline visible.

## Current status

The dashboard is an interactive product preview using sample data held in browser memory. Adding or updating a lead changes the current session only. Authentication, persistent database operations, billing, email delivery, and production automation are not connected yet. Do not use this preview to store real customer data.

## Requirements

- Node.js 22 or newer
- npm

## Run locally

```bash
cd luqos
npm install
npm run dev
```

Open http://localhost:3000.

## Verify

```bash
npm run typecheck
npm run build
```

## Database foundation

The initial multi-tenant schema is in `database/schema.sql`. It includes organizations, memberships, leads, customers, tasks, indexes, and row-level security policies. Review and test the policies in a Supabase staging project before connecting real data. The application does not currently connect to this schema.

## Planned implementation

1. Supabase authentication and organization onboarding.
2. Server-side, organization-scoped lead CRUD.
3. Customer profiles and follow-up task scheduling.
4. Quote generation and transactional email.
5. Stripe subscriptions, webhook verification, plan limits, cancellation, and billing portal.
6. Audit logs, export/deletion tools, backups, monitoring, and production security review.

## Deployment

The GitHub Actions workflow runs TypeScript checks and a production build on pushes and pull requests. Add a hosting provider and configure deployment secrets only after the production backend is implemented and reviewed.