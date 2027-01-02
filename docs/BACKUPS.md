# Backups

Supabase Free keeps no backups, so the owner's computer makes one every day: `tool/backup`. It costs nothing.

## What it does

- Every day at 13:00, or when the computer is next on, Windows runs `D:\Campus Connect Backups\backup.ps1`. Without a connection it tries again later.
- It copies the schemas `public`, `private`, `auth`, `storage` and `supabase_migrations` with `pg_dump`, which only reads.
- It encrypts the copy in memory (AES-256-GCM, key made from the database password with scrypt), writes it, reads it back from the disk and counts its rows. A copy without accounts, profiles or aliases counts as a failure.
- It keeps the newest 14, and removes an older one only after a good new one.
- `LAST BACKUP.txt` says when the last good one was made. `LAST PROBLEM.txt` says what went wrong last.

**Not included:** the files of photos, profile pictures, stickers and voice messages (the database only lists them), the server functions' code and the sign-in and email settings in Supabase.

**All copies are on one computer.** If it is lost, so are they. Copy the newest `.ccbackup` file to a USB stick now and then. It is encrypted.

## Privacy

A copy holds everything: private messages, emails, password hashes and the link between accounts and aliases. That is why it is encrypted, why only the owner's Windows account may open the folder, and why it must never go to GitHub, which is public. Something a student deletes stays in the copies for up to 14 more backups.

## Setting it up

Needs PostgreSQL 19 and Node on the computer. In Supabase, reset the database password (**Database > Settings**) and keep it in a password manager. The app and the server functions do not use it. Then:

```powershell
powershell -ExecutionPolicy Bypass -File tool\backup\backup.ps1 -Setup
```

**Without this password the copies cannot be opened.** If it is changed, run the setup again, and keep the old one for as long as copies made with it exist.

## Restoring

Into a **new** Supabase project, never over a working one:

1. Apply all migrations in `supabase/migrations`, in order.
2. Open the copy, with `PGPASSWORD` set to the password it was made with: `node tool/backup/backup.mjs open <file> copy.dump`. This file is not encrypted: delete it afterwards.
3. Empty the tables the migrations filled, and load the copy with checks and triggers off:
   `set session_replication_role = replica;` followed by `pg_restore --data-only --no-owner -f - copy.dump`, in one transaction.
4. Deploy the server functions, set up sign-in and email, and publish the website with the new project's address.

**Tested on 2 January 2027** on a local PostgreSQL 19 with 40 invented students: all 45 tables were identical after the restore, and the app's functions worked. **Not tested:** restoring into a real Supabase project, whose own `auth` and `storage` tables may need to be handled separately.
