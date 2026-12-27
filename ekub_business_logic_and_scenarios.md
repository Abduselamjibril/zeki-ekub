# Digital Ekub: Business Logic and Scenarios

**Purpose:** Single reference for the product rules and user scenarios agreed for the Digital Ekub Management Platform. Use this alongside the SRS and implementation plans when implementing or reviewing code.

**Apps:** Seb-sabi Collector App and Ekub Kefay Member App  
**Backend:** Laravel REST API and MySQL  
**Currency:** ETB  
**Timezone:** Africa/Addis_Ababa

## 1. Roles and account rules

### Collector

- The deployment has one collector account.
- The collector creates Ekubs, registers users, links members to Ekubs, verifies contributions, handles special claim requests, authorizes or runs draws, approves credit requests, records payouts, resolves payout disputes, and reviews reports.

### Member

- A member account is created once and can be searched and linked to any suitable Ekub. A member can belong to multiple Ekubs.
- Member access is limited to that member’s own payments, requests, credit records, claims, and payouts, plus group transparency information made available to the Ekub.

### PIN

- Login uses phone number and a 4–6 digit numeric PIN. There is no OTP.
- At member creation, collector may choose a PIN or automatic assignment. Automatic PIN is `0000`.
- Changing a PIN after login is optional. The app must not force a change on first login.
- Store a secure hash of the PIN, never the raw PIN.

## 2. Ekub types

### Group Rotating Ekub

- Multiple members contribute on each scheduled round.
- Each round has one claim recipient. The ordinary path is a draw; agreed, collector-approved arrangements may assign a round directly or change a member’s draw order.
- The intended outcome is one claim for each member across the Ekub’s rounds.
- Every member owes every scheduled instalment, including a member who skips a draw, reserves a later claim, receives an earlier claim, or is excluded from one draw for non-payment.

### Individual Daily Savings and Credit Ekub

- One member contributes on a daily or configured schedule. There is no draw.
- The member can request an early credit advance. If all instalments are completed without an advance, the member becomes eligible for maturity payout.
- Completing contributions and receiving/confirming a payout are separate lifecycle events.

## 3. Setup and schedule workflow

1. Collector creates a draft Ekub with name, type, base contribution, commission type/value, frequency, custom interval if needed, number of rounds, start date, and any group draw schedule.
2. For group draws, automatic mode is an option and defaults **off**. Collector selects the reminder lead time.
3. Collector searches the user registry and links existing members, or registers a new member and chooses a PIN or automatic `0000`.
4. Activation validates enrollment: group Ekub has at least two members; individual savings/credit Ekub has exactly one.
5. Backend generates each member’s instalments with round number, due date, base amount, commission amount, total amount, and initial status `UNPAID`.
6. Percentage commission is calculated as base amount times percentage; fixed commission uses the agreed fixed amount. Use decimal-safe money calculations, never floating-point arithmetic.
7. If activation validation fails, leave the Ekub in draft and explain what must be fixed.

Supported frequencies: daily, every three days, weekly, monthly without date overflow, and custom number of days.

## 4. Contribution payment workflow

### Member proof submission

1. Member selects an unpaid, overdue, or rejected instalment.
2. Member enters amount and payment method, optional transaction reference, and optional receipt image.
3. Receipt is uploaded and the instalment becomes `PENDING_VERIFICATION` while the submission is `PENDING`.
4. Collector sees the submission and receipt, then approves or rejects it.

### Approval

- Approval requires a pending submission tied to the member’s instalment and an authorized collector.
- On approval, submission becomes `APPROVED`; instalment becomes `PAID` with paid timestamp.
- Notify the member and refresh relevant reports/readiness.
- Reject approval if submitted amount does not match the scheduled amount; ask the collector to reject with a reason so the member can correct and resubmit.

### Rejection

- Collector rejection requires a reason.
- Submission becomes `REJECTED`; instalment becomes `REJECTED` and may be resubmitted.
- Save the original submission and decision as audit history; notify the member with the reason.

### Cash payment

- If the collector receives cash in person, they can mark the instalment paid directly, optionally recording a reference.
- Create an auditable payment record with method `CASH`, collector, amount, and actual paid time; set instalment to `PAID` and notify the member.
- Prevent duplicate cash entries or cash entry when already pending verification or paid.

