<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\Payment\SubmitPaymentRequest;
use App\Http\Resources\Api\V1\PaymentSubmissionResource;
use App\Models\Ekub;
use App\Models\Instalment;
use App\Models\PaymentSubmission;
use App\Services\PaymentService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Storage;
use Throwable;

class PaymentController extends Controller
{
    public function submit(SubmitPaymentRequest $request, Instalment $instalment, PaymentService $payments): JsonResponse
    {
        $data = $request->validated();
        $receiptFolder = 'receipts/'.now()->format('Y/m');
        $data['receipt_image_path'] = $request->file('receipt')?->store($receiptFolder, 'local');
        unset($data['receipt']);
        try {
            $submission = $payments->submit($instalment, $request->user(), $data);
        } catch (Throwable $exception) {
            if (! empty($data['receipt_image_path'])) Storage::disk('local')->delete($data['receipt_image_path']);
            throw $exception;
        }

        return response()->json(['success' => true, 'message' => 'Payment submitted for collector verification.', 'data' => new PaymentSubmissionResource($submission)], 201);
    }

    public function memberHistory(Request $request): JsonResponse
    {
        $query = PaymentSubmission::query()
            ->where('user_id', $request->user()->id)
            ->with(['instalment.ekub:id,name,type'])
            ->latest();

        if ($request->filled('ekub_id')) {
            $ekubId = (int) $request->input('ekub_id');
            $query->whereHas('instalment', fn ($q) => $q->where('ekub_id', $ekubId));
        }

        $submissions = $query->paginate(30);
        $submissions->through(fn (PaymentSubmission $s) => new PaymentSubmissionResource($s));

        return response()->json(['success' => true, 'message' => 'Payment submission history.', 'data' => $submissions]);
    }

    public function queue(Request $request, Ekub $ekub): JsonResponse
    {
        abort_unless($ekub->collector_id === $request->user()->id, 404);
        $submissions = PaymentSubmission::query()->where('status', 'PENDING')
            ->whereHas('instalment', fn ($query) => $query->where('ekub_id', $ekub->id))
            ->with(['user:id,full_name,phone_number', 'instalment:id,ekub_id,round_number,total_amount,due_date'])
            ->orderBy('created_at')->paginate(30);
        $submissions->through(fn (PaymentSubmission $s) => new PaymentSubmissionResource($s));

        return response()->json(['success' => true, 'message' => 'Pending payment submissions.', 'data' => $submissions]);
    }

    public function approve(Request $request, PaymentSubmission $submission, PaymentService $payments): JsonResponse
    {
        $result = $payments->approve($submission, $request->user());
        return response()->json(['success' => true, 'message' => 'Payment approved.', 'data' => new PaymentSubmissionResource($result)]);
    }

    public function reject(Request $request, PaymentSubmission $submission, PaymentService $payments): JsonResponse
    {
        $data = $request->validate(['reason' => ['required', 'string', 'min:3', 'max:2000']]);
        $result = $payments->reject($submission, $request->user(), $data['reason']);
        return response()->json(['success' => true, 'message' => 'Payment rejected with reason.', 'data' => new PaymentSubmissionResource($result)]);
    }

    public function cash(Request $request, Instalment $instalment, PaymentService $payments): JsonResponse
    {
        $data = $request->validate(['transaction_ref' => ['nullable', 'string', 'max:255']]);
        $result = $payments->markCashPaid($instalment, $request->user(), $data['transaction_ref'] ?? null);
        return response()->json(['success' => true, 'message' => 'Cash payment recorded.', 'data' => new PaymentSubmissionResource($result)], 201);
    }

    public function receipt(Request $request, PaymentSubmission $submission)
    {
        abort_unless($submission->user_id === $request->user()->id || $submission->instalment->ekub->collector_id === $request->user()->id, 404);
        abort_unless($submission->receipt_image_path && Storage::disk('local')->exists($submission->receipt_image_path), 404);
        return Storage::disk('local')->response($submission->receipt_image_path);
    }
}
