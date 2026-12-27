<?php

namespace Database\Seeders;

use App\Models\User;
use Illuminate\Database\Console\Seeds\WithoutModelEvents;
use Illuminate\Database\Seeder;

class DatabaseSeeder extends Seeder
{
    use WithoutModelEvents;

    /**
     * Seed the application's database.
     */
    public function run(): void
    {
        User::query()->firstOrCreate(
            ['phone_number' => env('COLLECTOR_SEED_PHONE', '0911064050')],
            [
                'full_name' => env('COLLECTOR_SEED_NAME', 'Ekub Collector'),
                'pin_hash' => env('COLLECTOR_SEED_PIN', '1234'),
                'role' => 'COLLECTOR',
                'is_active' => true,
            ],
        );
    }
}
