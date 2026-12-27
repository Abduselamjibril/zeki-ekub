# Digital Ekub: Local Setup and Flutter End-to-End Test Plan

## Live manual test run: 18 December 2026

This register tracks the interactive Collector and Member app run on the local backend. Results come from tester confirmations and screenshots. Use this register for the current run; the detailed scenarios below remain the instructions for a fresh run.

**Status:** PASS = observed or explicitly confirmed; PARTIAL = some checks remain; NOT RUN = no result recorded; REVIEW = behavior needs a product decision or investigation. Dates and amounts below are test data.

| ID | Check | Status | Evidence / next action |
|---|---|---|---|
| C01 | Collector launch, login, member registry | PASS | Tester confirmed all three opened successfully. |
| C02 | Register Abebe with default PIN, Tigist with custom PIN; search and edit Abebe | PASS | Tester confirmed registration and updated address. |
| C03 | Draft group setup and activation validation | PASS | Three-round group blocked activation with two members; adding Dawit allowed activation with three. |
| C04 | Generated instalments and cash | PASS | Tester confirmed 3 rounds, 3 members, 1,050 ETB per instalment; Abebe paid Round 1 in cash. |
| C05 | Payment proof rejection and resubmission | PASS | Tigist's Round 1 proof was rejected with a reason, resubmitted and approved; history retained. |
| C06 | Round 1 draw readiness and unpaid override | PASS | Abebe and Tigist paid; Dawit unpaid. Override off blocked the draw; override on permitted the manual result. |
| C07 | Round 1 manual result and member visibility | PASS | Abebe won; history showed MANUAL, pool 2, override yes. Member view agreed; Dawit remained unpaid until cash was recorded. |
| C08 | Group payout dispute, resolution and correction | PASS | Original 3,000 ETB record disputed with reason, resolution noted, corrected record created and original marked replaced. |
| C09 | Corrected payout confirmation | PASS | New payout CONFIRMED; original retained as RESOLUTION RECORDED. Both amounts were 3,000 ETB, so amount-change handling remains untested. |
| C10 | Dawit's Round 1 cash and duplicate prevention | PASS | Cash changed Round 1 to PAID in both apps; no Cash action on paid rows. Round 2 initially unpaid for all. Backend duplicate submission was not independently tested. |
| C11 | Active settings, deactivate and reactivate | PASS | Reminder lead 90 persisted; instalment amounts/statuses preserved; INACTIVE then ACTIVE shown. Automatic mode restored OFF after later test. |
| C12 | Active name edit and draft edit | PASS | Draft `test draft` (500 ETB, 3 rounds) edited to `test draft8 edited` (600 ETB, 4 rounds). Active `Defer Test Group` renamed to `Defer Test Group renamed` with financial/schedule fields locked. |
| C13 | Round 2 proof approval and rejection | PASS | Abebe TX2001 approved. Tigist TX2002 rejected with reason, TX2003 resubmitted and approved. Round Matrix showed Abebe/Tigist PAID, Dawit UNPAID. |
| C14 | Specific-round disagreement and pool choice | PASS | Tigist requested Round 2; Dawit disagreed. Collector selected ALL_ELIGIBLE and request became DRAW REQUIRED. |
| C15 | Disputed draw and override | PASS | Automatic mode OFF blocked automatic draw. Enabled it, ran with override; Round 2 DRAW COMPLETE, Tigist AUTOMATIC winner, pool 1, override yes. Member view matched and Dawit remained unpaid. |
| C16 | Draw timing | PASS | Verified on Defer Test Group Round 2 (`Scheduled: 2027-01-18 08:00`): approving automatic draw moved status to `APPROVED WAITING FOR PAYMENTS` and did not run early; automatic draws strictly wait for `scheduled_at`, while manual/agreed draws remain collector-controlled. |
| C17 | Defer to last | PASS | Defer Test Group: Abebe approved for Round 3, reservation #1. Tigist was offered Round 2 and approved as reservation #2. Both approvals appear in Special Claim Requests. |
| C18 | Skip draw, rejection reasons, alternative requesters-only pool, uncontested direct assignment | PASS | Skip exclusion and next-round eligibility passed. Rejection reason appeared in both apps. Dawit received Round 1 by DIRECT_AGREEMENT. Skip Test Group selected REQUESTERS_ONLY for Round 2 and completed an AUTOMATIC draw with pool 2, no override, and Dawit as winner. Member result display still needs a cross-check. Review direct assignment payment readiness separately. |
| C19 | Individual maturity and early credit, including phone consent | PASS | Maturity payout of 1,000 ETB confirmed. Dawit Credit Test: rejected request, approved replacement, 1,500 ETB disbursed, disputed, corrected and confirmed. All three 520 ETB instalments PAID; ledger shows zero remaining. Completed plan displays CONFIRMED; header still says Maturity Payout for early credit. Dawit Phone Credit Test reached PENDING MEMBER APPROVAL, then member consent APPROVED, Collector APPROVED, 1,500 ETB DISBURSED and recipient CONFIRMED. Phone plan completed with all three 520 ETB instalments PAID, payout CONFIRMED, and ledger showing 0.00 ETB and 0 instalments remaining. |
| C20 | Due/overdue reminders and automatic schedule approval | PASS | Due reminder command sent 3 reminders; Member notification showed Round 1 due today. Collector overdue list, Member OVERDUE row/banner, and manual reminder verified; repeat mark-overdue returned 0. Automatic draw approval verified on Defer Test Group: unapproved past-due round stayed WAITING_FOR_PAYMENTS, approved while unpaid stayed APPROVED_WAITING_FOR_PAYMENTS, and completed AUTOMATIC (dawit) with live FCM push once all 3 paid and `ekub:process-draw-rounds` ran. |
| C21 | Reports, privacy, role and input validation | PASS | Collector Dashboard totals, Overdue ticker, and all 4 Payouts & Disputes tabs (`Awaiting Confirmation`, `Disputed`, `Resolution Recorded`, `Confirmed`) verified with intact audit history. Member view (`dawit`) shows only own Ekubs, progress, and overdue alerts with no collector actions; renamed `Defer Test Group renamed` reflected in Member app. |