### Overdue

- A past-due `UNPAID` instalment becomes `OVERDUE` through a scheduled command.
- Due-today reminders and overdue alerts are sent to members.
- Collector may send a manual overdue reminder.
- A pending payment verification should not be changed to overdue while awaiting review.

## 5. Group claims, special requests, and draws

### Shared rules

- Claim allocation controls **when** a member gets a claim; it never waives their instalments.
- A member who has already received a claim cannot receive another in the same Ekub.
- The collector records special requests and decisions. The app records member responses but does not conduct negotiations or decide disputes.
- Every rejection of a special request requires a reason, preserved in history and shown to the member.

### Specific-round request

1. Member requests a named round.
2. Collector reviews and announces the proposal to other members.
3. Other enrolled members may register interest or disagreement in the app.
4. Collector communicates with members outside the app and records the decision.
5. If the collector approves and no disagreement/competing request is recorded, assign the round directly to the requester without a draw.
6. If disputed, collector chooses and records one draw pool:
   - all eligible paid members; or
   - only the members requesting that round.
7. Run the selected draw and record its pool, result, method, round, and collector action.
8. Members who do not receive that round remain eligible for their own later claim, subject to their claim history and approved arrangements.

### Skip-this-draw request

- Member asks to skip a particular draw round; collector approves or rejects.
- If approved, member is skipped for that draw only, then may be eligible in the next draw or submit a specific-round request.
- Payment for the skipped round remains due. “Skip” never means skip payment.
- A skip must not permanently remove the member from the claim pool.

### Defer-to-last request

- Member requests a late claim position; collector approves or rejects.
- Accepted requests are handled first-come, first-served: first accepted request gets the last round; the next accepted request gets the preceding available round, and so on.
- If the requested last position is already assigned, tell the member which next earlier position is available. The member can accept it, make a specific-round request, or remain in the normal draw process.
- Collector decision is required; the position is not reserved until approved.
- If no round remains, collector rejects with a reason or discusses another arrangement with the member and records the result.

### Draw schedule, reminders, and collector approval

- Collector chooses the schedule and reminder lead time during setup.
- Automatic draw is optional and defaults off.
- Notify collector before the deadline and when the round becomes ready. Notification clearly states whether automatic mode is enabled.
- **Every round requires an explicit collector OK/action.** Enabling automatic mode at Ekub setup does not authorize unattended draws.
- If automatic mode is enabled and the collector approves, the backend may perform the secure random draw when scheduled and ready.
- If automatic mode is off, notify the collector to start or record the manual draw.
- If collector has not acted, remind repeatedly; never draw without explicit approval.

### Payment readiness and override

- Normal readiness waits until all members have paid that round’s instalment.
- If any member is unpaid, do not draw yet. Notify collector of the outstanding payment state.
- Collector may explicitly override and run with **eligible paid members only**. Unpaid members remain liable and are excluded from this draw.
- If no member is eligible and paid, block the draw, notify the collector, and require a collector decision about the situation. Do not invent a winner or waive dues.
- The eligible pool excludes members who already received a claim, approved skip for this round, or have a conflicting approved reservation. It includes only members whose instalment is `PAID`, unless a later approved product rule explicitly changes that condition.

### Manual and automatic result records

- Automatic selection uses a secure random generator inside a transaction with row locks.
- Manual/offline result records the winner and collector notes.
- Persist the eligible pool snapshot, round, selected method, collector approval/action, any unpaid override, and timestamp.
- Enforce at most one claim result per Ekub round and at most one claim per member per Ekub.

## 6. Individual credit and maturity workflow

### Early credit request from member app

1. Member submits a request in the member app.
2. Collector reviews and approves or rejects it. Rejection requires a reason.
3. Approval alone is not proof of disbursement. When money is actually paid, collector records a payout with actual date, amount, method/reference, and payment slip.
4. Member confirms or disputes the payout record.
5. Member continues paying all remaining scheduled instalments after the advance.

### Early credit request made in person or by phone

