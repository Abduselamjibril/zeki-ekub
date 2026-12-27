<?php

namespace Tests\Feature;

use App\Models\EkubMember;
use App\Models\Instalment;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class IndividualCreditWorkflowTest extends TestCase
{
    use RefreshDatabase;

    private function fakePng(string $name = 'img.png'): UploadedFile
    {
        return UploadedFile::fake()->createWithContent(
            $name,
            base64_decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==')
        );
    }

    public function test_individual_credit_in_person_approval_early_disbursement_and_maturity_status(): void
    {
        Storage::fake('local');

        $collector = User::create([
            'full_name' => 'Collector',
            'phone_number' => '0911000000',
            'pin_hash' => '1234',
            'role' => 'COLLECTOR',
            'is_active' => true,
        ]);

        $member = User::create([
            'full_name' => 'Solo Saver',
            'phone_number' => '0944444444',
            'pin_hash' => '0000',
            'role' => 'MEMBER',
            'is_active' => true,
        ]);

        $ekubId = $this->actingAs($collector, 'sanctum')->postJson('/api/v1/collector/ekubs', [
            'name' => 'Daily Credit 2x',
            'type' => 'INDIVIDUAL_DAILY_CREDIT',
            'base_amount' => 500,
            'commission_type' => 'FIXED',
            'commission_value' => 20,
            'frequency' => 'DAILY',
            'total_rounds' => 2,
            'start_date' => '2026-03-01',
            'draw_reminder_lead_minutes' => 60,
        ])->assertCreated()->json('data.id');

        $this->actingAs($collector, 'sanctum')->postJson("/api/v1/collector/ekubs/{$ekubId}/members", [
            'user_ids' => [$member->id],
        ])->assertOk();

        $this->actingAs($collector, 'sanctum')->postJson("/api/v1/collector/ekubs/{$ekubId}/activate")->assertOk();

        // Collector enters in-person credit request -> member approves -> collector approves -> disburse
        $creditId = $this->actingAs($collector, 'sanctum')->postJson("/api/v1/collector/ekubs/{$ekubId}/credit-requests", [
            'member_user_id' => $member->id,
            'note' => 'Requested by phone',
        ])->assertCreated()->json('data.id');

        $this->actingAs($member, 'sanctum')->getJson('/api/v1/member/credit-requests')
            ->assertOk()
            ->assertJsonPath('data.data.0.status', 'PENDING_MEMBER_APPROVAL');

        $this->actingAs($member, 'sanctum')->postJson("/api/v1/member/credit-requests/{$creditId}/approve")
            ->assertOk()
            ->assertJsonPath('data.status', 'PENDING_COLLECTOR_DECISION');

        $this->actingAs($collector, 'sanctum')->postJson("/api/v1/collector/credit-requests/{$creditId}/decision", [
            'decision' => 'APPROVE',
        ])->assertOk()->assertJsonPath('data.status', 'APPROVED');

        $membership = EkubMember::where('ekub_id', $ekubId)->where('user_id', $member->id)->firstOrFail();

        $earlyPayoutId = $this->actingAs($collector, 'sanctum')->post("/api/v1/collector/memberships/{$membership->id}/payouts", [
            'payout_type' => 'EARLY_CREDIT',
            'amount' => 1000,
            'paid_at' => '2026-03-01 12:00:00',
            'credit_request_id' => $creditId,
            'slip' => $this->fakePng('credit-slip.png'),
        ])->assertCreated()->json('data.id');

        $this->actingAs($member, 'sanctum')->postJson("/api/v1/member/payouts/{$earlyPayoutId}/confirm")->assertOk();

        // Member still owes all remaining instalments
        $instalments = Instalment::where('ekub_id', $ekubId)->orderBy('round_number')->get();
        foreach ($instalments as $inst) {
            $this->actingAs($collector, 'sanctum')->postJson("/api/v1/collector/instalments/{$inst->id}/cash")->assertCreated();
        }

        // All instalments paid after confirmed early credit -> Ekub is COMPLETED and payout status is CONFIRMED
        $this->actingAs($collector, 'sanctum')->getJson("/api/v1/collector/ekubs/{$ekubId}")
            ->assertOk()
            ->assertJsonPath('data.status', 'COMPLETED')
            ->assertJsonPath('data.maturity_payout_status', 'CONFIRMED');
    }

    public function test_individual_savings_without_early_credit_shows_not_paid_until_maturity_confirmed(): void
    {
        Storage::fake('local');

        $collector = User::create([
            'full_name' => 'Collector',
            'phone_number' => '0911000000',
            'pin_hash' => '1234',
            'role' => 'COLLECTOR',
            'is_active' => true,
        ]);

        $member = User::create([
            'full_name' => 'Maturity Saver',
            'phone_number' => '0955555555',
            'pin_hash' => '0000',
            'role' => 'MEMBER',
            'is_active' => true,
        ]);

        $ekubId = $this->actingAs($collector, 'sanctum')->postJson('/api/v1/collector/ekubs', [
            'name' => 'Daily Maturity 2x',
            'type' => 'INDIVIDUAL_DAILY_CREDIT',
            'base_amount' => 500,
            'commission_type' => 'FIXED',
            'commission_value' => 20,
            'frequency' => 'DAILY',
            'total_rounds' => 2,
            'start_date' => '2026-03-01',
            'draw_reminder_lead_minutes' => 60,
        ])->assertCreated()->json('data.id');

        $this->actingAs($collector, 'sanctum')->postJson("/api/v1/collector/ekubs/{$ekubId}/members", [
            'user_ids' => [$member->id],
        ])->assertOk();
        $this->actingAs($collector, 'sanctum')->postJson("/api/v1/collector/ekubs/{$ekubId}/activate")->assertOk();

        $instalments = Instalment::where('ekub_id', $ekubId)->orderBy('round_number')->get();
        foreach ($instalments as $inst) {
            $this->actingAs($collector, 'sanctum')->postJson("/api/v1/collector/instalments/{$inst->id}/cash")->assertCreated();
        }

        // All instalments paid without early credit -> COMPLETED and NOT_PAID
        $this->actingAs($collector, 'sanctum')->getJson("/api/v1/collector/ekubs/{$ekubId}")
            ->assertOk()
            ->assertJsonPath('data.status', 'COMPLETED')
            ->assertJsonPath('data.maturity_payout_status', 'NOT_PAID');

        $membership = EkubMember::where('ekub_id', $ekubId)->where('user_id', $member->id)->firstOrFail();
        $maturityId = $this->actingAs($collector, 'sanctum')->post("/api/v1/collector/memberships/{$membership->id}/payouts", [
            'payout_type' => 'MATURITY',
            'amount' => 1000,
            'paid_at' => '2026-03-03 10:00:00',
            'slip' => $this->fakePng('maturity-slip.png'),
        ])->assertCreated()->json('data.id');

        $this->actingAs($member, 'sanctum')->postJson("/api/v1/member/payouts/{$maturityId}/confirm")->assertOk();

        $this->actingAs($collector, 'sanctum')->getJson("/api/v1/collector/ekubs/{$ekubId}")
            ->assertOk()
            ->assertJsonPath('data.maturity_payout_status', 'CONFIRMED');
    }
}
