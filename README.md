# Angleščina po slovensko

A small Slovenian-first English vocabulary app for family use. It includes lessons, word cards, multiple-choice practice, typed answers, learner progress, and a password-protected lesson editor.

## Stack

- Static frontend: GitHub Pages
- Database and backend: Supabase
- Lesson, learner, and progress tables live in the private `learn_english_private` schema.
- The Edge Function uses Supabase's server-side service-role key. That key is never sent to the browser or stored in this repository.
- Learner profiles contain only a plain-text username. A username is an identifier, not authentication: anyone who knows a learner's username can open that learner's progress.

## Supabase setup

The migrations in `supabase/migrations` describe the schema and the narrowly scoped database functions. They have already been applied to the connected `small-apps` Supabase project.

The `learn-english` Edge Function is deployed to that project. Its public endpoint is referenced in `index.html`. It allows the GitHub Pages origin and local development origins.

## First admin setup

Open **Urejanje lekcij → Prva nastavitev**. Enter the one-time setup code provided privately, then choose an admin password of at least 10 characters. The setup code is stored only as a salted password hash in Supabase and is invalidated after successful use. The admin password is also stored as a salted hash.

## GitHub Pages

In the repository, open **Settings → Pages**, choose **Deploy from a branch**, select `main` and `/(root)`, and save. GitHub Pages will publish `index.html`.

## Lesson editing

The admin page supports creating, editing, hiding, publishing, and deleting lessons. Each word can include an English example and its Slovenian translation. Removing a word also removes that word's stored practice history.