1. Member asks collector outside the app, in person or by phone.
2. Collector enters the request into the collector app and marks its origin as in-person/phone.
3. Member receives an in-app prompt and approves it, creating a shared record.
4. Collector then reviews/approves the credit request; member approval of the request does not itself mean collector approval or payout.
5. After actual disbursement, collector records the payout and slip. Member confirms or disputes it.
6. Member continues all remaining instalments.

### Maturity payout

- Once all instalments are paid, mark the individual Ekub `COMPLETED` and payout `NOT_PAID`/not yet recorded.
- Collector later pays the member the saved total less the agreed commission, then records actual date, amount, method/reference, and payment slip.
- Recipient confirms or disputes the record. Do not invent or pre-fill an unknown payout date.

## 7. Common payout confirmation and dispute workflow

Applies to group draw claims, early credit advances, and individual maturity payouts.

1. Collector records the payout only after the payment is made and attaches the slip.
2. Store recipient, Ekub, payout type, amount, actual date, method/reference, slip, and collector.
3. Initial payout status is `AWAITING_RECIPIENT_CONFIRMATION`.
4. Recipient is the group winner or individual Ekub member receiving the money. No second collector approval is required.
5. Recipient may confirm or dispute with a required reason.
6. If no response, remain `AWAITING_RECIPIENT_CONFIRMATION` indefinitely; do not mark settled by timeout.
7. On dispute, status becomes `DISPUTED`. Preserve the original collector entry and recipient’s reason.
8. Collector communicates/resolves outside the app and records the resolution.
9. If correction is needed, create a corrected payout record linked to the original; do not overwrite the original record or dispute event.
10. Recipient reviews and confirms or disputes the corrected record.
11. Keep an append-only audit history of every payout event and state change.

Payout states: `NOT_PAID`, `AWAITING_RECIPIENT_CONFIRMATION`, `DISPUTED`, `RESOLUTION_RECORDED`, `CONFIRMED`.

## 8. Status reference

| Object | Statuses | Meaning |
|---|---|---|
| Ekub | `DRAFT`, `ACTIVE`, `COMPLETED` | Configuration, operating, or contribution period complete. Completion does not itself prove payout settlement. |
| Instalment | `UNPAID`, `PENDING_VERIFICATION`, `PAID`, `REJECTED`, `OVERDUE` | Contribution state. |
| Payment submission | `PENDING`, `APPROVED`, `REJECTED` | Evidence decision; preserve history. |
| Claim request | `PENDING_COLLECTOR_DECISION`, `APPROVED`, `REJECTED`, `AGREED`, `DRAW_REQUIRED`, `DRAW_COMPLETE` | Request/decision/draw process. Specific claim result is separate from payout. |
| Draw round | `WAITING_FOR_PAYMENTS`, `APPROVED_WAITING_FOR_PAYMENTS`, `COMPLETED`, `BLOCKED_EMPTY_POOL` | Readiness, collector approval/wait, result, or no eligible pool. |
| Credit request | `PENDING_MEMBER_APPROVAL`, `PENDING_COLLECTOR_DECISION`, `APPROVED`, `REJECTED`, `DISBURSED` | Request consent, collector decision, and actual disbursement. |
| Payout | `NOT_PAID`, `AWAITING_RECIPIENT_CONFIRMATION`, `DISPUTED`, `RESOLUTION_RECORDED`, `CONFIRMED` | Money transfer acknowledgement lifecycle. |

Do not conflate a won claim with payout status, completed contributions with paid maturity payout, collector approval of credit with actual disbursement, or payout record with recipient confirmation.

## 9. Reporting and transparency

### Collector reports

- Active/completed Ekubs, expected and collected totals, commission totals.
- Paid/unpaid/overdue payment matrix by round.
- Draw readiness, pool, exclusions, overrides, methods, winners, and historical claims.
- Special request queue, member responses/disagreement, collector decision and rejection reasons, accepted reservation order and positions.
- Credit request origin, member approval, collector decision, disbursement, and remaining instalments.
- Overdue list and manual reminders.
- **Separate payout report** with awaiting recipient confirmation, confirmed, disputed, resolution recorded, dispute reason, original/corrected linkage, and resolution.

