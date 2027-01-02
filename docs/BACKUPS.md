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

Into a **new** Supabase project, never over a working one. The command refuses the live project, and any target that already has accounts.

1. Create the project and apply all migrations in `supabase/migrations`, in order.
2. In the new project, choose **Connect**, then **Session pooler**, and take the host and user from there. In PowerShell, in the project folder:

```powershell
$env:PGPASSWORD = Read-Host 'Password the copy was made with'
$env:RESTORE_PASSWORD = Read-Host 'Database password of the NEW project'
$env:RESTORE_TARGET = 'host=HOST port=5432 user=postgres.NEWPROJECT dbname=postgres sslmode=require'
node tool/backup/backup.mjs restore 'D:\Campus Connect Backups\FILE.ccbackup'
```

   It does everything in **one transaction**: it checks that the target has no accounts, switches off checks and triggers for this transaction only, empties `public` and `private` (the migrations put a few rows there), loads the copy, and counts the rows of every table. If anything fails, the target is as it was before. Nothing unencrypted is written to disk.
3. Close that PowerShell window, so the passwords are forgotten.
4. Deploy the server functions, set up sign-in and email, and publish the website with the new project's address. Everyone has to turn notifications on again.

It restores `public`, `private` and `auth`. It leaves out the lists of stored files and of applied migrations, which belong to the old project.

**Tested** by `supabase/tests/backup.test.ts`, which GitHub runs on every change: it saves a database of invented students, restores it with the command above into a fresh one, and compares every table. It also checks that a wrong password, a target with accounts and a failure halfway change nothing. **Not tested:** a real new Supabase project, whose version of `auth` may differ from the one in the copy. Then the command stops and changes nothing.
