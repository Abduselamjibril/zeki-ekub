# Backend workspace

The Laravel API project is in `api/` (Laravel 12, compatible with the installed PHP 8.2 runtime). `implementation_plan.md` contains the agreed backend requirements.

## Local development

The local `.env` currently uses SQLite so the project can be started without a MySQL server. The database migrations have been applied. To run the API locally:

```powershell
cd api
php artisan serve
```

For deployment, copy the MySQL settings from `api/.env.example` into the host's `.env`, set the real database credentials, `APP_KEY`, and APK URLs, and keep `APP_DEBUG=false`.

## API foundation currently present

- Sanctum token login, current-user, logout, and optional PIN change routes.
- Collector member registration/search/assignment and Ekub draft creation/activation.
- Core Ekub, membership, instalment, payment submission, claim request/response, draw, credit request, payout, payout event, notification, and token schema.
- Schedule generation, controlled random/manual draw service, payout confirmation/dispute/resolution service, phone normalization, and role middleware.

The application is being built incrementally from the agreed SRS. Payment review, credit request screens/routes, claim-request decision routes, notifications, and reports are the next backend areas to implement.
