# Software Requirements Specification (SRS)

## Digital Ekub Management Platform

**Products:** Seb-sabi Collector App and Ekub Kefay Member App  
**Backend:** Laravel 11+ REST API, MySQL 8+ / InnoDB  
**Clients:** Two Android apps built with Flutter  
**Hosting:** Yegara shared hosting (cPanel)  
**Status:** Updated requirements reflecting the product decisions agreed in discussion

## 1. Purpose and scope

The platform digitizes two Ekub models:

1. **Group Rotating Ekub:** multiple members pay every scheduled instalment. One member receives the claim in each round, normally selected by draw. Agreed exceptions can change claim order, but do not cancel or waive instalments.
2. **Individual Daily Savings and Credit Ekub:** one member pays scheduled instalments. They may receive an early credit advance, or receive the maturity payout after all instalments are complete. There is no draw.

The collector administers Ekubs, users, payment verification, draw decisions, disbursements, and reports. Members use their app to view schedules, submit payment evidence, respond to claim proposals, and confirm or dispute payout records.

## 2. Roles and authentication

### 2.1 Roles

- **Collector:** the single collector account for the deployment. Creates Ekubs, registers users, assigns members, reviews payments and requests, runs/records draws, records payouts, and resolves payout disputes.
- **Member:** views their Ekubs and instalments, submits payment evidence, responds to claim proposals when relevant, requests/approves credit requests, and confirms or disputes payouts addressed to them.

### 2.2 User registry and PIN

- Members are registered once as users, then searchable and assignable to any suitable Ekub. The same member may join multiple Ekubs.
- When creating a new member, the collector may set a numeric PIN of 4–6 digits or choose automatic assignment. The automatic PIN is `0000`.
- Login uses normalized phone number and PIN; no OTP is used. Store only a secure password hash.
- PIN/password change is available after login and optional. Members may keep `0000` if they choose.
- Use Laravel Sanctum bearer tokens, stored securely in the Flutter apps.

## 3. Ekub setup and lifecycle

The collector can create multiple concurrent Ekubs with name, type, base contribution, commission type/value, frequency, custom interval where applicable, number of rounds, start date, and draw schedule/deadline. Frequencies: daily, every three days, weekly, monthly, or custom days.

- Group Rotating Ekub requires at least two enrolled members.
- Individual Daily Savings and Credit Ekub has exactly one enrolled member.
- Ekub lifecycle includes draft, active, and completed. Completion and payout settlement are separate concepts: an individual plan becomes **Completed / Unpaid** when all instalments are paid, and becomes paid only after payout is recorded and confirmed.
- Monetary values use decimal precision (`DECIMAL(12,2)`); never use floating-point money arithmetic.

## 4. Instalments and member payments

- On activation, generate every member’s complete schedule with due date, base amount, commission, total due, round number, and status.
- Every enrolled member must pay every scheduled instalment, including a member who skips a draw, has a claim reserved, or has already received an advance. Draw preferences affect claim order only.
- Members submit payment details and optional receipt image. Collector may approve or reject with a reason. Collector may also record cash received directly.
- Instalment statuses: `UNPAID`, `PENDING_VERIFICATION`, `PAID`, `REJECTED`, `OVERDUE`.
- Rejecting proof requires a reason and leaves an auditable submission history. A rejected instalment can be resubmitted.
- Overdue marking and due reminders run through Laravel Scheduler/cPanel cron. Collector can send manual reminders.

## 5. Group claims, requests, and draws

### 5.1 Core guarantees

- Every member is intended to receive one claim across the Ekub’s rounds.
- All members remain responsible for all instalments. Missing payment does not erase the debt; it affects draw eligibility unless the collector uses the unpaid-member override described below.
- A claim is not the same as a payout: a winner may be **Won / Unpaid** until money is actually disbursed.
- Draw and claim arrangement requests never automatically grant a round. The collector decides each special request. A rejection requires a recorded reason and notification to the member.

### 5.2 Special claim requests

All are requests made by a member and decided by the collector. The collector records the request, decision, time, and any reason.

- **Specific-round request:** a member requests a particular claim round. The collector announces the proposal to other Ekub members. Members can register disagreement in the app. Communication/negotiation occurs outside the app; the collector records the decision.
  - If no dispute is raised and the collector approves, assign the round directly to the requesting member, without a draw.
  - If disputed, the collector chooses either a normal draw among all eligible paid members or a draw limited to members who requested that round. The app records which pool was used and the result.
- **Skip this draw request:** if approved, the member is skipped for that round only and becomes eligible for the next draw, or may submit a specific-round request. This is not a payment skip.
- **Last-round/defer request:** if approved, reserve a late claim position. Requests are ordered first-come, first-served: the first accepted request reserves the final round; the next accepted request reserves the preceding round, and so on. If the requested slot is already taken, inform the member of the next available earlier position. The member may accept, submit a specific-round request, or remain in normal draws. The collector approves/rejects; rejection requires a reason.
- The collector may make/record an agreed special arrangement and must preserve the affected members and round in the audit record.

