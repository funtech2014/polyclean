-- One-time patch for a live database that already ran the original schema.sql.
-- Fixes: "null value in column fcmTokens ... violates not-null constraint"
-- hit on both admin bootstrap and normal user registration.

alter table public.profiles alter column "fcmTokens" drop not null;

create or replace function public.append_fcm_token(p_user_id uuid, p_token text)
returns void
language sql security definer set search_path = public as $$
  update public.profiles
  set "fcmTokens" = array_append(coalesce("fcmTokens", '{}'::text[]), p_token)
  where id = p_user_id and not (p_token = any(coalesce("fcmTokens", '{}'::text[])));
$$;
