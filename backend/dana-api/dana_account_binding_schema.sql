-- VOCA-TechXpo: DANA Account Binding
-- Jalankan sekali di Supabase SQL Editor.
-- Token disimpan dalam bentuk ciphertext AES-256-GCM oleh backend Node.js.

create table if not exists public.dana_account_bindings (
  user_id uuid primary key references auth.users(id) on delete cascade,
  access_token_enc text not null,
  refresh_token_enc text,
  public_user_id text,
  token_expires_at timestamptz,
  linked_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.dana_binding_requests (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  state text not null unique,
  external_id text not null unique,
  expires_at timestamptz not null,
  created_at timestamptz not null default now()
);

create index if not exists dana_binding_requests_user_id_idx
  on public.dana_binding_requests(user_id);

alter table public.dana_account_bindings enable row level security;
alter table public.dana_binding_requests enable row level security;

-- Tidak ada policy untuk anon/authenticated.
-- Semua akses dilakukan dari backend memakai SUPABASE_SERVICE_ROLE_KEY.
