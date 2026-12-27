<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class AuthAndMemberRegistryTest extends TestCase
{
    use RefreshDatabase;

    public function test_public_app_version_endpoint_returns_both_apps(): void
    {
        $this->getJson('/api/v1/app-version')
            ->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonStructure(['data' => ['collector', 'member']]);
    }

    public function test_collector_can_register_search_show_update_and_member_can_login_with_normalized_phone(): void
    {
        $collector = User::create([
            'full_name' => 'Collector One',
            'phone_number' => '0911000000',
            'pin_hash' => '1234',
            'role' => 'COLLECTOR',
            'is_active' => true,
        ]);

        $this->actingAs($collector, 'sanctum')
            ->postJson('/api/v1/collector/members', [
                'full_name' => 'Abebe Kebede',
                'phone_number' => '+251911223344',
                'address' => 'Bole',
                'use_default_pin' => true,
            ])
            ->assertCreated()
            ->assertJsonPath('data.phone_number', '0911223344');

        $member = User::where('phone_number', '0911223344')->firstOrFail();

        $this->actingAs($collector, 'sanctum')
            ->getJson('/api/v1/collector/members?search=Abebe')
            ->assertOk()
            ->assertJsonCount(1, 'data');

        $this->actingAs($collector, 'sanctum')
            ->getJson("/api/v1/collector/members/{$member->id}")
            ->assertOk()
            ->assertJsonPath('data.full_name', 'Abebe Kebede');

        $this->actingAs($collector, 'sanctum')
            ->patchJson("/api/v1/collector/members/{$member->id}", [
                'address' => 'Kazanchis',
            ])
            ->assertOk()
            ->assertJsonPath('data.address', 'Kazanchis');

        $login = $this->postJson('/api/v1/auth/login', [
            'phone_number' => '0911223344',
            'pin' => '0000',
        ])->assertOk();

        $token = $login->json('data.token');
        $this->app['auth']->forgetGuards();

        $this->withToken($token)
            ->postJson('/api/v1/auth/change-pin', [
                'current_pin' => '0000',
                'new_pin' => '5678',
            ])
            ->assertOk();

        // Member can register FCM token
        $this->withToken($token)
            ->putJson('/api/v1/auth/fcm-token', ['fcm_token' => 'sample_fcm_token_123'])
            ->assertOk();

        $this->assertDatabaseHas('users', [
            'id' => $member->id,
            'fcm_token' => 'sample_fcm_token_123',
        ]);

        // Member cannot access collector routes
        $this->withToken($token)
            ->getJson('/api/v1/collector/ekubs')
            ->assertForbidden();
    }
}
