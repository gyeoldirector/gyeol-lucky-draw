# GYEOL CLINIC Lucky Draw — Online setup

This project is prepared for a shared online draw using Supabase (database) and Vercel (hosting).
It is not live until the setup below is completed and the site is deployed.

## 1) Create Supabase project
1. Create a project at https://supabase.com and keep its database password private.
2. Open SQL Editor, paste all of `supabase/schema.sql`, and run it.
3. In Project Settings → API, copy the Project URL and anon/public key.
4. In `index.html`, replace:
   - `YOUR_SUPABASE_PROJECT_URL`
   - `YOUR_SUPABASE_ANON_KEY`
   Use only the anon/public key in the browser. Never put the service_role key in website code.

## 2) Create the admin login
1. In Supabase Authentication → Users, add/invite the clinic admin email.
2. Copy that user's UUID.
3. In SQL Editor run:
   `insert into public.lucky_draw_admins(user_id) values ('PASTE_AUTH_USER_UUID_HERE');`
4. Configure Authentication → URL Configuration with your final Vercel URL as Site URL and allowed redirect URL.

## 3) Deploy to Vercel
1. Create a GitHub repository and upload `index.html` and the `supabase` folder.
2. Import that repository at https://vercel.com/new.
3. Deploy. The public URL is the customer link; use it to create a QR code.
4. Test registration and a draw before sharing it widely.

## Important operational notes
- Draws are atomic and globally serialized in PostgreSQL, so simultaneous customers cannot win the same remaining unit.
- Each normalized phone number can register once; each participant can draw once.
- Customer names and phone numbers are private to the admin RPC. Do not expose admin credentials or the Supabase service_role key.
- The public page displays remaining inventory only, not customer information.
- The consent text is a starter notice. Before launch, clinic should confirm its privacy notice, purpose, retention period, contact channel and lawful basis under applicable Thai PDPA requirements.
- This starter uses the Supabase anon key with restricted RPC functions. Have a developer/security reviewer review it before a high-volume public campaign.
