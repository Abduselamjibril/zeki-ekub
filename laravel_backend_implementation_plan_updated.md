# Laravel Backend Implementation Plan

**Project:** Digital Ekub Management Platform (Seb-sabi Collector and Ekub Kefay Member)  
**Stack:** Laravel 11+, PHP 8.2+, Sanctum, MySQL 8+/InnoDB  
**Hosting:** Yegara shared hosting / cPanel

This plan incorporates the agreed product workflow. Requirements in this updated plan supersede contradictory assumptions in earlier prompts.

## 1. Architecture

Use versioned `/api/v1` JSON routes, consistent response envelopes, FormRequests, API Resources, role middleware, service classes, database transactions, and auditable domain records. Use `DECIMAL(12,2)` for money and never floats. Use `Africa/Addis_Ababa` timezone. Exactly one collector role/account is assumed for the deployment; members are reusable user records searchable for assignment to multiple Ekubs.

Suggested services: `PhoneNormalizer`, `EkubScheduleService`, `PaymentService`, `ClaimRequestService`, `DrawService`, `IndividualCreditService`, `PayoutService`, `NotificationService`, `ReportService`.

## 2. Data model additions and changes

Retain the core `users`, `ekubs`, `ekub_members`, `instalments`, `payment_submissions`, `draws`, and `notifications` entities. Add/extend:

- `ekubs`: `automatic_draw_enabled` default false; `draw_deadline`/schedule settings; collector-selected `draw_reminder_lead` (duration/unit); draw timezone if needed.
- `users`: secure PIN hash, unique normalized phone, role, profile and optional guarantor details; optional `must_change_pin` is not required because PIN change is optional.
- Member creation: collector supplies a 4–6 digit PIN or chooses automatic `0000`; hash before storage. Expose optional authenticated change-PIN endpoint.
- `ekub_members`: one claim state and reservation ordering, while distinguishing whether claim received from whether payout is settled. Do not use one `has_won` boolean as the only lifecycle field.
- `claim_requests`: ekub/member, request type (`SPECIFIC_ROUND`, `SKIP_ROUND`, `DEFER_LAST`), requested round, request sequence, status, collector decision, mandatory rejection reason, timestamps, and actor/audit fields.
- `claim_request_responses`: member disagreement/interest responses to announced specific-round proposals.
- `draws`/`claims`: round, winner, draw type (`AUTOMATIC`, `MANUAL`, `DIRECT_AGREEMENT`, `REQUESTER_ONLY_DRAW`), eligible pool snapshot, notes, approved-by-collector time, outcome, and timestamps. Enforce one claim per round and no duplicate claim per member per Ekub. Preserve attempts and overrides in audit history.
- `payouts`: recipient, payout type (`GROUP_CLAIM`, `EARLY_CREDIT`, `MATURITY`), amount, actual paid date, method/reference, slip path, status (`AWAITING_RECIPIENT_CONFIRMATION`, `DISPUTED`, `RESOLUTION_RECORDED`, `CONFIRMED`), collector record time.
- `payout_events` (append-only): collector record, recipient confirmation/dispute with reason, collector resolution, corrected record reference, and each state transition. Never overwrite original payout or dispute evidence.
- `individual_credit_requests`: member-originated request or collector-entered in-person/phone request, member approval state, collector decision and reason, disbursement link.
- Add indexes on `(ekub_id, round_number, status)` for instalments, `(ekub_id, has_won)` or equivalent claim state, request status, payout status/recipient, and user due dates.

## 3. API and business logic

### Authentication and member management

- Phone + 4–6 digit PIN login with normalized Ethiopian phone numbers and Sanctum token.
- Role-scope `/collector/*` and `/member/*` APIs.
- Collector can create a member once, search existing users, and assign members to Ekubs. PIN can be collector-set or automatic `0000`. Change PIN is optional after login.

### Ekub activation and instalments

- Validate group Ekub has at least two members and individual credit Ekub exactly one.
- Calculate percentage or fixed commission with decimal-safe arithmetic.
- Generate all round due dates for DAILY, EVERY_3_DAYS, WEEKLY, MONTHLY (no-overflow), and CUSTOM intervals.
- Each member owes every instalment regardless of claim preference, draw skip, or receipt of an advance.

### Payments

- Member submits amount, method, optional reference, optional receipt. Validate JPG/PNG/WebP and configured size; store in dated private/public receipt storage as deployment policy allows.
- Collector approves/rejects with reason or records cash received. Lock the instalment/submission in a transaction. Keep all submissions and decisions auditable.
- Scheduled overdue marking and due reminders plus collector manual reminders.

### Claim requests and draws

