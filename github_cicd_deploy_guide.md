# Zeki Ekub — GitHub & DirectAdmin CI/CD Deployment Guide

This guide walks you through pushing your local codebase to **GitHub** and enabling **automatic CI/CD deployment** to your **DirectAdmin** hosting (`elfignbar.com`) using **GitHub Actions**.

---

## What Was Already Set Up in Your Project

1. Root [`.gitignore`](file:///c:/Users/admin/Documents/zeki%20ekub/.gitignore) — keeps `.env`, `vendor/`, `build/`, and secret keys out of Git.
2. Backend CI/CD workflow [`.github/workflows/deploy-backend.yml`](file:///c:/Users/admin/Documents/zeki%20ekub/.github/workflows/deploy-backend.yml):
   - Runs `php artisan test` on every push to `main` (when `backend/api/**` changes).
   - If tests pass, installs production `vendor/` (`--no-dev --optimize-autoloader`) and uploads `backend/api/` to DirectAdmin over **FTPS** without overwriting your server's `.env` or `storage/`.
3. Flutter CI workflow [`.github/workflows/flutter-ci.yml`](file:///c:/Users/admin/Documents/zeki%20ekub/.github/workflows/flutter-ci.yml):
   - Runs `flutter analyze`, `flutter test`, and builds `app-release.apk` as a downloadable GitHub Actions artifact whenever `flutter/**` changes.

---

## Part 1: Push Your Local Codebase to GitHub

1. Go to **https://github.com/new** and create a **Private** repository named `zeki-ekub` (do **not** check "Add a README" or ".gitignore" since they already exist locally).
2. Copy your repository URL (e.g. `https://github.com/YOUR_USERNAME/zeki-ekub.git`).
3. Run these commands in PowerShell inside `c:\Users\admin\Documents\zeki ekub`:

```powershell
cd "c:\Users\admin\Documents\zeki ekub"
git remote add origin https://github.com/YOUR_USERNAME/zeki-ekub.git
git push -u origin main
```

---

## Part 2: Prepare DirectAdmin (`elfignbar.com:2222`) — One-Time Setup

### 1. Create a Subdomain for the API
1. In DirectAdmin, open **Subdomain Management**.
2. Create subdomain **`api`** under `elfignbar.com` (so your API URL becomes `https://api.elfignbar.com`).
3. Note the folder path DirectAdmin creates (usually `/domains/elfignbar.com/public_html/api/` or `/domains/api.elfignbar.com/public_html/`).
4. Set the **Document Root** of `api.elfignbar.com` to end in **`/public`** (because Laravel's entry point is `public/index.php`).
   - Example: `/domains/elfignbar.com/laravel_api/public` (best, keeps `.env` outside web root) OR `/domains/api.elfignbar.com/public_html/public`.

### 2. Enable SSL (HTTPS)
1. Open **SSL/TLS Certificates** in DirectAdmin.
2. Select **Free & automatic certificate from Let's Encrypt** for `api.elfignbar.com` and save.

### 3. Check PHP Version & Extensions
1. Open **PHP Settings** in DirectAdmin.
2. Select **PHP 8.2** or **PHP 8.3** for `api.elfignbar.com`.
3. Ensure `pdo_mysql`, `mbstring`, `openssl`, `curl`, `gd`, `bcmath`, `fileinfo`, `zip` are enabled.

### 4. Create the MySQL Database
1. Open **Databases** in DirectAdmin → **Create Database**.
2. Create a database (e.g. `elfignba_ekub`), a user (e.g. `elfignba_ekubuser`), and a strong password. Save these for `.env`.

### 5. Create `.env` on the Server (One-Time)
1. Open **File Manager** in DirectAdmin and navigate to your Laravel folder (e.g. `/domains/elfignbar.com/laravel_api/`).
2. Create a file named `.env` with your production values:

```env
APP_NAME="Zeki Ekub"
APP_ENV=production
APP_KEY=base64:GENERATE_AND_PASTE_A_NEW_KEY_HERE
APP_DEBUG=false
APP_URL=https://api.elfignbar.com

DB_CONNECTION=mysql
DB_HOST=127.0.0.1
DB_PORT=3306
DB_DATABASE=elfignba_ekub
DB_USERNAME=elfignba_ekubuser
DB_PASSWORD=YOUR_DB_PASSWORD

FILESYSTEM_DISK=local
QUEUE_CONNECTION=database
SANCTUM_TOKEN_EXPIRATION=43200
```
*(You can generate a fresh `APP_KEY` locally with `php artisan key:generate --show`.)*

### 6. Create an FTP Account for GitHub Actions
1. Open **FTP Management** in DirectAdmin → **Create FTP Account**.
2. Set:
   - **Username**: `deploy` (DirectAdmin makes it `deploy@elfignbar.com`)
   - **Path / Custom**: Point directly to your Laravel root folder (e.g. `/domains/elfignbar.com/laravel_api/`).
   - **Password**: Generate a strong password.

### 7. Enable Laravel Scheduler Cron Job
1. Open **Cron Jobs** in DirectAdmin → **Create Cron Job**.
2. Set to run **every minute** (`* * * * *`):
   ```bash
   /usr/local/bin/php /home/YOUR_DA_USER/domains/elfignbar.com/laravel_api/artisan schedule:run >> /dev/null 2>&1
   ```

---

## Part 3: Add GitHub Secrets for Automatic Deployment

In your GitHub repository, go to **Settings → Secrets and variables → Actions → New repository secret** and add:

| Secret Name | Example Value | Notes |
|---|---|---|
| `FTP_SERVER` | `ftp.elfignbar.com` (or server IP) | Your DirectAdmin FTP host |
| `FTP_USERNAME` | `deploy@elfignbar.com` | FTP username from Step 6 |
| `FTP_PASSWORD` | `your-strong-ftp-password` | FTP password from Step 6 |
| `FTP_SERVER_DIR` | `/` | `/` if the FTP account's root is already your Laravel folder; otherwise `/domains/elfignbar.com/laravel_api/` |
| `API_BASE_URL` | `https://api.elfignbar.com/api/v1` | Used when GitHub Actions builds the release Android APK |

---

## Part 4: Trigger Your First Auto-Deploy & Run Migrations

1. After adding the secrets, go to **GitHub → Actions → Deploy Laravel Backend → Run workflow** (or push any commit touching `backend/api/`).
2. Once the first upload finishes, run database migrations & seeders on the server:
   - **If your hosting has SSH**:
     ```bash
     cd ~/domains/elfignbar.com/laravel_api
     php artisan migrate --force
     php artisan db:seed --force
     php artisan storage:link
     php artisan config:cache
     ```
   - **If your hosting has NO SSH**, you can run `migrate --force` once via a temporary **Cron Job** in DirectAdmin (and delete the cron job after it runs once):
     ```bash
     /usr/local/bin/php /home/YOUR_DA_USER/domains/elfignbar.com/laravel_api/artisan migrate --force
     ```

From now on, whenever you edit code locally and run:
```powershell
git add .
git commit -m "Your update message"
git push
```
GitHub Actions will automatically **run all tests** and **deploy your changes** to `elfignbar.com`!
