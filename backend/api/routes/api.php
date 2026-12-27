<?php

use App\Http\Controllers\Api\V1\AuthController;
use App\Http\Controllers\Api\V1\Collector\MemberRegistryController;
use App\Http\Controllers\Api\V1\Collector\EkubController;
use App\Http\Controllers\Api\V1\PayoutController;
use App\Http\Controllers\Api\V1\PaymentController;
use App\Http\Controllers\Api\V1\ClaimRequestController;
use App\Http\Controllers\Api\V1\CreditController;
use App\Http\Controllers\Api\V1\NotificationController;
use App\Http\Controllers\Api\V1\ReportController;
use App\Http\Controllers\Api\V1\Collector\DrawRoundController;
use Illuminate\Support\Facades\Route;

Route::prefix('v1')->group(function (): void {
    Route::post('/auth/login', [AuthController::class, 'login'])->middleware('throttle:5,1');
    Route::get('/app-version', fn () => response()->json([
        'success' => true,
        'message' => 'Latest app versions.',
        'data' => config('app_versions'),
    ]));

    Route::middleware(['auth:sanctum', 'throttle:120,1'])->group(function (): void {
        Route::get('/auth/me', [AuthController::class, 'me']);
        Route::post('/auth/change-pin', [AuthController::class, 'changePin'])->middleware('throttle:10,1');
        Route::put('/auth/fcm-token', [AuthController::class, 'updateFcmToken']);
        Route::post('/auth/logout', [AuthController::class, 'logout']);

        Route::middleware('role:COLLECTOR')->prefix('collector')->group(function (): void {
            Route::get('/ekubs', [EkubController::class, 'index']);
            Route::post('/ekubs', [EkubController::class, 'store']);
            Route::get('/ekubs/{ekub}', [EkubController::class, 'show']);
            Route::match(['put', 'patch'], '/ekubs/{ekub}', [EkubController::class, 'update']);
            Route::delete('/ekubs/{ekub}', [EkubController::class, 'destroy']);
            Route::post('/ekubs/{ekub}/activate', [EkubController::class, 'activate']);
            Route::post('/ekubs/{ekub}/deactivate', [EkubController::class, 'deactivate']);
            Route::post('/ekubs/{ekub}/reactivate', [EkubController::class, 'reactivate']);

            Route::get('/ekubs/{ekub}/draw-rounds/{round}', [DrawRoundController::class, 'show']);
            Route::post('/ekubs/{ekub}/draw-rounds/{round}/approve-automatic', [DrawRoundController::class, 'approveAutomatic']);
            Route::post('/ekubs/{ekub}/draw-rounds/{round}/run-manual', [DrawRoundController::class, 'runManual']);

            Route::get('/ekubs/{ekub}/payment-submissions', [PaymentController::class, 'queue']);
            Route::post('/instalments/{instalment}/cash', [PaymentController::class, 'cash']);
            Route::post('/payments/{submission}/approve', [PaymentController::class, 'approve']);
            Route::post('/payments/{submission}/reject', [PaymentController::class, 'reject']);
            Route::get('/payments/{submission}/receipt', [PaymentController::class, 'receipt']);

            Route::get('/claim-requests', [ClaimRequestController::class, 'index']);
            Route::post('/claim-requests/{claimRequest}/decision', [ClaimRequestController::class, 'decide']);
            Route::post('/claim-requests/{claimRequest}/run-draw', [ClaimRequestController::class, 'runDisputedDraw']);

            Route::get('/credit-requests', [CreditController::class, 'index']);
            Route::post('/ekubs/{ekub}/credit-requests', [CreditController::class, 'collectorRequest']);
            Route::post('/credit-requests/{creditRequest}/decision', [CreditController::class, 'decide']);

            Route::post('/ekubs/{ekub}/remind-overdue', [NotificationController::class, 'remindOverdue']);

            Route::get('/reports/dashboard', [ReportController::class, 'collectorDashboard']);
            Route::get('/reports/ekubs/{ekub}/payment-matrix', [ReportController::class, 'paymentMatrix']);
            Route::get('/reports/ekubs/{ekub}/draw-history', [ReportController::class, 'drawHistory']);
            Route::get('/reports/ekubs/{ekub}/reserved-positions', [ReportController::class, 'reservedPositions']);
            Route::get('/reports/ekubs/{ekub}/exception-decisions', [ReportController::class, 'exceptionDecisions']);
            Route::get('/reports/payouts', [ReportController::class, 'payouts']);
            Route::get('/reports/overdue', [ReportController::class, 'overdue']);
            Route::get('/reports/credit-ledger', [ReportController::class, 'creditLedger']);

            Route::post('/memberships/{member}/payouts', [PayoutController::class, 'record']);
            Route::post('/payouts/{payout}/resolve', [PayoutController::class, 'resolve']);
            Route::post('/payouts/{payout}/correct', [PayoutController::class, 'correct']);
            Route::get('/payouts/{payout}/slip', [PayoutController::class, 'slip']);

            Route::get('/members', [MemberRegistryController::class, 'index']);
            Route::post('/members', [MemberRegistryController::class, 'store']);
            Route::get('/members/{member}', [MemberRegistryController::class, 'show']);
            Route::match(['put', 'patch'], '/members/{member}', [MemberRegistryController::class, 'update']);
            Route::post('/ekubs/{ekub}/members', [MemberRegistryController::class, 'assign']);
        });

        Route::middleware('role:MEMBER')->prefix('member')->group(function (): void {
            Route::get('/dashboard', [ReportController::class, 'memberDashboard']);
            Route::get('/ekubs', [ReportController::class, 'memberDashboard']);
            Route::get('/ekubs/{ekub}', [ReportController::class, 'memberEkubShow']);

            Route::get('/payments', [PaymentController::class, 'memberHistory']);
            Route::get('/payments/{submission}/receipt', [PaymentController::class, 'receipt']);
            Route::post('/instalments/{instalment}/submit', [PaymentController::class, 'submit']);

            Route::get('/claim-requests', [ClaimRequestController::class, 'memberIndex']);
            Route::get('/ekubs/{ekub}/claim-options', [ClaimRequestController::class, 'options']);
            Route::post('/ekubs/{ekub}/claim-requests', [ClaimRequestController::class, 'store']);
            Route::post('/claim-requests/{claimRequest}/response', [ClaimRequestController::class, 'respond']);

            Route::get('/credit-requests', [CreditController::class, 'memberIndex']);
            Route::post('/ekubs/{ekub}/credit-requests', [CreditController::class, 'memberRequest']);
            Route::post('/credit-requests/{creditRequest}/approve', [CreditController::class, 'memberApprove']);

            Route::post('/payouts/{payout}/confirm', [PayoutController::class, 'confirm']);
            Route::post('/payouts/{payout}/dispute', [PayoutController::class, 'dispute']);
            Route::get('/payouts/{payout}/slip', [PayoutController::class, 'slip']);
        });

        Route::get('/notifications', [NotificationController::class, 'index']);
        Route::patch('/notifications/{notification}/read', [NotificationController::class, 'read']);
    });
});
