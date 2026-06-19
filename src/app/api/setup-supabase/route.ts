import { NextRequest, NextResponse } from 'next/server';

export const dynamic = 'force-dynamic';
export const runtime = 'nodejs';

// xgboost-service runs on port 3030 inside the sandbox.
// Server-side fetch can hit it directly via localhost.
const XGBOOST_URL = 'http://localhost:3030';

/**
 * GET /api/setup-supabase
 * Proxies the xgboost-service `/api/supabase-status` endpoint.
 * Returns the JSON payload from the Python service, or a graceful
 * `connected: false` object if the service is unreachable.
 */
export async function GET() {
  try {
    const resp = await fetch(`${XGBOOST_URL}/api/supabase-status`, {
      signal: AbortSignal.timeout(15000),
      cache: 'no-store',
    });
    if (!resp.ok) {
      return NextResponse.json(
        {
          connected: false,
          message: `xgboost-service returned ${resp.status}`,
        },
        { status: 502 },
      );
    }
    const data = await resp.json();
    // The Python service returns the actual status fields directly,
    // so we spread them alongside our `connected: true` flag.
    return NextResponse.json({ connected: true, ...data });
  } catch (e: unknown) {
    const msg = e instanceof Error ? e.message : String(e);
    return NextResponse.json(
      {
        connected: false,
        message: `xgboost-service not reachable: ${msg}`,
      },
      { status: 503 },
    );
  }
}

/**
 * POST /api/setup-supabase
 * Body: { dbPassword: string }
 * Triggers the xgboost-service `/api/setup-tables` endpoint which
 * connects directly to Supabase Postgres via psycopg2 and runs
 * supabase-schema.sql (idempotent) to create the xgb_* tables.
 */
export async function POST(req: NextRequest) {
  try {
    const body = await req.json().catch(() => ({}));
    const dbPassword =
      (body && typeof body === 'object' && 'dbPassword' in body
        ? String((body as Record<string, unknown>).dbPassword)
        : '') || '';

    if (!dbPassword) {
      return NextResponse.json(
        { success: false, message: 'dbPassword is required' },
        { status: 400 },
      );
    }

    const resp = await fetch(`${XGBOOST_URL}/api/setup-tables`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ db_password: dbPassword }),
      // Table creation can take a while (5 pooler regions are tried in sequence)
      signal: AbortSignal.timeout(30000),
      cache: 'no-store',
    });

    if (!resp.ok) {
      let detail = '';
      try {
        detail = JSON.stringify(await resp.json());
      } catch {
        detail = await resp.text().catch(() => '');
      }
      return NextResponse.json(
        {
          success: false,
          message: `xgboost-service returned ${resp.status}. ${detail}`.trim(),
        },
        { status: 502 },
      );
    }

    const data = await resp.json();
    return NextResponse.json(data);
  } catch (e: unknown) {
    const msg = e instanceof Error ? e.message : String(e);
    return NextResponse.json(
      { success: false, message: `Cannot reach xgboost-service: ${msg}` },
      { status: 503 },
    );
  }
}
