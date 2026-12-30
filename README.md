# Online Mandi

A responsive, Hindi-first farmer marketplace prototype. Farmers can register, browse seasonal crops, submit crop-selling / physical-visit requests, and track request progress. Includes a demo admin view.

## Run locally
1. Install Node.js 18+.
2. `npm install`
3. Copy `.env.example` to `.env` and add your Supabase project URL + anon key (optional for demo mode).
4. `npm run dev`

Without Supabase environment variables, the app runs in **Demo Mode**:
- Demo OTP: `123456`
- Data is stored in this browser's localStorage.
- Preloaded request cards are sample records and marked DEMO.
- Admin demo is a UI preview only; it is not secure and does not persist to the database.

## Connect Supabase
1. Create a Supabase project.
2. Run `supabase/schema.sql` in the SQL Editor.
3. Enable Phone authentication and configure a real SMS provider.
4. Add the project URL and anon key to `.env`.
5. Add/verify user profile creation and promote staff/admin users manually from the SQL editor.
6. Configure a notification provider (SMS/WhatsApp/email) and server-side Edge Function/webhook for status-change notifications.

## Production checklist
- Replace demo helpline, imagery and sample records with verified operational content.
- Add server-side admin/staff screens and secure role management. Never trust a client-side role switch.
- Validate and sanitize all fields server-side; apply rate limits to OTP and request submission.
- Verify RLS policies against farmer, staff and admin test accounts before launch.
- Add an address pin / geocoding flow if field staff need precise visit directions.
- Configure notification delivery, audit logs, backups, privacy policy, consent and data-retention process.
- Review season calendars and crop availability with local agricultural experts; current recommendations are configurable examples, not live mandi/market data.

## Important
The included app is a functional front-end prototype. Supabase schema and RLS are provided as a starting point, but production launch requires security testing, notification integration, operational staff workflows, and legal/privacy review.
