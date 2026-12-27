<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Models\Ekub;
use App\Services\ReportService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class ReportController extends Controller
{
    public function collectorDashboard(Request $request, ReportService $reports): JsonResponse
    {
        return response()->json(['success' => true, 'message' => 'Collector dashboard.', 'data' => $reports->collectorDashboard($request->user())]);
    }

    public function paymentMatrix(Request $request, Ekub $ekub, ReportService $reports): JsonResponse
    {
        abort_unless($ekub->collector_id === $request->user()->id, 404);
        $data = $request->validate(['round' => ['required', 'integer', 'min:1', 'max:10000']]);
        return response()->json(['success' => true, 'message' => 'Round payment matrix.', 'data' => $reports->paymentMatrix($ekub, $data['round'])]);
    }

    public function drawHistory(Request $request, Ekub $ekub, ReportService $reports): JsonResponse
    {
        abort_unless($ekub->collector_id === $request->user()->id, 404);
        return response()->json(['success' => true, 'message' => 'Draw and claim history.', 'data' => $reports->collectorDrawHistory($ekub)]);
    }

    public function reservedPositions(Request $request, Ekub $ekub, ReportService $reports): JsonResponse
    {
        abort_unless($ekub->collector_id === $request->user()->id, 404);
        return response()->json(['success' => true, 'message' => 'Reserved claim positions.', 'data' => $reports->reservedPositions($ekub)]);
    }

    public function exceptionDecisions(Request $request, Ekub $ekub, ReportService $reports): JsonResponse
    {
        abort_unless($ekub->collector_id === $request->user()->id, 404);
        return response()->json(['success' => true, 'message' => 'Claim exception decisions.', 'data' => $reports->exceptionDecisions($ekub)]);
    }

    public function payouts(Request $request, ReportService $reports): JsonResponse
    {
        $data = $request->validate(['status' => ['nullable', 'in:AWAITING_RECIPIENT_CONFIRMATION,DISPUTED,RESOLUTION_RECORDED,CONFIRMED']]);
        return response()->json(['success' => true, 'message' => 'Payout status report.', 'data' => $reports->collectorPayouts($request->user(), $data['status'] ?? null)]);
    }

    public function overdue(Request $request, ReportService $reports): JsonResponse
    {
        return response()->json(['success' => true, 'message' => 'Overdue instalments.', 'data' => $reports->overdueInstalments($request->user())]);
    }

    public function creditLedger(Request $request, ReportService $reports): JsonResponse
    {
        return response()->json(['success' => true, 'message' => 'Active credit balances.', 'data' => $reports->creditLedger($request->user())]);
    }

    public function memberDashboard(Request $request, ReportService $reports): JsonResponse
    {
        return response()->json(['success' => true, 'message' => 'Member dashboard.', 'data' => $reports->memberDashboard($request->user())]);
    }

    public function memberEkubShow(Request $request, Ekub $ekub, ReportService $reports): JsonResponse
    {
        return response()->json(['success' => true, 'message' => 'Member Ekub details.', 'data' => $reports->memberEkubDetail($ekub, $request->user())]);
    }
}