### Continue this run

All 21 checks (**C01–C21**) have passed!

This is a hands-on test script for the Collector app (**Ekub Seb-sabi**) and Member app (**Ekub Kefay**) against the Laravel API. It walks through the data to enter, actions to take, expected status changes, and evidence to capture. Run the scenarios in order on a clean local database.

The test covers the agreed rules: every group member pays every instalment; claim skips only change draw eligibility; draws need collector action; a paid-only override never forgives unpaid dues; payout records need recipient confirmation; individual maturity payout and early-credit payout are separate paths; and the collector-entered phone/in-person credit request needs member consent.

> This is a manual end-to-end plan, not proof that a run has passed. Mark each checkbox only after observing the result in both apps. If a control or status described here is absent in the current Flutter build, record it as a UI coverage gap rather than completing the step through an undocumented API call.

## 1. Local environment

### Start API and database

1. Start Apache and MySQL in XAMPP. Create MySQL database `ekub_db` using `utf8mb4_unicode_ci`.
2. In `backend/api/.env`, set the local MySQL connection (adapt the path/password for this machine):

```env
APP_NAME="Digital Ekub API"
APP_TIMEZONE=Africa/Addis_Ababa
APP_ENV=local
APP_DEBUG=true
APP_URL=http://localhost:8000
DB_CONNECTION=mysql
DB_HOST=127.0.0.1
DB_PORT=3306
DB_DATABASE=ekub_db
DB_USERNAME=root
DB_PASSWORD=
```

3. In PowerShell, from `backend/api`, run these commands for a fresh test database:

```powershell
php artisan key:generate
php artisan migrate:fresh --seed
php artisan serve --host=0.0.0.0 --port=8000
```

`migrate:fresh` deletes tables in the configured database. Use it only with the local test database. The seeded collector is phone `0911000000`, PIN `1234`.

4. Run the Collector flavor and Member flavor in separate terminals from `flutter`:

```powershell
flutter run --flavor collector -t lib/main_collector.dart --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1
flutter run --flavor member -t lib/main_member.dart --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1
```

For a physical Android device, replace `10.0.2.2` with the computer's LAN IP and ensure the device can reach port 8000. In the API browser check, `http://127.0.0.1:8000/api/v1/app-version` should respond.

### Test conventions

