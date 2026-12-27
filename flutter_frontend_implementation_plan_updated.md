# Flutter Frontend Implementation Plan

**Project:** Digital Ekub Management Platform  
**Apps:** Ekub Seb-sabi (Collector) and Ekub Kefay (Member)  
**Stack:** Flutter 3.24+, Dart 3+, Riverpod, go_router, Dio  
**Backend:** Laravel REST API `/api/v1`

This updated plan reflects the agreed workflows. It supersedes earlier UI assumptions where they conflict.

## 1. App architecture

Build two Android flavors from one codebase with shared core, models, network client, and theme:

```text
lib/
  main_collector.dart
  main_member.dart
  core/{config,network,storage,theme,widgets}/
  shared/{models,auth,repositories}/
  features/collector/{dashboard,ekubs,members,payments,claims,draws,credit,payouts,reports}/
  features/member/{dashboard,ekubs,payments,claims,credit,payouts,notifications,reports}/
```

Use Dio bearer-token handling and structured API errors, secure token storage, role/flavor checks, retry/loading/empty states, currency/date formatters, receipt image compression, and zoomable receipt/slip viewing.

## 2. Shared authentication and member registry

- Phone + 4–6 digit PIN login; no OTP.
- Member PIN may be set by collector or automatically assigned as `0000`. PIN change is optional after login; do not force a change on first login.
- Collector can register a person once, then search the member registry and link that member to any suitable Ekub.
- Enforce app-role match after login and route to the correct app.

## 3. Collector workflows and screens

### Dashboard and Ekub setup

- Show active Ekubs, collection totals, pending proof decisions, pending draw actions, special claim requests, credit requests, and payout confirmations/disputes.
- Create either Group Rotating or Individual Daily Savings/Credit Ekub.
- Configure contribution, commission, frequency, rounds, start date, draw schedule, optional automatic draw (default off), and collector-selected reminder lead time.
- Register new members with set PIN or auto `0000`; search existing users and assign them.
- Activate only after enrollment count is valid; show generated schedule preview.

### Payments

- Verification queue with member, round, amount, method, zoomable receipt, approve, reject-with-required-reason.
- Record cash received directly.
- Payment statuses clearly distinguish unpaid, awaiting verification, paid, rejected, and overdue.
- All special draw arrangements leave instalment obligations intact; surface unpaid dues even when a member skipped a draw.

### Claims and group draws

- Show round readiness, due deadline, whether automatic mode is enabled, payments outstanding, eligible paid pool, exclusions, reserved claim positions, and pending collector approval.
- Send/see pre-deadline and ready notifications; repeat reminders while the collector has not acted.
- Wait for every member to pay. Provide a deliberate override action with confirmation that runs with eligible paid members only; display unpaid members as still owing and excluded.
- Automatic mode: a clear per-round **Approve automatic draw** action. After collector approval and readiness, backend performs secure random selection. Automatic mode never means unattended drawing.
- Manual mode: notify the collector when ready and offer start/record manual draw with winner and notes.
- Keep draw history with pool used, automatic/manual/direct-agreement/requester-only method, winner, date, override, and notes.

### Special claim arrangements

All requests are decided by the collector. Rejection requires a reason shown to the member.

- **Specific round:** collector records request and announces it to other Ekub members. Members can register disagreement/interest in-app. The app supports recording responses; communication and negotiation occur outside the app. Collector records outcome.
- If uncontested and approved, assign the round directly without a draw. If disputed, collector chooses draw among all eligible paid members or only members requesting that round. Show selected pool and record outcome.
- **Skip this draw:** collector reviews request; if approved, member is skipped this round only and becomes eligible next draw or can request a specific round. Clarify in UI that all instalments remain due.
- **Defer/last claim:** accepted requests use first-come-first-served ordering: first accepted request reserves last round, next the preceding round. If occupied, show next available earlier round and ask member whether they accept, want a specific-round request, or prefer normal draws. Collector records approval/rejection and reason.
- Show claims separately from payouts: a winner can be won/unpaid until payout is made.

