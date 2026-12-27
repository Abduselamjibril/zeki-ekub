<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\Auth\ChangePinRequest;
use App\Http\Requests\Api\V1\Auth\LoginRequest;
use App\Http\Resources\Api\V1\UserResource;
use App\Models\User;
use App\Services\PhoneNormalizer;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;
use Illuminate\Validation\ValidationException;
use InvalidArgumentException;

class AuthController extends Controller
{
    public function login(LoginRequest $request, PhoneNormalizer $phones): JsonResponse
    {
        $data = $request->validated();

        try {
            $phone = $phones->normalize($data['phone_number']);
        } catch (InvalidArgumentException) {
            throw ValidationException::withMessages(['phone_number' => 'Enter a valid Ethiopian mobile number.']);
        }

        $user = User::query()->where('phone_number', $phone)->first();

        if (! $user || ! $user->is_active || ! Hash::check($data['pin'], $user->pin_hash)) {
            throw ValidationException::withMessages(['credentials' => 'The phone number or PIN is incorrect.']);
        }

        $token = $user->createToken($data['device_name'] ?? 'mobile-app')->plainTextToken;

        return response()->json([
            'success' => true,
            'message' => 'Login successful.',
            'data' => ['token' => $token, 'user' => new UserResource($user)],
        ]);
    }

    public function me(Request $request): JsonResponse
    {
        return response()->json(['success' => true, 'message' => 'Current user.', 'data' => new UserResource($request->user())]);
    }

    public function changePin(ChangePinRequest $request): JsonResponse
    {
        $data = $request->validated();
        $user = $request->user();

        if (! Hash::check($data['current_pin'], $user->pin_hash)) {
            throw ValidationException::withMessages(['current_pin' => 'The current PIN is incorrect.']);
        }

        $user->pin_hash = $data['new_pin'];
        $user->save();

        return response()->json(['success' => true, 'message' => 'PIN changed.', 'data' => null]);
    }

    public function updateFcmToken(Request $request): JsonResponse
    {
        $data = $request->validate(['fcm_token' => ['nullable', 'string', 'max:4096']]);
        $request->user()->update(['fcm_token' => $data['fcm_token'] ?? null]);
        return response()->json(['success' => true, 'message' => 'Notification device token updated.', 'data' => null]);
    }

    public function logout(Request $request): JsonResponse
    {
        $request->user()->currentAccessToken()?->delete();

        return response()->json(['success' => true, 'message' => 'Logged out.', 'data' => null]);
    }
}