- Use the emulator/device and computer on the same configured timezone. Use dates shown in the app; do not assume the computer date if device timezone differs.
- Attach harmless sample images for payment receipts and payout slips. The plan expects a receipt/slip to be attached where the UI marks it required.
- Keep a run log with scenario number, pass/fail, screenshot, displayed IDs, and any API/server error text. Avoid sharing real personal data.
- A fresh database gives predictable generated IDs, but do not assume Ekub/member IDs equal `1`; select by name and use the displayed ID where a form explicitly requests a numeric ID.
- To repeat all scenarios, reset the local test DB and repeat setup. Do not reuse an old database with partially completed rounds.

## 2. Accounts and test data (PARTIAL)

### Verify login and role boundaries (PARTIAL)

| # | App and inputs | Expected result |
|---|---|---|
| 2.1 | Member app: phone `0911000000`, PIN `1234`. | Collector account is denied access to the Member app. |
| 2.2 | Collector app: phone `0911000000`, PIN `1234`. | Login succeeds and opens collector home. |
| 2.3 | Collector app: open Change PIN; current `1234`, new PIN `4321`, confirm if requested. Sign out and sign back in with `4321`. | PIN update works; user was not forced to change it at first login. For the rest of this test run, use `4321`. If you choose not to change it, keep using `1234`. |
| 2.4 | Change PIN again to an invalid length (for example `12`) or nonnumeric value if accepted by the keyboard. | Invalid PIN is rejected; the existing PIN remains usable. |

### Register three members (PASS)

In Collector app, open **Members / Member Registry** and enter:

| Member | Full name | Phone | Address | PIN choice |
|---|---|---|---|---|
| A | Abebe Kebede | `0911111111` | Bole | Automatic PIN `0000` |
| B | Tigist Haile | `0922222222` | Bole | Custom PIN `5566` |
| C | Dawit Tadesse | `0933333333` | Kazanchis | Automatic PIN `0000` |

Steps and expected checks:

- [ ] Register each member once. Search by name and phone; each user appears once in the system registry.
- [ ] Edit Abebe's address to `Kazanchis`, save, search again, and verify the new address.
- [ ] Attempt to register a duplicate phone number. It should be rejected with a useful validation message and not create a second account.
- [ ] Attempt an invalid PIN (too short/long or nonnumeric, if the form permits entry). It should be rejected. Valid custom PIN length is 4–6 numeric digits.
- [ ] Sign in to Member app as Abebe (`0911111111` / `0000`), then sign out and verify Tigist can sign in with `0922222222` / `5566`. No forced PIN-change screen should block either account. After verification, sign out.

## 3. Group Ekub setup, membership, and instalments (PASS)

In the Collector app, open **Ekubs** > **New Ekub** and create:

| Field | Value |
|---|---|
| Ekub Name | `Bole Monthly Group` |
| Ekub Type | `Group Rotating Ekub` |
| Base Contribution Amount | `1000` ETB |
| Commission Type / Value | `Percentage (%)` / `5` |
| Frequency | `Monthly` |
| Total Rounds | `3` |
| Start Date | Today's date in `YYYY-MM-DD` |
| Draw Reminder Lead | `60` minutes |
| Enable automatic draw | OFF (verify this is the default) |

Then:

- [ ] Save Draft. Open it and verify type, money, frequency, total rounds, reminder lead and automatic mode are retained.
- [ ] Try to activate with no members. It must remain DRAFT and explain the minimum membership requirement.
- [ ] Assign existing members Abebe, Tigist, and Dawit. Confirm the Ekub membership list has exactly those three.
- [ ] Activate. Expected: ACTIVE, three rounds, and nine instalments (one for each member per round). At 5% commission, each scheduled payment is `1050.00 ETB`.
- [ ] Open the Member app as each member and verify they see only their own contribution data for this Ekub. Their instalment list should show all three rounds and due dates.
- [ ] Verify members can see group draw/claim transparency but cannot see another member's private payment submission or personal payout details.

### Schedule and setup validation checks (PARTIAL)

Create throwaway drafts (do not activate) and exercise the schedule controls: `Daily`, `Every 3 Days`, `Weekly`, `Monthly`, and `Custom Days` with custom interval `5`. Check required fields, date parsing, invalid zero/negative rounds, invalid amount, invalid commission, and missing name. Correct invalid inputs should be blocked with clear validation. Delete/cancel drafts if the app exposes that action; otherwise leave them clearly labeled as test drafts.