- Special arrangements are requests, never automatic grants. Collector accepts or rejects; rejection requires reason. Notify the member and record decision.
- Specific-round request: announce to all Ekub members; members can register disagreement in-app. Collector handles communication externally and records outcome. If approved uncontested, assign directly without a draw. If disputed, collector chooses normal eligible-paid pool or requesting-members-only pool; persist the selected pool and result.
- Skip-round request: if approved, skip only the current draw and permit next-draw eligibility; all instalments remain due.
- Defer-last requests: accepted requests ordered first-come, first-served. First takes final round, subsequent requests take earlier remaining rounds. If requested position is occupied, inform requester of next available earlier position; collector decides. Preserve reservation and decision history.
- Automatic draw is off by default per Ekub. Collector sets schedule and reminder lead. Notify before deadline and on readiness whether auto mode is enabled. Both automatic and manual mode require explicit per-round collector approval/action.
- Wait until every enrolled member has paid the current instalment. Collector may explicitly override and run among eligible paid members only; unpaid members remain liable and are excluded.
- After approval, automatic mode uses `random_int()` inside transaction and row locks. Manual/offline outcomes are recorded with notes. Persist a snapshot of eligibility and exclusions. Never run without collector approval.
- All members should receive one claim over the rounds; prevent double-claim. Handle empty eligible pools as blocked/pending and notify collector.

### Individual savings and credit

- Member may create an early-credit request in the app for collector review.
- For in-person/phone requests, collector enters the request and member confirms it in the member app. Keep origin, member consent, decision, and timestamps.
- Collector approves/rejects, with reason for rejection. On actual disbursement record payout through the common payout workflow. Member continues all remaining instalments.
- When all instalments are paid, mark individual Ekub `COMPLETED` and payout `NOT_PAID`; do not infer a payout date. Collector records maturity payout after paying the member, less agreed commission, with slip and actual date.

### Common payout acknowledgement workflow

- Applies to group winner claims, early credit advances, and individual maturity payouts.
- Collector records only after disbursement, with amount, recipient, type, actual date, payment method/reference, and payment slip. Status becomes `AWAITING_RECIPIENT_CONFIRMATION`.
- Recipient (winner or individual member) confirms or disputes with required reason. No response leaves it awaiting confirmation indefinitely.
- Dispute keeps original record and reason; collector resolves and records outcome/correction. Recipient confirms or disputes corrected entry. Append payout events; do not overwrite history.
- Include separate reports for awaiting confirmation, confirmed, and disputed/resolution-pending payouts.

## 4. Notifications, reports, scheduled jobs

Notify for due/overdue payments, verification decisions, draw deadline/readiness, auto setting and pending approval, repeat reminders while action is pending, special requests/disagreements/decisions, credit consent and decisions, winners, payout confirmation, disputes, and resolution. FCM failure must not prevent in-app notification persistence.

Collector reports: active/completed Ekubs, collected/expected totals, commissions, payment matrix, overdue, claim/draw history, reserved positions, exception decisions, credit balances, and separate payout-status report. Member reports: schedules, payment history, claim proposals and decisions, group winners, and own payout status/history.

Register `ekub:mark-overdue` and `ekub:send-due-reminders` with Laravel Scheduler and a single cPanel `schedule:run` cron. Add app-version endpoint for both APKs.

## 5. Suggested routes

- `POST /auth/login`, `POST /auth/change-pin`, `GET /auth/me`
- Collector: members CRUD/search; Ekub CRUD/assign/activate; payment review/cash entry; claim request decision; proposal announcement and member response listing; draw readiness/eligible pool/approve-and-run/manual-record/override; credit request entry/review/disburse; payout record/resolve; reports and reminders.
- Member: Ekubs/schedules/payment submission; special claim request and proposal response; credit request/approval; payout confirm/dispute; notifications and reports.
- Public: `GET /app-version`.

Use API Resources and explicit authorization checks for ownership, Ekub membership, request participant scope, and payout recipient identity.

## 6. Implementation sequence

1. Migrations, models, roles, phone normalization, auth and member registry.
2. Ekub configuration, assignment, activation, schedule generation.
3. Payment submission, collector verification/cash entry, reminders.
4. Claim request/response records, reservation order, collector decisions, draw engine and audit events.
5. Individual credit flows and common payout/recipient confirmation/dispute lifecycle.
6. Notifications and separate collector/member reports.
7. Yegara/cPanel deployment, private storage policy, APK version endpoint, and integration verification of all agreed paths.

## 7. Important acceptance rules

- Auto draw defaults off and never runs without collector approval for that round.
- Unpaid instalments delay draw unless collector explicitly overrides; override pool contains eligible paid members only.
- Skip/defer/specific-round decisions never waive any instalment.
- Collector-recorded payout is not settled until recipient confirms. Dispute reason and original record are immutable audit evidence.
- An individual Ekub with all instalments paid is Completed / Unpaid until maturity payout is recorded and confirmed.
- Recipient can only confirm/dispute their own payout.