### Member views

- Their enrolled Ekubs, schedule, contribution progress, and receipts.
- Group winners and claim/draw progress for transparency.
- Their claim requests and collector decisions/reasons; specific-round proposals and response controls.
- Their own credit requests and approval/disbursement status.
- Their payout record, slip, confirmation action, dispute reason, and resolution status.

## 10. Cross-cutting engineering rules

- Money uses decimal values and decimal-safe arithmetic (`DECIMAL(12,2)` storage); no floats.
- Use transactions and `lockForUpdate()` for payment approval, cash entry, draw/claim execution, credit disbursement, payout record/correction, and payout response/resolution.
- Validate actor role, ownership, Ekub membership, recipient identity, current state, and request scope on the backend for every action.
- Securely store receipt and payout slip images. Only the relevant collector and recipient can retrieve a payout slip; only the collector and submitting member can retrieve a payment proof.
- Store in-app notifications even if push delivery is unavailable. Missing FCM credentials must not break business operations.
- Schedule due reminders, overdue marking, draw deadline/readiness notices, and repeated pending-action reminders in the configured local timezone.
- Never treat app-provided state as authoritative; reload and validate state under lock before committing important actions.

## 11. Key acceptance scenarios

| Scenario | Expected result |
|---|---|
| New member uses automatic PIN | Account is created with hashed PIN `0000`; member can log in and may optionally change PIN. |
| Existing member is added to another Ekub | Reuse same user record; no duplicate phone account. |
| Group auto draw option omitted | It is saved disabled. |
| Auto draw enabled but collector has not approved this round | Notifications/reminders continue; no draw occurs. |
| Manual mode round becomes ready | Collector is notified and must start/record the draw. |
| Some members are unpaid | Wait and notify; draw only after all pay unless collector explicitly overrides. |
| Collector overrides unpaid members | Draw pool includes eligible paid members only; unpaid instalments remain owed. |
| Member skips draw | Member is skipped for that draw only; instalment remains due; can be eligible next round. |
| Specific-round request receives disagreement | Collector chooses all-eligible or requester-only draw and records the chosen pool. |
| Specific-round request has no disagreement and collector approves | Requested member is directly assigned the round, subject to valid claim/round constraints. |
| Two members request last position | Collector decides each; accepted late positions are ordered first-come, first-served, with next earlier available position offered when last is taken. |
| Special request rejected | Collector reason is required, saved, and notified to requester. |
| Member asks credit by phone | Collector enters it; member approves in app; collector separately decides; actual payment later gets a payout record. |
| Member completes individual instalments | Ekub is Completed / Unpaid until collector makes and records maturity payout. |
| Collector records any payout | It awaits recipient confirmation and includes actual date and slip. |
| Recipient disputes payout | Payout becomes Disputed; reason and original record are preserved; collector resolution/correction is auditable. |
| Recipient does not respond | Payout remains awaiting confirmation; it is not auto-settled. |
| Recipient confirms payout | Payout becomes Confirmed; completion/reporting can reflect settled state. |
| Duplicate draw or payout action races | Transaction/locking and uniqueness prevent duplicate claim/payout records. |
| No eligible paid draw members | Draw is blocked and collector is notified; no arbitrary winner is created. |

## 12. Open implementation checks

These are verification tasks, not new product rules:

- Confirm requester-only draw construction includes exactly members who requested/registered interest for the round, and not duplicate or unrelated requests.
- Confirm a direct specific-round assignment cannot conflict with an already assigned round, a prior claim, a reservation, or an unpaid-instalmement policy decision.
- Confirm accepted defer requests reserve positions without incorrectly creating a completed draw result before that scheduled round occurs.
- Confirm skipped-round requests are scoped to one draw and do not accidentally persist as permanent exclusions.
- Confirm the draw scheduler cannot repeatedly attempt a blocked round without an explicit collector resolution.
- Confirm recipient correction flow returns the original payout and corrected payout in history with clear statuses.
- Confirm Flutter routes/status labels and API model fields match backend responses; complete analyzer/build verification before release.
- Confirm production MySQL, FCM, APK URLs, HTTPS endpoint, and release signing setup.
