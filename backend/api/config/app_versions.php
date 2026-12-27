<?php

return [
    'collector' => [
        'version_code' => (int) env('COLLECTOR_VERSION_CODE', 1),
        'version_name' => env('COLLECTOR_VERSION_NAME', '1.0.0'),
        'download_url' => env('COLLECTOR_APK_URL'),
    ],
    'member' => [
        'version_code' => (int) env('MEMBER_VERSION_CODE', 1),
        'version_name' => env('MEMBER_VERSION_NAME', '1.0.0'),
        'download_url' => env('MEMBER_APK_URL'),
    ],
];
