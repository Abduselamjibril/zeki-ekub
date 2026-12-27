<?php

namespace App\Services;

use App\Models\AppNotification;
use App\Models\User;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Throwable;

class NotificationService
{
    public function send(User $user, string $title, string $body, string $type, ?int $referenceId = null): AppNotification
    {
        $notification = AppNotification::query()->create([
            'user_id' => $user->id,
            'title' => $title,
            'body' => $body,
            'type' => $type,
            'reference_id' => $referenceId,
        ]);

        if ($user->fcm_token) {
            if (app()->runningInConsole()) {
                $this->push($user, $title, $body, $type, $referenceId);
            } else {
                dispatch(function () use ($user, $title, $body, $type, $referenceId): void {
                    $this->push($user, $title, $body, $type, $referenceId);
                })->afterResponse();
            }
        }

        return $notification;
    }

    /** @param iterable<User> $users */
    public function sendToMany(iterable $users, string $title, string $body, string $type, ?int $referenceId = null): void
    {
        foreach ($users as $user) {
            $this->send($user, $title, $body, $type, $referenceId);
        }
    }

    private function push(User $user, string $title, string $body, string $type, ?int $referenceId): void
    {
        if (! $user->fcm_token) {
            return;
        }

        $serviceAccount = $this->loadServiceAccount();
        $projectId = config('services.fcm.project_id') ?: ($serviceAccount['project_id'] ?? null);
        $accessToken = config('services.fcm.access_token') ?: $this->mintAccessToken($serviceAccount);

        if (! $projectId || ! $accessToken) {
            return;
        }

        try {
            $response = Http::timeout(5)->withToken($accessToken)->acceptJson()->post(
                "https://fcm.googleapis.com/v1/projects/{$projectId}/messages:send",
                ['message' => [
                    'token' => $user->fcm_token,
                    'notification' => ['title' => $title, 'body' => $body],
                    'data' => ['type' => $type, 'reference_id' => (string) ($referenceId ?? '')],
                ]],
            );

            if (! $response->successful()) {
                Log::warning('FCM push delivery failed.', ['user_id' => $user->id, 'status' => $response->status()]);
            }
        } catch (Throwable $exception) {
            Log::warning('FCM push delivery failed.', ['user_id' => $user->id, 'error' => $exception->getMessage()]);
        }
    }

    private function loadServiceAccount(): ?array
    {
        $path = config('services.fcm.service_account_path');
        if (! is_string($path) || $path === '' || ! is_file($path)) {
            return null;
        }

        $decoded = json_decode((string) file_get_contents($path), true);
        return is_array($decoded) ? $decoded : null;
    }

    private function mintAccessToken(?array $serviceAccount): ?string
    {
        if (! $serviceAccount || empty($serviceAccount['client_email']) || empty($serviceAccount['private_key'])) {
            return null;
        }

        return Cache::remember('fcm_oauth_access_token', now()->addMinutes(50), function () use ($serviceAccount): ?string {
            try {
                $now = time();
                $header = $this->base64UrlEncode(json_encode(['alg' => 'RS256', 'typ' => 'JWT'], JSON_THROW_ON_ERROR));
                $claims = $this->base64UrlEncode(json_encode([
                    'iss' => $serviceAccount['client_email'],
                    'scope' => 'https://www.googleapis.com/auth/firebase.messaging',
                    'aud' => $serviceAccount['token_uri'] ?? 'https://oauth2.googleapis.com/token',
                    'iat' => $now,
                    'exp' => $now + 3600,
                ], JSON_THROW_ON_ERROR));

                $unsigned = "{$header}.{$claims}";
                $signature = '';
                if (! openssl_sign($unsigned, $signature, $serviceAccount['private_key'], OPENSSL_ALGO_SHA256)) {
                    return null;
                }

                $jwt = "{$unsigned}.".$this->base64UrlEncode($signature);
                $tokenUri = $serviceAccount['token_uri'] ?? 'https://oauth2.googleapis.com/token';
                $res = Http::asForm()->post($tokenUri, [
                    'grant_type' => 'urn:ietf:params:oauth:grant-type:jwt-bearer',
                    'assertion' => $jwt,
                ]);

                if (! $res->successful()) {
                    Log::warning('FCM OAuth token exchange failed.', ['status' => $res->status()]);
                    return null;
                }

                return $res->json('access_token');
            } catch (Throwable $exception) {
                Log::warning('FCM OAuth token minting failed.', ['error' => $exception->getMessage()]);
                return null;
            }
        });
    }

    private function base64UrlEncode(string $data): string
    {
        return rtrim(strtr(base64_encode($data), '+/', '-_'), '=');
    }
}
