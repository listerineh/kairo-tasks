# ADR 0002: Supabase as the backend

| | |
| --- | --- |
| **Status** | Accepted |
| **Date** | 2026-08 (V 01.01) |
| **Last reviewed** | 2026-12-29, V 02.08.00 |

## Context

Kairo needs auth (email, Google, Apple), a relational model with per-row access rules, realtime updates between friends, file storage and push triggers. It is built and run by a very small team on a free or low-cost tier.

## Decision

Use Supabase: Postgres with Row Level Security as the authorization layer, Auth, Realtime (Postgres changes), Storage and Edge Functions (Deno). Firebase is used only for Cloud Messaging.

## Consequences

- Authorization lives in SQL policies, reviewed with each migration ([migrations](../operations/migrations.md)); the app talks to PostgREST directly with no custom API server.
- Realtime and Storage come with the same auth, so sharing rules are written once.
- The free tier limits (500 MB database, 1 GB storage, 5 GB egress) shape decisions such as compressing photos on the device ([ADR 0006](0006-private-photo-bucket.md)).
- Vendor coupling to Supabase's client libraries; the repository layer keeps it out of domain and presentation.