### 5.3 Draw readiness and collector authorization

- Automatic drawing is an Ekub option, **off by default**.
- The collector sets the draw schedule and reminder lead time during Ekub setup.
- Whether automatic drawing is on or off, notify the collector before the draw deadline and when a round becomes ready. State clearly whether automatic drawing is enabled.
- Every round requires explicit collector approval. If automatic mode is enabled and the collector approves, the system performs the random draw when the round is ready. If automatic mode is off, the notice asks the collector to start/record the manual draw.
- If any member has not paid, wait. The collector may explicitly override and run with eligible paid members only. Unpaid members remain liable for their instalments and are excluded from that draw.
- Continue reminders while collector approval/action is pending; never execute an automatic draw without per-round approval.
- Normal eligibility: member has not already received a claim, has no approved conflicting reservation/skip, and has paid the current round instalment.
- Automatic winner selection uses a secure random generator inside a locked database transaction. Manual/offline draw winner and notes are recorded with an audit trail.

## 6. Individual Savings and Credit Ekub

There is no draw. The member pays each scheduled instalment.

### 6.1 Early credit request paths

- Member may request credit in the app; collector reviews and approves/rejects it.
- Member may instead ask the collector in person or by phone. The collector enters the request in the app, and the member approves it in their app so both parties have a record. Approval is not implied by the collector entering the request.
- Once the credit is approved and actually disbursed, the collector records the payout, actual payment date, method/reference, and payment slip. The member confirms or disputes that payout record.
- The member continues paying the remaining scheduled instalments after the advance.

### 6.2 Maturity payout

- After all instalments are paid, mark the Ekub **Completed / Unpaid**. The payout date is not assumed in advance.
- Collector pays the saved total less the agreed commission, then records the actual payout, date, method/reference, and payment slip.
- Recipient confirms or disputes the record. Only confirmation settles the payout.

## 7. Payout record, confirmation, and dispute

This flow applies to **all payout types**: group draw winner, individual early credit, and individual maturity payout.

1. Collector records the payout after payment is actually made and attaches the payment slip. Record amount, recipient, type, actual date, payment method/reference, and collector identity.
2. Payout becomes **Awaiting Recipient Confirmation**. The recipient is the group winner or individual Ekub member receiving that payout.
3. Recipient may **Confirm** or **Dispute with a required reason**. No response leaves it awaiting confirmation indefinitely; it is not silently treated as settled.
4. A dispute is **Disputed** and retains the original collector record and recipient reason. The collector communicates and resolves it outside the app, then records the resolution and any corrected payout entry. The recipient confirms or disputes the corrected entry.
5. Keep an append-only audit trail. Do not overwrite the original payout, rejection, correction, or resolution.

Payout statuses: `NOT_PAID`, `AWAITING_RECIPIENT_CONFIRMATION`, `DISPUTED`, `RESOLUTION_RECORDED`, `CONFIRMED`. A claim can separately be `PENDING_REQUEST`, `PENDING_COLLECTOR_DECISION`, `AGREED`, `DRAW_REQUIRED`, `WON`, or `COMPLETED`.

## 8. Notifications and reporting

- Notifications cover due/overdue instalments, payment proof decisions, round readiness and impending deadline, auto-draw enabled/disabled, pending collector approval, special claim requests/disagreements/decisions, credit request and member approval, winner announcements, payout confirmation requests, disputes, and resolutions.
- Collector reports include collections and commissions, paid/unpaid matrix, overdue list, draw/claim history, reserved rounds, request decisions, and unpaid or disputed payouts.
- **Separate payout confirmation report** lists awaiting recipient confirmation, confirmed payouts, disputed payouts, dispute reason, and collector resolution/correction state.
- Member reports include schedules, payment history, claim proposals/decisions, winners/remaining claim pool, and their own payout records and statuses.
- Preserve read-only historical records for completed Ekubs.

## 9. Data and operational requirements

Core entities include users, Ekubs, Ekub memberships, instalments, payment submissions, claim/draw records, special claim requests and responses, payouts and payout audit events, and notifications. Add indexes for round/status and membership/draw eligibility queries. Enforce unique claim per Ekub round and prevent a member receiving multiple claims within one Ekub.

Use Laravel transactions and `lockForUpdate()` for payment approvals, draw/claim execution, credit disbursement, and payout recording/resolution. Store receipts and payout slips securely. Use HTTPS, role-scoped API routes, server-side validation, and safe image upload limits. Configure Africa/Addis_Ababa timezone and cPanel Scheduler cron. Provide a public app-version endpoint for the two APKs.

## 10. Delivery approach

Build and validate the backend domain and API first, then the shared Flutter codebase with collector/member flavors, then deploy to Yegara and verify complete end-to-end flows for both Ekub types, all claim exceptions, payment tracking, payout acknowledgement, reporting, and APK distribution.
