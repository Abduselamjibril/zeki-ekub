<?php

namespace App\Http\Controllers\Api\V1\Collector;

use App\Http\Controllers\Controller;
use App\Models\DrawRound;
use App\Models\Ekub;
use App\Services\DrawService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class DrawRoundController extends Controller
{
    public function show(Request $request, Ekub $ekub, int $round): JsonResponse
    {
        abort_unless($ekub->collector_id === $request->user()->id, 404);
        $drawRound = DrawRound::query()->where('ekub_id', $ekub->id)->where('round_number', $round)->firstOrFail();
        $members = $ekub->members()->with(['user:id,full_name,phone_number', 'instalments' => fn ($q) => $q->where('round_number', $round)])->get();
        $paid = $members->filter(fn ($member) => $member->instalments->first()?->status === 'PAID')->values();
        $skipUserIds = $ekub->claimRequests()->where('request_type', 'SKIP_ROUND')
            ->where('requested_round', $round)->where('status', 'APPROVED')
            ->with('member:id,user_id')->get()->pluck('member.user_id')->all();
        $deferredElsewhereIds = $ekub->claimRequests()->where('request_type', 'DEFER_LAST')
            ->where('status', 'APPROVED')->where('resolved_round', '!=', $round)
            ->with('member:id,user_id')->get()->pluck('member.user_id')->all();

        return response()->json(['success' => true, 'message' => 'Draw round status.', 'data' => [
            'draw_round' => $drawRound,
            'automatic_draw_enabled' => $ekub->automatic_draw_enabled,
            'all_members_paid' => $paid->count() === $members->count(),
            'paid_members' => $paid->pluck('user'),
            'unpaid_members' => $members->reject(fn ($member) => $member->instalments->first()?->status === 'PAID')->pluck('user'),
            'eligible_paid_members' => $paid->filter(fn ($member) =>
                $member->claim_state === 'NOT_CLAIMED'
                && ! in_array($member->user_id, $skipUserIds, true)
                && ! in_array($member->user_id, $deferredElsewhereIds, true)
            )->pluck('user')->values(),
        ]]);
    }

    public function approveAutomatic(Request $request, Ekub $ekub, int $round, DrawService $draws): JsonResponse
    {
        abort_unless($ekub->collector_id === $request->user()->id, 404);
        abort_unless($ekub->automatic_draw_enabled, 422, 'Automatic draw is disabled for this Ekub.');
        $data = $request->validate(['override_unpaid' => ['sometimes', 'boolean']]);
        $drawRound = DrawRound::query()->where('ekub_id', $ekub->id)->where('round_number', $round)->firstOrFail();
        if ($drawRound->status === 'COMPLETED') abort(409, 'This round already has a result.');
        $drawRound->update([
            'status' => 'APPROVED_WAITING_FOR_PAYMENTS',
            'approved_by' => $request->user()->id,
            'approved_at' => now(),
            'override_unpaid' => $data['override_unpaid'] ?? false,
        ]);

        $allPaid = ! $ekub->instalments()->where('round_number', $round)->where('status', '!=', 'PAID')->exists();
        if ($drawRound->scheduled_at->lte(now()) && ($allPaid || $drawRound->override_unpaid)) {
            $draw = $draws->run($ekub->id, $round, $request->user(), 'AUTOMATIC', $drawRound->override_unpaid);
            $drawRound->update(['status' => 'COMPLETED', 'draw_id' => $draw->id]);
            return response()->json(['success' => true, 'message' => 'Approved automatic draw completed.', 'data' => $draw]);
        }

        return response()->json(['success' => true, 'message' => 'Approval recorded. The automatic draw will wait for the scheduled time and required payment readiness.', 'data' => $drawRound->fresh()]);
    }

    public function runManual(Request $request, Ekub $ekub, int $round, DrawService $draws): JsonResponse
    {
        abort_unless($ekub->collector_id === $request->user()->id, 404);
        $data = $request->validate([
            'winner_user_id' => ['required', 'integer', 'exists:users,id'],
            'override_unpaid' => ['sometimes', 'boolean'],
            'notes' => ['nullable', 'string', 'max:2000'],
        ]);
        $drawRound = DrawRound::query()->where('ekub_id', $ekub->id)->where('round_number', $round)->firstOrFail();
        $drawRound->update(['approved_by' => $request->user()->id, 'approved_at' => now(), 'override_unpaid' => $data['override_unpaid'] ?? false]);
        $draw = $draws->run($ekub->id, $round, $request->user(), 'MANUAL', $drawRound->override_unpaid, $data['winner_user_id'], $data['notes'] ?? null);
        $drawRound->update(['status' => 'COMPLETED', 'draw_id' => $draw->id]);

        return response()->json(['success' => true, 'message' => 'Manual draw recorded.', 'data' => $draw]);
    }
}
