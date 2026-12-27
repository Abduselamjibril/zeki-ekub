<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Resources\Api\V1\NotificationResource;
use App\Models\AppNotification;
use App\Models\Ekub;
use App\Services\NotificationService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class NotificationController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $notifications = AppNotification::query()->where('user_id', $request->user()->id)->latest()->paginate(30);
        $notifications->through(fn (AppNotification $n) => new NotificationResource($n));

        return response()->json([
            'success' => true,
            'message' => 'Notifications.',
            'data' => $notifications,
        ]);
    }

    public function read(Request $request, AppNotification $notification): JsonResponse
    {
        abort_unless($notification->user_id === $request->user()->id, 404);
        $notification->update(['is_read' => true]);
        return response()->json(['success' => true, 'message' => 'Notification marked as read.', 'data' => new NotificationResource($notification->fresh())]);
    }

    public function remindOverdue(Request $request, Ekub $ekub, NotificationService $notifications): JsonResponse
    {
        abort_unless($ekub->collector_id === $request->user()->id, 404);
        $instalments = $ekub->instalments()->where('status', 'OVERDUE')->with('user')->get();
        foreach ($instalments as $instalment) {
            $notifications->send($instalment->user, 'Overdue instalment reminder', "Please contact the collector about your overdue instalment for round {$instalment->round_number}.", 'MANUAL_OVERDUE_REMINDER', $instalment->id);
        }
        return response()->json(['success' => true, 'message' => 'Overdue reminders sent.', 'data' => ['recipient_count' => $instalments->pluck('user_id')->unique()->count()]]);
    }
}