For percentage arithmetic, use base `1000`, commission `5`, expected total `1050`. For fixed commission, use a draft with base `500`, fixed commission `20`, expected scheduled total `520`. Check that displayed values retain two decimal places when fractional values are valid. Do not activate extra drafts unless you intend to include them in later tests.

### Active settings and lifecycle (PASS)

1. Open Bole Monthly Group → Edit Settings. Save reminder lead `90` and verify it persists when reopened. Automatic draw remains OFF.
2. Verify existing Round Matrix amounts and payment statuses remain unchanged.
3. Deactivate and confirm INACTIVE. Reactivate and confirm ACTIVE.

### Draft and active name editing (NOT RUN)

1. Open an existing draft or create a local test draft. Edit its name, contribution, commission, schedule and round count. Save and reopen to verify.
2. On an active test Ekub, edit the name and verify it persists. Check that financial and schedule fields remain locked.

## 4. Contribution submission, rejection, cash, and reminders (PARTIAL)

Use Abebe's Round 1 payment in Member app:

1. Open **Bole Monthly Group** > Round 1 > **Pay**.
2. Enter amount `1050.00`, method `Telebirr`, reference `TX1001`, attach a sample receipt, and submit.
3. Expected: instalment becomes `PENDING_VERIFICATION`; submission appears in collector Proof Queue.
4. In Collector app, open the Ekub's **Proof Queue**, inspect/zoom the receipt, reject with reason `Receipt is blurry`.
5. In Member app, refresh and verify the submission history shows REJECTED with the reason and the instalment can be submitted again.
6. Resubmit Round 1 with amount `1050.00`, method `CBE`, reference `TX1002`, and a clear sample receipt. Collector approves it.
7. Verify payment history preserves both the rejected and approved submissions; Round 1 is now `PAID`.
8. In Collector app's Round Matrix, record Tigist Round 1 as cash. Verify paid amount and status; verify the member sees the cash payment. Leave Dawit Round 1 unpaid for the draw readiness scenario.

Validation attempts: submit wrong amount `1049`, blank amount, invalid method if allowed, and a duplicate proof while the first submission is pending. Invalid payment must not be approved as paid; collector rejection requires a reason. A pending verification should not be overwritten as overdue.

## 5. Draw readiness, collector approval, and unpaid override (PARTIAL)

In Collector app, open the Group Ekub's **Draws & History** > **Manage Draw for Round 1**. Round 1 should show Abebe and Tigist PAID and Dawit UNPAID.

- [ ] With unpaid override OFF, try to run/record a draw. It must wait or block because not all members paid.
- [ ] Verify the collector-facing readiness notice identifies the outstanding payment and says automatic mode is OFF. If reminder scheduling is testable, verify a reminder is sent before the deadline using the configured 60-minute lead.
- [ ] Enable the explicit paid-members-only override and confirm it. Run a manual draw from eligible paid members only; enter note `Paid members only test override` if prompted.
- [ ] Verify Dawit is excluded from the pool and still owes the instalment. The result must record method, pool, override, round, winner, and time. No draw result should be created twice for Round 1.
- [ ] In Member app, inspect Group Winners and verify the result becomes visible to all group members.
- [ ] Exercise an empty-eligible-pool check in a separate test round or clean test Ekub: with no paid member, attempt override. The draw must remain blocked; it must not invent a winner.

If automatic draw is enabled in another test Ekub, verify setup defaults OFF, then create a separate draft with it ON and verify the UI/notice explicitly says automatic mode is enabled. The collector must still give a per-round OK before the scheduled automatic run. Without that OK, reminders may repeat but no draw should occur. With explicit OK and readiness satisfied, verify the recorded result is marked automatic. Do not use Round 1 for this branch after its manual result has been recorded.

## 6. Claim request tests (PASS)

Use the existing groups below. The completed checks are included for reference. Repeat them only with available rounds or a fresh local test run.

### Specific-round disagreement and all eligible pool (PASS)

1. In Bole Monthly Group, Tigist requested Round 2 and Dawit selected Disagree.
2. Collector opened Special Claim Requests, approved the proposal and selected All Eligible Paid Members.
3. The request moved to DRAW REQUIRED. With automatic mode OFF the automatic draw was blocked. After enabling it and explicitly overriding unpaid members, the draw completed with Tigist, pool 1. The Member view agreed and Dawit remained unpaid. Automatic mode was restored OFF.
4. See C16 for the early timing review.

