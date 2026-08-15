# Supabase Auth + License (Dang)

## Architecture

```
┌─────────────────────────────────────────────────────────┐
│ Flutter (Android / iOS)                                 │
│  AuthGate → Login | Expired | Suspended | EditorScreen  │
│  AuthController + secure session (supabase_flutter)     │
│  Offline cache: last known entitlement (SharedPrefs)    │
│  SQLite: projects / audio / effects (unchanged, local)  │
└──────────────────────────┬──────────────────────────────┘
                           │ Anon key only
                           ▼
┌─────────────────────────────────────────────────────────┐
│ Supabase                                                │
│  Auth (email/password, reset, JWT refresh)              │
│  profiles · subscriptions · user_devices                │
│  RLS: user reads own rows only                          │
│  RPCs: get_my_profile · register_device (security definer)│
│  Admin: Dashboard / SQL with service_role (never in app)│
└─────────────────────────────────────────────────────────┘
```

## Admin: create a user

1. Authentication → Users → Add user (email + password). Disable “auto confirm” only if you want email verify; for admin-provisioned accounts, **confirm email**.
2. Optional metadata: `{ "full_name": "..." }`
3. SQL:

```sql
update public.profiles
set
  full_name = 'ناوی بەکارهێنەر',
  subscription_plan = 'annual',
  subscription_status = 'active',
  subscription_expires_at = now() + interval '1 year',
  account_status = 'active',
  max_devices = 2
where email = 'user@example.com';

insert into public.subscriptions (user_id, plan, status, starts_at, expires_at)
select id, 'annual', 'active', now(), now() + interval '1 year'
from public.profiles where email = 'user@example.com';
```

## Flutter config

1. Copy `lib/config/supabase_secrets.example.dart` → `lib/config/supabase_secrets.dart`
2. Set:

```dart
const kSupabaseUrl = 'https://YOUR_PROJECT.supabase.co'; // no /rest/v1/
const kSupabasePublishableKey = 'sb_publishable_...';
```

Or run:

```bash
flutter run --dart-define=SUPABASE_URL=https://xxxx.supabase.co --dart-define=SUPABASE_ANON_KEY=...
```

`supabase_secrets.dart` is gitignored.
## Auth flow

1. `Supabase.initialize` + restore session  
2. No session → Login  
3. Session → `get_my_profile()` (+ `register_device`)  
4. `effective_status`: active → Editor; expired → Expired UI; suspended → Suspended UI  
5. Offline: if cached active and `expires_at` still in future → allow Editor; revalidate when online  

## Security

| Risk | Mitigation |
|------|------------|
| Service role in app | Never ship it; anon only |
| User edits own plan | No UPDATE policy on profiles; admin/SQL only |
| Client clock / fake expiry | Server `effective_access_status`; revalidate online |
| Offline forever premium | Cache expires_at; deny if past; optional max offline grace |
| Device sharing | `user_devices` + max_devices + revoke |
| Password storage | Supabase Auth bcrypt only |
| RLS bypass | Enabled on all tables; RPCs `security definer` + `auth.uid()` checks |

## Extensibility

- Add plans via check constraint / enum expansion  
- `subscriptions` history for payments  
- `max_devices` + revoke for device management  
- Later: Stripe webhook → update `profiles` + insert `subscriptions`  
