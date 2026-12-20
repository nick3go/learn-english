# Angleščina po slovensko

A small Slovenian-first English vocabulary app for family use. It includes lessons, word cards, multiple-choice practice, typed answers, learner progress, and a password-protected lesson editor.

## Stack

- Static frontend: GitHub Pages
- Database and backend: Supabase
- Lesson, learner, and progress tables live in the private `learn_english_private` schema.
- The browser uses the project's public publishable key and calls narrowly scoped Postgres RPC functions, following the pattern used by the `pi-game` and `g4asistent` projects.
- No service-role key is present in the browser or repository.
- Learner profiles contain only a plain-text username. A username is an identifier, not authentication: anyone who knows a learner's username can open that learner's progress.

## Supabase setup

The migrations in `supabase/migrations` describe the private schema and its RPC interface. They have been applied to the connected `small-apps` Supabase project.

The old `learn-english` Edge Function is retired and is no longer used by the site. Its deployed endpoint returns HTTP 410.

## First admin setup

Open **Urejanje lekcij → Prva nastavitev**. Enter the one-time setup code provided privately, then choose an admin password of at least 10 characters. The setup code is stored only as a salted password hash in Supabase and is invalidated after successful use. The admin password is also stored as a salted hash.

## GitHub Pages

In the repository, choose `main` and `/(root)` as the Pages source. Keep or add a `CNAME` file with your custom domain when using one.

## Lesson editing

The admin page supports creating, editing, hiding, publishing, and deleting lessons. Each word can include an English example and its Slovenian translation. Removing a word also removes that word's stored practice history.