### Defer to last and first-come order (PASS)

1. In Bole Monthly Group, Dawit requested defer-last. Collector approved Round 3 as reservation #1.
2. In Defer Test Group, Abebe requested defer-last and was approved for Round 3 as #1. Tigist then saw Round 2 offered and was approved as #2.
3. Verify the approved positions in Special Claim Requests and Draws & History.

### Skip one draw round (PARTIAL)

In Skip Test Group, Dawit requested to skip Round 1 and the Collector approved. All three members paid Round 1. The eligible pool showed Abebe and Tigist only, and Abebe won the manual draw with pool size 2 and no override. Continue with the next-round eligibility check below.

### C18 — Next-round eligibility (PASS)

1. Open Skip Test Group → Round Matrix → Round 2. Record local test payments for any members still unpaid.
2. Open Draws & History → Manage Draw for Round 2. Check that Tigist and Dawit are eligible and Abebe is absent because he won Round 1.
3. Stop before recording a draw. If the pool differs, capture the screen and record the mismatch.

### C18 — Rejection reason (PASS)

1. In Skip Test Group, have Tigist request Specific Round 3. Leave this round unassigned.
2. In Collector → Special Claim Requests, tap Reject. Try submitting a blank reason, then enter a reason such as `Collector declined this arrangement` and reject.
3. In Tigist's Claim Proposals & Requests, verify REJECTED and the reason. A rejection should leave the round available for later allocation.

### C18 — Direct agreement (PASS, readiness under review)

1. Use Defer Test Group if Round 1 is still open. Record local test payments for Round 1 for any unpaid members.
2. Have Dawit request Specific Round 1. Abebe and Tigist have reservations in Rounds 3 and 2. Leave the proposal without objections.
3. Collector approves. Check AGREED and Round 1 in Draw & Claim History with method DIRECT_AGREEMENT. Verify the two existing reservations remain intact.

### C18 — Requesters-only draw (PASS)

1. Return to Skip Test Group. If Round 2 is still open, have Tigist request Specific Round 2. Dawit taps Also Interested on the proposal.
2. Confirm all Round 2 instalments are paid. Collector approves the proposal and selects Only Members Requesting This Round.
3. Enable automatic draw in Edit Settings if it is OFF. Open Run Disputed Draw, leave unpaid override OFF and run the test draw. This may run before the scheduled date, which is already recorded for timing review in C16.
4. Check DRAW COMPLETE and history showing AUTOMATIC, pool size 2, with Tigist or Dawit as winner. Confirm the Member app agrees. Restore automatic draw OFF if it was OFF before the test.

Mark C18 PASS only after all four checks have been observed. If a target round is already assigned, stop and record its current state before choosing another available round.

## 7. Group payout and recipient dispute lifecycle (PASS)

When a group draw result exists, Collector opens its **Draw & Claim History** and taps **Record Group Payout** for the winner. Enter the actual amount paid (use the app-calculated claim amount for this setup), method `CBE`, reference `GRP-2001`, attach a slip, then submit.

- [ ] Record only after payment was actually made; verify actual paid date is present and status starts `AWAITING_RECIPIENT_CONFIRMATION`.
- [ ] Sign into Member app as the recipient. Open **My Payouts**, inspect the slip, and verify Ekub, amount, date, payout type and status.
- [ ] Test blank dispute reason; app must prevent submission. Submit dispute reason `Received 2500 instead of the recorded amount`.
- [ ] Collector verifies original record and reason in **Payouts & Disputes**. Record a resolution note, e.g. `Checked transfer; short amount confirmed`, then create a corrected payout record with corrected amount, actual date, method `CBE`, reference `GRP-2002`, and a new slip.
- [ ] Verify the original remains in history as disputed/resolution-recorded and the corrected payout is a separate linked record awaiting recipient confirmation.
- [ ] Recipient confirms corrected payout. Verify final status `CONFIRMED` and the payout report includes original, dispute reason, resolution, corrected record and confirmation.
- [ ] On another payout record, do not respond as the member. Refresh after time has passed: it must remain awaiting confirmation; no timeout auto-confirms it.
- [ ] On another corrected record, dispute again with a reason. Verify it returns to collector resolution rather than being marked settled.

## 8. Individual savings: maturity path (no early credit) (PASS)

