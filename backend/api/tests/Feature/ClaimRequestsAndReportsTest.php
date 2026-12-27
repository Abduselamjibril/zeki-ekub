<?php

namespace Tests\Feature;

use App\Models\Instalment;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class ClaimRequestsAndReportsTest extends TestCase
{
    use RefreshDatabase;

    public function test_claim_requests_proposals_reservations_and_reports(): void
    {
        $collector = User::create([
            'full_name' => 'Collector',
            'phone_number' => '0911000000',
            'pin_hash' => '1234',
            'role' => 'COLLECTOR',
            'is_active' => true,
        ]);

        $m1 = User::create(['full_name' => 'M1', 'phone_number' => '0911111111', 'pin_hash' => '0000', 'role' => 'MEMBER', 'is_active' => true]);
        $m2 = User::create(['full_name' => 'M2', 'phone_number' => '0922222222', 'pin_hash' => '0000', 'role' => 'MEMBER', 'is_active' => true]);
        $m3 = User::create(['full_name' => 'M3', 'phone_number' => '0933333333', 'pin_hash' => '0000', 'role' => 'MEMBER', 'is_active' => true]);

        $ekubId = $this->actingAs($collector, 'sanctum')->postJson('/api/v1/collector/ekubs', [
            'name' => 'Group Claims',
            'type' => 'GROUP_ROTATING',
            'base_amount' => 500,
            'commission_type' => 'FIXED',
            'commission_value' => 10,
            'frequency' => 'WEEKLY',
            'total_rounds' => 3,
            'start_date' => '2026-04-01',
            'draw_reminder_lead_minutes' => 60,
        ])->assertCreated()->json('data.id');

        $this->actingAs($collector, 'sanctum')->postJson("/api/v1/collector/ekubs/{$ekubId}/members", [
            'user_ids' => [$m1->id, $m2->id, $m3->id],
        ])->assertOk();
        $this->actingAs($collector, 'sanctum')->postJson("/api/v1/collector/ekubs/{$ekubId}/activate")->assertOk();

        // M1 requests DEFER_LAST -> collector approves -> takes round 3 (reservation_order = 1)
        $deferId = $this->actingAs($m1, 'sanctum')->postJson("/api/v1/member/ekubs/{$ekubId}/claim-requests", [
            'request_type' => 'DEFER_LAST',
        ])->assertCreated()->json('data.id');

        $this->actingAs($collector, 'sanctum')->postJson("/api/v1/collector/claim-requests/{$deferId}/decision", [
            'decision' => 'APPROVE',
        ])->assertOk()->assertJsonPath('data.resolved_round', 3)->assertJsonPath('data.reservation_order', 1);

        // Round 3 should remain WAITING_FOR_PAYMENTS (not COMPLETED early)
        $this->assertDatabaseHas('draw_rounds', [
            'ekub_id' => $ekubId,
            'round_number' => 3,
            'status' => 'WAITING_FOR_PAYMENTS',
        ]);

        // Collector reserved-positions report shows M1's reservation
        $this->actingAs($collector, 'sanctum')->getJson("/api/v1/collector/reports/ekubs/{$ekubId}/reserved-positions")
            ->assertOk()
            ->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.resolved_round', 3);

        // M2 proposes SPECIFIC_ROUND for round 1 -> M3 sees it in open_proposals and disagrees -> collector runs disputed draw
        $specId = $this->actingAs($m2, 'sanctum')->postJson("/api/v1/member/ekubs/{$ekubId}/claim-requests", [
            'request_type' => 'SPECIFIC_ROUND',
            'requested_round' => 1,
            'note' => 'Need round 1 urgently',
        ])->assertCreated()->json('data.id');

        $this->actingAs($m3, 'sanctum')->getJson('/api/v1/member/claim-requests')
            ->assertOk()
            ->assertJsonCount(1, 'data.open_proposals');

        $this->actingAs($m3, 'sanctum')->postJson("/api/v1/member/claim-requests/{$specId}/response", [
            'response' => 'DISAGREE',
            'comment' => 'I also need round 1',
        ])->assertOk();

        $this->actingAs($collector, 'sanctum')->postJson("/api/v1/collector/claim-requests/{$specId}/decision", [
            'decision' => 'APPROVE',
            'resolution_method' => 'REQUESTERS_ONLY',
        ])->assertOk()->assertJsonPath('data.status', 'DRAW_REQUIRED');

        // Pay round 1 for M2 and M3
        foreach ([$m2->id, $m3->id] as $uid) {
            $inst = Instalment::where('ekub_id', $ekubId)->where('user_id', $uid)->where('round_number', 1)->firstOrFail();
            $this->actingAs($collector, 'sanctum')->postJson("/api/v1/collector/instalments/{$inst->id}/cash")->assertCreated();
        }

        $this->actingAs($collector, 'sanctum')->postJson("/api/v1/collector/claim-requests/{$specId}/run-draw", [
            'draw_method' => 'MANUAL',
            'override_unpaid' => true,
            'winner_user_id' => $m2->id,
        ])->assertOk()->assertJsonPath('data.status', 'DRAW_COMPLETE');

        // Collector exception-decisions report shows both decided requests
        $this->actingAs($collector, 'sanctum')->getJson("/api/v1/collector/reports/ekubs/{$ekubId}/exception-decisions")
            ->assertOk()
            ->assertJsonCount(2, 'data');
    }
}
