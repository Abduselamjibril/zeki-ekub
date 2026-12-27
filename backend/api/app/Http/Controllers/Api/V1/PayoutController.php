<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\Payout\CorrectPayoutRequest;
use App\Http\Requests\Api\V1\Payout\RecordPayoutRequest;
use App\Http\Resources\Api\V1\PayoutResource;
use App\Models\EkubMember;
use App\Models\Payout;
use App\Services\PayoutService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Storage;
use Throwable;

class PayoutController extends Controller
{
    public function record(RecordPayoutRequest $request, EkubMember $member, PayoutService $payouts): JsonResponse
    {
        abort_unless($member->ekub->collector_id === $request->user()->id, 404);
        $data = $request->validated();
        if ($data['payout_type'] === 'GROUP_CLAIM' && empty($data['draw_id'])) {
            return response()->json(['success' => false, 'message' => 'A group claim payout must reference its draw.', 'data' => null], 422);
        }
        if ($data['payout_type'] === 'EARLY_CREDIT' && empty($data['credit_request_id'])) {
            return response()->json(['success' => false, 'message' => 'An early credit payout must reference its approved request.', 'data' => null], 422);
        }

        $slipFolder = 'payout-slips/'.now()->format('Y/m');
        $data['slip_path'] = $request->file('slip')->store($slipFolder, 'local');
        unset($data['slip']);
        try {
            $payout = $payouts->record($member, $request->user(), $data);
        } catch (Throwable $exception) {
            Storage::disk('local')->delete($data['slip_path']);
            throw $exception;
        }

        return response()->json(['success' => true, 'message' => 'Payout recorded; recipient confirmation is pending.', 'data' => new PayoutResource($payout)], 201);
    }

    public function confirm(Request $request, Payout $payout, PayoutService $payouts): JsonResponse
    {
        $result = $payouts->confirm($payout, $request->user());
        return response()->json(['success' => true, 'message' => 'Payout confirmed.', 'data' => new PayoutResource($result)]);
    }

    public function dispute(Request $request, Payout $payout, PayoutService $payouts): JsonResponse
    {
        $data = $request->validate(['reason' => ['required', 'string', 'min:3', 'max:2000']]);
        $result = $payouts->dispute($payout, $request->user(), $data['reason']);
        return response()->json(['success' => true, 'message' => 'Payout disputed; the reason has been recorded.', 'data' => new PayoutResource($result)]);
    }

    public function resolve(Request $request, Payout $payout, PayoutService $payouts): JsonResponse
    {
        $data = $request->validate(['resolution' => ['required', 'string', 'min:3', 'max:2000']]);
        $result = $payouts->resolve($payout, $request->user(), $data['resolution']);
        return response()->json(['success' => true, 'message' => 'Resolution recorded; recipient confirmation is pending.', 'data' => new PayoutResource($result)]);
    }

    public function correct(CorrectPayoutRequest $request, Payout $payout, PayoutService $payouts): JsonResponse
    {
        $data = $request->validated();
        $slipFolder = 'payout-slips/'.now()->format('Y/m');
        $data['slip_path'] = $request->file('slip')->store($slipFolder, 'local');
        unset($data['slip']);
        $resolution = $data['resolution'];
        unset($data['resolution']);
        try {
            $result = $payouts->correct($payout, $request->user(), $data, $resolution);
        } catch (Throwable $exception) {
            Storage::disk('local')->delete($data['slip_path']);
            throw $exception;
        }

        return response()->json(['success' => true, 'message' => 'Corrected payout record created; recipient confirmation is pending.', 'data' => new PayoutResource($result)], 201);
    }

    public function slip(Request $request, Payout $payout)
    {
        abort_unless($payout->recipient_user_id === $request->user()->id || $payout->ekub->collector_id === $request->user()->id, 404);
        abort_unless(Storage::disk('local')->exists($payout->slip_path), 404);
        return Storage::disk('local')->response($payout->slip_path);
    }
}
