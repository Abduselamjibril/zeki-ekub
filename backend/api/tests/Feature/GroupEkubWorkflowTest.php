<?php

namespace Tests\Feature;

use App\Models\Ekub;
use App\Models\EkubMember;
use App\Models\Instalment;
use App\Models\Payout;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class GroupEkubWorkflowTest extends TestCase
{
    use RefreshDatabase;

    private function createCollector(): User
    {
        return User::create([
            'full_name' => 'Collector',
            'phone_number' => '0911000000',
            'pin_hash' => '1234',
            'role' => 'COLLECTOR',
            'is_active' => true,
        ]);
    }

    private function createMember(string $name, string $phone): User
    {
        return User::create([
            'full_name' => $name,
            'phone_number' => $phone,
            'pin_hash' => '0000',
            'role' => 'MEMBER',
            'is_active' => true,
        ]);
    }

    private function fakePng(string $name = 'img.png'): UploadedFile
    {
        return UploadedFile::fake()->createWithContent(
            $name,
            base64_decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==')
        );
    }

    public function test_group_ekub_draft_crud_activation_payments_draws_and_payout_dispute_lifecycle(): void
    {
        Storage::fake('local');

        $collector = $this->createCollector();
        $m1 = $this->createMember('Member One', '0911111111');
        $m2 = $this->createMember('Member Two', '0922222222');
        $m3 = $this->createMember('Member Three', '0933333333');

        // Draft Ekub CRUD
        $createRes = $this->actingAs($collector, 'sanctum')->postJson('/api/v1/collector/ekubs', [
            'name' => 'Group Monthly',
            'type' => 'GROUP_ROTATING',
            'base_amount' => 1000,
            'commission_type' => 'PERCENTAGE',
            'commission_value' => 5,
            'frequency' => 'MONTHLY',
            'total_rounds' => 3,
            'start_date' => '2026-01-31',
            'draw_reminder_lead_minutes' => 60,
        ])->assertCreated();

        $ekubId = $createRes->json('data.id');
        $this->assertFalse($createRes->json('data.automatic_draw_enabled'));

        $this->actingAs($collector, 'sanctum')->patchJson("/api/v1/collector/ekubs/{$ekubId}", [
            'name' => 'Group Monthly Updated',
        ])->assertOk()->assertJsonPath('data.name', 'Group Monthly Updated');

        $this->actingAs($collector, 'sanctum')->postJson("/api/v1/collector/ekubs/{$ekubId}/members", [
            'user_ids' => [$m1->id, $m2->id, $m3->id],
        ])->assertOk();

        $this->actingAs($collector, 'sanctum')->postJson("/api/v1/collector/ekubs/{$ekubId}/activate")
            ->assertOk()
            ->assertJsonPath('data.status', 'ACTIVE');

        // Active Ekub allows safe setting updates (name, automatic_draw_enabled) and deactivate/reactivate
        $this->actingAs($collector, 'sanctum')->patchJson("/api/v1/collector/ekubs/{$ekubId}", [
            'name' => 'Group Monthly Live',
            'automatic_draw_enabled' => true,
        ])->assertOk()->assertJsonPath('data.automatic_draw_enabled', true);

        $this->actingAs($collector, 'sanctum')->patchJson("/api/v1/collector/ekubs/{$ekubId}", [
            'base_amount' => 2000,
        ])->assertStatus(422);

        $this->actingAs($collector, 'sanctum')->postJson("/api/v1/collector/ekubs/{$ekubId}/deactivate")
            ->assertOk()->assertJsonPath('data.status', 'INACTIVE');

        $this->actingAs($collector, 'sanctum')->postJson("/api/v1/collector/ekubs/{$ekubId}/reactivate")
            ->assertOk()->assertJsonPath('data.status', 'ACTIVE');

        // Restore automatic_draw_enabled=false for the rest of the manual-draw test
        $this->actingAs($collector, 'sanctum')->patchJson("/api/v1/collector/ekubs/{$ekubId}", [
            'automatic_draw_enabled' => false,
        ])->assertOk();

        // Member submits payment for round 1, collector rejects then member resubmits and collector approves
        $inst1 = Instalment::where('ekub_id', $ekubId)->where('user_id', $m1->id)->where('round_number', 1)->firstOrFail();
        $this->assertEquals('1050.00', $inst1->total_amount);

        $sub1 = $this->actingAs($m1, 'sanctum')->post("/api/v1/member/instalments/{$inst1->id}/submit", [
            'submitted_amount' => 1050,
            'payment_method' => 'TELEBIRR',
            'receipt' => $this->fakePng('receipt.png'),
        ])->assertCreated()->json('data.id');

        $this->actingAs($collector, 'sanctum')->postJson("/api/v1/collector/payments/{$sub1}/reject", [
            'reason' => 'Blurry image',
        ])->assertOk();

        $sub2 = $this->actingAs($m1, 'sanctum')->post("/api/v1/member/instalments/{$inst1->id}/submit", [
            'submitted_amount' => 1050,
            'payment_method' => 'TELEBIRR',
            'receipt' => $this->fakePng('receipt2.png'),
        ])->assertCreated()->json('data.id');

        $this->actingAs($collector, 'sanctum')->postJson("/api/v1/collector/payments/{$sub2}/approve")->assertOk();

        // Member 2 pays cash; Member 3 is unpaid
        $inst2 = Instalment::where('ekub_id', $ekubId)->where('user_id', $m2->id)->where('round_number', 1)->firstOrFail();
        $this->actingAs($collector, 'sanctum')->postJson("/api/v1/collector/instalments/{$inst2->id}/cash")->assertCreated();

        // Automatic draw cannot run when disabled
        $this->actingAs($collector, 'sanctum')
            ->postJson("/api/v1/collector/ekubs/{$ekubId}/draw-rounds/1/approve-automatic")
            ->assertStatus(422);

        // Manual draw fails without override when m3 is unpaid
        $this->actingAs($collector, 'sanctum')
            ->postJson("/api/v1/collector/ekubs/{$ekubId}/draw-rounds/1/run-manual", [
                'winner_user_id' => $m1->id,
            ])->assertStatus(422);

        // With override_unpaid = true, unpaid m3 cannot win, paid m1 can win
        $this->actingAs($collector, 'sanctum')
            ->postJson("/api/v1/collector/ekubs/{$ekubId}/draw-rounds/1/run-manual", [
                'winner_user_id' => $m3->id,
                'override_unpaid' => true,
            ])->assertStatus(422);

        $drawRes = $this->actingAs($collector, 'sanctum')
            ->postJson("/api/v1/collector/ekubs/{$ekubId}/draw-rounds/1/run-manual", [
                'winner_user_id' => $m1->id,
                'override_unpaid' => true,
                'notes' => 'Override due to unpaid member 3',
            ])->assertOk();

        $drawId = $drawRes->json('data.id');

        // Member dashboard shows group_winners for all members
        $this->actingAs($m2, 'sanctum')->getJson("/api/v1/member/ekubs/{$ekubId}")
            ->assertOk()
            ->assertJsonCount(1, 'data.group_winners');

        // Payout workflow: record -> dispute by recipient -> correct -> confirm by recipient
        $membership1 = EkubMember::where('ekub_id', $ekubId)->where('user_id', $m1->id)->firstOrFail();
        $payoutId = $this->actingAs($collector, 'sanctum')->post("/api/v1/collector/memberships/{$membership1->id}/payouts", [
            'payout_type' => 'GROUP_CLAIM',
            'amount' => 3000,
            'paid_at' => '2026-02-01 10:00:00',
            'payment_method' => 'CBE',
            'draw_id' => $drawId,
            'slip' => $this->fakePng('slip1.png'),
        ])->assertCreated()->json('data.id');

        // Non-recipient cannot confirm or dispute
        $this->actingAs($m2, 'sanctum')->postJson("/api/v1/member/payouts/{$payoutId}/confirm")
            ->assertStatus(422);

        // Recipient disputes with reason
        $this->actingAs($m1, 'sanctum')->postJson("/api/v1/member/payouts/{$payoutId}/dispute", [
            'reason' => 'Received 2500 instead of 3000',
        ])->assertOk()->assertJsonPath('data.status', 'DISPUTED');

        // Collector records resolution note first, then recipient re-disputes, then collector resolves & corrects
        $this->actingAs($collector, 'sanctum')->postJson("/api/v1/collector/payouts/{$payoutId}/resolve", [
            'resolution' => 'Check your bank app',
        ])->assertOk()->assertJsonPath('data.status', 'RESOLUTION_RECORDED');

        $this->actingAs($m1, 'sanctum')->postJson("/api/v1/member/payouts/{$payoutId}/dispute", [
            'reason' => 'Still missing 500 ETB',
        ])->assertOk()->assertJsonPath('data.status', 'DISPUTED');

        $this->actingAs($collector, 'sanctum')->postJson("/api/v1/collector/payouts/{$payoutId}/resolve", [
            'resolution' => 'Sending remaining 500 now',
        ])->assertOk()->assertJsonPath('data.status', 'RESOLUTION_RECORDED');

        // Collector records corrected payout even from RESOLUTION_RECORDED
        $correctedId = $this->actingAs($collector, 'sanctum')->post("/api/v1/collector/payouts/{$payoutId}/correct", [
            'resolution' => 'Sent remaining 500',
            'amount' => 3000,
            'paid_at' => '2026-02-01 14:00:00',
            'payment_method' => 'CBE',
            'slip' => $this->fakePng('slip2.png'),
        ])->assertCreated()->json('data.id');

        $this->assertEquals('RESOLUTION_RECORDED', Payout::findOrFail($payoutId)->status);

        // Recipient confirms corrected payout
        $this->actingAs($m1, 'sanctum')->postJson("/api/v1/member/payouts/{$correctedId}/confirm")
            ->assertOk()
            ->assertJsonPath('data.status', 'CONFIRMED');
    }
}