### Individual savings and credit

- Show savings progress, instalments remaining, credit request status, maturity eligibility, and completed/unpaid state.
- Member-started credit requests appear for collector review.
- For in-person/phone member requests, collector creates a request and member approves in their app; show origin and member consent status.
- Collector may approve/reject and records disbursement only after paying, attaching slip. Member continues remaining instalments.
- After all instalments are paid, show **Completed — payout unpaid**. The collector later records maturity payout after paying the member, net of commission, with actual date and slip.

### Payouts and reports

- Payout recording covers group draw claim, early credit, and maturity payout. Collector enters recipient, amount, actual paid date, payment method/reference, and attaches slip after disbursement.
- Separate payout queue/report tabs: **Awaiting recipient confirmation**, **Disputed**, **Resolution recorded**, **Confirmed**. Do not mark settled on collector entry alone.
- Display recipient’s dispute reason and original collector entry. Collector records resolution/correction without erasing history; recipient confirms or disputes the corrected record.
- Dashboard and reports include collections, commissions, instalment matrix, overdue reminders, claim/draw history, reserved rounds, decision reasons, credit balances, and payout status report.

## 4. Member workflows and screens

### Home and instalments

- Cards for enrolled Ekubs, contribution and commission, next due date, progress, and claim/payout state.
- Instalment list with unpaid, pending verification, paid, rejected, overdue. Member submits amount, method, reference, and compressed receipt for unpaid/rejected rounds.
- Clearly communicate that skipping a draw does not skip a payment.

### Claim proposals and decisions

- View specific-round proposal notifications and register interest/disagreement for that round.
- See collector’s recorded decision and reason for approved/rejected specific-round, skip, or defer requests.
- For an approved in-person/phone credit request entered by collector, review and approve it in-app so there is a member-side record.

### Individual credit and payouts

- Member can create an in-app early-credit request and follow collector decision.
- View all payout records addressed to them: group claim, early credit, maturity payout.
- For each collector-recorded payout, inspect slip/details, then confirm or dispute with a required reason. No response remains awaiting confirmation.
- Show dispute status and collector-recorded resolution/corrected record. Never imply payment is settled while awaiting confirmation or disputed.

### Transparency and notifications

- Group member can see winners/round history, claim pool status, and announced special-round requests.
- In-app inbox for payments, draw deadlines/decisions, credit, and payout confirmation actions.

## 5. Models, state, and API integration

Create models for `User`, `Ekub`, `EkubMember`, `Instalment`, `PaymentSubmission`, `ClaimRequest`, `ClaimResponse`, `Draw/Claim`, `CreditRequest`, `Payout`, `PayoutEvent`, and `AppNotification`.

Use backend-defined statuses rather than locally inferred state. In particular, keep separate state for instalment payment, claim decision/result, individual Ekub completion, and payout confirmation. Add repository/provider actions for collector approval, override, member disagreement, payout confirmation/dispute, and resolution refresh.

## 6. Build sequence

1. Create flavors, auth, secure storage, networking, shared models and design system.
2. Implement collector registry, Ekub setup, member assignment and schedule views.
3. Implement payment proof and cash entry screens.
4. Implement special claim request, member response, collector decision, readiness and draw flows.
5. Implement individual credit and shared payout confirmation/dispute flows.
6. Implement separate reports, notifications, app-version check, and release APK configuration.
7. Verify both flavors against backend workflows, including no-response and disputed payout states.

## 7. Acceptance behavior

- Automatic draw setting starts off and requires collector approval every round.
- Manual mode also notifies collector when ready. No draw happens until collector starts it.
- Draw waits for all instalments unless collector explicitly overrides to eligible paid members only.
- Every special arrangement is a request with collector decision; rejection requires a reason.
- All scheduled payments remain due regardless of draw choice or credit advance.
- Payout requires recipient confirmation; dispute requires reason; no response stays awaiting confirmation.
- Individual Ekub becomes Completed / Unpaid after last instalment, not when payout is eventually recorded.