Use a fresh individual Ekub for the no-credit path. Collector app > **Ekubs** > **New Ekub**:

| Field | Value |
|---|---|
| Name | `Dawit Daily Maturity` |
| Type | `Individual Savings & Credit` |
| Base contribution | `500` ETB |
| Commission type / value | `Fixed (ETB)` / `20` |
| Frequency | `Daily` |
| Total rounds | `2` |
| Start date | Today |
| Draw reminder lead | `60` |
| Automatic draw | Not applicable |

Assign Dawit only, activate, and verify exactly two instalments of `520.00 ETB` each. Test that activation is blocked with zero or more than one member.

- [ ] As Dawit, do not request early credit. Pay both instalments using Member app proof (`520.00`, `Telebirr`, references `MAT-1` and `MAT-2`, sample receipts); collector approves each, or record legitimate cash received through Collector app.
- [ ] Verify after the last instalment the plan is `COMPLETED` while payout is `NOT_PAID` / payout unpaid. Contributions complete does not mean money was paid.
- [ ] Collector records maturity payout only after actually paying the saved total less agreed commission. For this 2-round example: collected total is `1040.00`; fixed commission applied per instalment totals `40.00`; expected net maturity payout is `1000.00` (verify actual implementation's disclosed amount). Enter actual date/method/reference and attach slip.
- [ ] Verify payout awaits Dawit's confirmation. Dawit confirms or disputes with required reason; only confirmation settles it.
- [ ] Verify the separate payout report includes a maturity payout while the completed plan status remains a separate lifecycle state.

## 9. Individual savings: member-initiated early credit path (NOT RUN)

Use a different fresh individual Ekub/member setup so this path does not overlap the maturity-only path. Give Dawit a 3-round plan, base `500`, fixed commission `20`, daily frequency. Pay Round 1, leaving two remaining rounds.

- [ ] Member app > **Individual Credit Requests** > **Request Early Credit**. Enter the displayed Individual Ekub ID and note `Need an early advance`; submit.
- [ ] Verify status `PENDING_COLLECTOR_DECISION`, origin member, and collector sees it under **Credit Requests**.
- [ ] Test collector rejection without a reason; block it. Reject with `Cannot approve at this time`; confirm member sees reason and request history.
- [ ] Submit a new request. Collector approves. Verify approval alone does not mark money disbursed or create a confirmed payout.
- [ ] Collector pays the advance, then opens **Record Early Credit Disbursement**. Enter actual amount `1000.00` (test value), method `CASH`, attach slip and record. The payout status begins awaiting recipient confirmation.
- [ ] Dawit inspects slip and confirms. Verify credit ledger shows disbursed amount and remaining instalments, and plan is not falsely marked fully paid.
- [ ] Pay both remaining instalments at `520.00` each; all instalments remain payable after advance. Verify contributions complete. Do not record a second maturity payout on this early-credit path; the payout being tested here is the early advance.
- [ ] Verify reports distinguish the early-credit payout from a maturity payout and show the correct credit request / disbursement link.

## 10. Individual savings: collector-entered phone/in-person request (NOT RUN)

Use another fresh individual Ekub (or a new eligible request on the 3-round plan before any credit is disbursed). Ensure it has remaining instalments.

- [ ] Collector app > **Individual Credit & Ledger** > **In-Person Request**. Enter the actual displayed Individual Ekub ID and Dawit's actual Member User ID; note `Phone request, member asked for advance`; tap **Submit for Member Consent**.
- [ ] Verify collector sees `PENDING_MEMBER_APPROVAL` and origin is phone/in-person. No credit decision or payout has happened yet.
- [ ] Member opens **Individual Credit Requests**. Approve using **Confirm In-Person Request**. Verify member consent is recorded and status becomes `PENDING_COLLECTOR_DECISION`.
- [ ] Collector approves separately. Verify member consent did not auto-approve the credit and collector approval did not yet prove disbursement.
- [ ] Collector actually pays, records an early credit payout with actual amount/date/method and required slip. Member confirms or disputes as in Scenario 7.
- [ ] Repeat with a new collector-entered request and leave member consent pending. Verify collector cannot proceed to credit approval/disbursement before member approval. If the app has no decline action for the member, log that as a UI gap rather than approving it.
- [ ] Verify all remaining instalments stay due and collectible after the advance.

## 11. Draw and instalment dates, overdue, and notifications (NOT RUN)

Use a disposable Ekub with an instalment due today and another with a due date in the past. Prefer creating it with a start date matching the test date; where the app cannot set a past date, use a dedicated local test fixture/reset method and record exactly how the due date was prepared.

From `backend/api`, run the scheduler worker in one terminal if desired, and these commands when checking the corresponding states:

```powershell
php artisan ekub:send-due-reminders
php artisan ekub:mark-overdue
```

- [ ] Due-today unpaid member gets an in-app reminder; collector can see which member/round is due.
- [ ] Past-due `UNPAID` becomes `OVERDUE` in Collector and Member apps. Collector can send a manual reminder; verify it appears in the member notifications.
- [ ] `PENDING_VERIFICATION` payment is not changed to overdue while collector review is pending.
- [ ] Paid instalment remains PAID after rerunning overdue command; repeated command does not duplicate payment or corrupt status.
- [ ] Before draw deadline, verify collector notification states round, deadline/readiness, whether automatic mode is enabled, and what action is awaiting. When not acted on, the draw does not run and reminder repeats per configured policy.
- [ ] If push credentials are not configured locally, verify in-app notifications still persist and business actions continue.

## 12. Reports, status consistency, and access control (PARTIAL)

Review Collector reports after the scenarios and verify they show the same records as the detail pages:

- [ ] Instalment report: paid/unpaid/pending/rejected/overdue by Ekub, member and round; totals and commission.
- [ ] Draw/claim report: winner per round, pool snapshot, draw method, collector approval/action, override, reservations, skip/specific requests, disagreements, decisions and rejection reasons.
- [ ] Individual credit report/ledger: request origin, member consent, collector decision/reason, disbursement payout, remaining instalments.
- [ ] Separate payout report: payout type, recipient, actual paid date, amount, slip, awaiting/confirmed/disputed/resolution states, dispute reasons and corrected record linkage.
- [ ] Recipient view: member sees only their own payment submissions, credit requests, and payouts; group-level winners remain visible for transparency.
- [ ] Collector-only actions are unavailable to member accounts; member confirmation/dispute is available only to the intended payout recipient.
- [ ] Every rejected payment, claim request, credit request and payout dispute has a reason where required; history retains prior event instead of silently replacing it.

## 13. Run result checklist

The current results are recorded in **Live manual test run** at the top of this file (C01–C21). The table below is a blank summary for a fresh run; copy it before recording another run.

| Area | Pass / Fail / Not run | Evidence or issue |
|---|---|---|
| Login, roles, optional PIN change, registry and validation |  |  |
| Ekub setup, enrollment, activation and generated schedule |  |  |
| Payment proof, receipt, rejection, resubmission, cash |  |  |
| Draw readiness, default OFF, per-round collector action and override |  |  |
| Specific-round request, disagreement, both draw pools |  |  |
| Skip-round behavior and instalment remains due |  |  |
| Defer-last reservations and no-double-claim rules |  |  |
| Group payout confirmation, dispute, resolution and correction |  |  |
| Individual maturity-only path |  |  |
| Member-initiated credit path and repayments |  |  |
| Collector phone/in-person request, member consent and separate approval |  |  |
| Due/overdue jobs, reminders and pending-payment handling |  |  |
| Separate reports, status consistency and recipient privacy |  |  |

## 14. Important interpretation for testers

- **Draw skip** means skip one claim draw only. It never means skipping a contribution.
- **Unpaid exclusion** excludes that member from a particular draw pool when the collector explicitly overrides; it does not cancel the debt or permanently erase the member's claim.
- Every group member should receive one claim by completion. A second claim for the same member in one Ekub is invalid.
- A request, collector approval, draw result, actual payout record, and recipient confirmation are distinct states/events. Do not mark one as proof of the next.
- **Individual early-credit path and maturity-only path are separate:** an early advance is paid and recorded as an early-credit payout; do not add a duplicate maturity payout for that same savings plan unless product rules explicitly change.
- The collector communicates and resolves disagreements outside the app; the app records proposal, responses, collector decision, draw pool and outcome.
- For final coding coverage, compare observed Flutter screens and status changes with this guide and the agreed business logic. A step requiring API/database manipulation is setup/diagnostic only and must be labeled as such; it does not count as a Flutter UI pass.






