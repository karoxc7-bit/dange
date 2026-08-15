# Copy values from Supabase Project Settings → API
# Never commit real keys. Prefer CI / local shell history over files.

flutter run `
  --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co `
  --dart-define=SUPABASE_ANON_KEY=YOUR_ANON_KEY
