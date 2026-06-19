# Task ID: 6 — Subagent B (Next.js setup UI)

## Task
Add Supabase setup UI + API routes for table creation in the Next.js Roulette AI Predictor project.

## What I Did

### Files Created

1. **`/home/z/my-project/src/app/api/setup-supabase/route.ts`**
   - `GET` handler: proxies `http://localhost:3030/api/supabase-status` from the Python xgboost-service. Returns `{connected: true, ...payload}` on success, or `{connected: false, message}` with HTTP 502/503 on failure (5-second timeout).
   - `POST` handler: accepts `{ dbPassword }` body and forwards it to `http://localhost:3030/api/setup-tables` as `{"db_password": dbPassword}`. 30-second timeout (table creation can take a while since the service tries 5 pooler regions). Returns the upstream JSON payload on success.
   - `export const dynamic = 'force-dynamic'` and `export const runtime = 'nodejs'` set.
   - Server-side fetch hits `localhost:3030` directly (no XTransformPort needed since this is server-side, not client-facing).

2. **`/home/z/my-project/src/app/api/supabase-sql/route.ts`**
   - `GET` handler: reads `/home/z/my-project/supabase-schema.sql` from disk and returns it as `text/plain; charset=utf-8`.
   - Frontend fetches this and writes it to the clipboard via `navigator.clipboard.writeText()`.
   - Falls back to `document.execCommand('copy')` via a hidden textarea for non-secure contexts.

### Files Modified

3. **`/home/z/my-project/src/app/page.tsx`** (surgical edits only — no rewrite)
   - **Imports**: Added `Input`, `Label`, `Alert`, `AlertTitle`, `AlertDescription`, `Collapsible`, `CollapsibleTrigger`, `CollapsibleContent` from `@/components/ui/*`. Added lucide icons: `Copy`, `Lock`, `ExternalLink`, `Cloud`, `CloudOff`, `KeyRound`, `Clipboard`.
   - **Types**: Added `SupabaseStatus` interface mirroring the xgboost-service `/api/supabase-status` response shape (connected, supabase_url, credentials_set, tables_exist, missing_tables, db_password_set, current_db_type, setup_hint, message).
   - **State**: Added 7 new state hooks — `supabaseStatus`, `supabaseSetupOpen`, `dbPassword`, `creatingTables`, `supabaseStatusLoading`, `setupMessage`, `copyingSql`.
   - **Callbacks**: Added 3 useCallback functions — `fetchSupabaseStatus`, `handleCreateSupabaseTables`, `handleCopySqlToClipboard`. These are declared BEFORE the mount `useEffect` (not after) to avoid JavaScript's Temporal Dead Zone error.
   - **Mount effect**: Added `fetchSupabaseStatus()` call to the existing mount `useEffect` so status is fetched on page load.
   - **UI**: Added a new collapsible Card section at the very top of `<main>` (above the Top Stats Bar) titled **"Supabase Online Learning Setup"**.

### UI Section Behavior

The Supabase Setup banner is a `Collapsible` with dynamic border/background colors based on current state:
- **Rose** (border-rose-200 bg-rose-50/40) when xgboost-service is unreachable
- **Emerald** (border-emerald-200 bg-emerald-50/30) when Supabase is online and tables exist
- **Amber** (border-amber-200 bg-amber-50/40) when credentials are set but tables are missing
- **Gray** (border-gray-200 bg-white) default state

The trigger button shows:
- A status icon (Cloud emerald / CloudOff amber / Server rose)
- The section title
- A status badge: `🟢 ONLINE Supabase`, `🟡 Local SQLite`, or `⚠️ Service Offline`
- A Show/Hide toggle badge

Inside the collapsible content:
1. **Status info grid** (2-col on sm+): Supabase URL, Credentials status, Tables status, DB Password status
2. **Missing tables Alert** (amber) — lists each missing `xgb_*` table as a monospace badge
3. **Setup hint Alert** (slate) — shows the human-readable hint from the service
4. **Setup message Alert** — success (emerald) / error (rose) / info (teal) for the most recent action
5. **Option A: Auto-create tables** (shown only when `credentials_set && !tables_exist && connected`)
   - Password input (type=password) with helper text
   - "Create Tables" button (emerald, with spinner during creation)
6. **Option B: Run SQL manually** (shown alongside Option A)
   - Step-by-step instructions
   - "Copy SQL to Clipboard" button (amber outline)
7. **Credentials missing Alert** (amber) — shown when `!credentials_set` with example .env entries
8. **Service offline Alert** (rose) — shown when `!connected`
9. **Footer row**: "Open Supabase Dashboard" external link + "Refresh Status" button

### Auto-expand behavior
The collapsible panel auto-expands on mount when:
- xgboost-service is unreachable, OR
- credentials are set but tables are missing

This way the user immediately sees what they need to do. Once everything is OK, the panel starts collapsed.

## Verification

### Lint
- `bun run lint` passes cleanly with zero errors.

### Dev server log
- Page loads with HTTP 200 (no runtime errors from my code).
- `GET /api/setup-supabase` returns HTTP 502 with `{"connected":false,"message":"xgboost-service returned 404"}` — this is the expected graceful-degradation behavior because the running xgboost-service hasn't been restarted to pick up Subagent A's new `/api/supabase-status` endpoint yet.
- `GET /api/supabase-sql` returns HTTP 200 with the full SQL file content (verified the content-type is `text/plain; charset=utf-8`).

### Bug encountered & fixed
- Initially placed `fetchSupabaseStatus()` call inside the existing mount `useEffect` at line 521 with `fetchSupabaseStatus` in its dependency array, but `fetchSupabaseStatus` was declared further down in the component body (line 740). This caused "Cannot access 'fetchSupabaseStatus' before initialization" (Temporal Dead Zone). 
- **Fix**: Moved all three Supabase callbacks (`fetchSupabaseStatus`, `handleCreateSupabaseTables`, `handleCopySqlToClipboard`) to BEFORE the mount `useEffect`. Added a clear comment explaining why the ordering matters.

## Constraints Honored
- ✅ Did NOT modify `/home/z/my-project/mini-services/xgboost-service/index.py` (Subagent A's domain)
- ✅ Did NOT restart the xgboost-service
- ✅ Used only shadcn/ui components (Card, Button, Badge, Alert, Input, Label, Collapsible, CardHeader, CardTitle, CardDescription, CardContent, CollapsibleTrigger, CollapsibleContent, AlertTitle, AlertDescription)
- ✅ Tailwind CSS classes only for styling
- ✅ Responsive design (grid-cols-1 sm:grid-cols-2, flex-wrap on header items, etc.)
- ✅ Graceful degradation when xgboost-service is offline — page still loads, panel shows offline state
- ✅ No indigo/blue colors — used emerald, amber, rose, slate, teal, gray
- ✅ `force-dynamic` + `nodejs` runtime on both new API routes
- ✅ Surgical edits to page.tsx — added new state/callbacks/UI without rewriting existing logic

## Files Touched
- `/home/z/my-project/src/app/api/setup-supabase/route.ts` (NEW — 99 lines)
- `/home/z/my-project/src/app/api/supabase-sql/route.ts` (NEW — 36 lines)
- `/home/z/my-project/src/app/page.tsx` (MODIFIED — added ~210 lines: imports, types, state, callbacks, UI section)
