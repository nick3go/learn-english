create extension if not exists pgcrypto with schema extensions;

create schema if not exists learn_english_private;
revoke all on schema learn_english_private from public, anon, authenticated;

create table learn_english_private.learners (
  username text primary key check (length(btrim(username)) between 1 and 80)
);
create table learn_english_private.lessons (
  id uuid primary key default gen_random_uuid(),
  title text not null check (length(btrim(title)) between 1 and 120),
  description text not null default '',
  sort_order integer not null default 0,
  is_published boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create table learn_english_private.words (
  id uuid primary key default gen_random_uuid(),
  lesson_id uuid not null references learn_english_private.lessons(id) on delete cascade,
  english text not null check (length(btrim(english)) between 1 and 120),
  slovenian text not null check (length(btrim(slovenian)) between 1 and 200),
  example_english text not null default '',
  example_slovenian text not null default '',
  sort_order integer not null default 0
);
create index learn_english_words_lesson_order_idx on learn_english_private.words (lesson_id, sort_order);
create table learn_english_private.progress (
  username text not null references learn_english_private.learners(username) on update cascade on delete cascade,
  word_id uuid not null references learn_english_private.words(id) on delete cascade,
  correct_count integer not null default 0 check (correct_count >= 0),
  incorrect_count integer not null default 0 check (incorrect_count >= 0),
  last_practised_at timestamptz,
  primary key (username, word_id)
);
create table learn_english_private.admin_settings (
  singleton boolean primary key default true check (singleton),
  admin_password_hash text,
  setup_token_hash text
);
insert into learn_english_private.admin_settings (singleton) values (true);

alter table learn_english_private.learners enable row level security;
alter table learn_english_private.lessons enable row level security;
alter table learn_english_private.words enable row level security;
alter table learn_english_private.progress enable row level security;
alter table learn_english_private.admin_settings enable row level security;
revoke all on all tables in schema learn_english_private from public, anon, authenticated;