<?php

namespace App\Console\Commands;

use Illuminate\Console\Command;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Routing\Route as IlluminateRoute;
use Illuminate\Support\Facades\File;
use Illuminate\Support\Facades\Route;
use ReflectionMethod;

class GenerateOpenApiSpec extends Command
{
    protected $signature = 'ekub:openapi';
    protected $description = 'Generate OpenAPI 3.0.3 specification for all /api/v1 routes.';

    public function handle(): int
    {
        $paths = [];

        /** @var IlluminateRoute $route */
        foreach (Route::getRoutes() as $route) {
            $uri = $route->uri();
            if (! str_starts_with($uri, 'api/v1')) {
                continue;
            }

            $openApiPath = '/'.ltrim(substr($uri, strlen('api/v1')), '/');
            if ($openApiPath === '/') {
                $openApiPath = '/';
            }

            $methods = array_values(array_filter($route->methods(), fn ($m) => ! in_array($m, ['HEAD', 'OPTIONS'], true)));
            $isPublic = ! in_array('auth:sanctum', $route->gatherMiddleware(), true);
            $tag = $this->inferTag($openApiPath);

            foreach ($methods as $method) {
                $lower = strtolower($method);
                $operation = [
                    'tags' => [$tag],
                    'summary' => $this->inferSummary($method, $openApiPath),
                    'responses' => [
                        '200' => ['description' => 'Success'],
                        '401' => ['description' => 'Unauthenticated'],
                        '403' => ['description' => 'Forbidden (role mismatch)'],
                        '422' => ['description' => 'Validation error'],
                    ],
                ];

                if (! $isPublic) {
                    $operation['security'] = [['bearerAuth' => []]];
                }

                preg_match_all('/\{([^}]+)\}/', $openApiPath, $matches);
                if (! empty($matches[1])) {
                    $operation['parameters'] = array_map(fn ($param) => [
                        'name' => $param,
                        'in' => 'path',
                        'required' => true,
                        'schema' => ['type' => 'string'],
                    ], $matches[1]);
                }

                if (in_array($lower, ['post', 'put', 'patch'], true)) {
                    $schema = $this->inferRequestSchema($route, $openApiPath);
                    if ($schema !== null) {
                        $hasFile = $schema['is_multipart'] ?? false;
                        unset($schema['is_multipart']);
                        $contentType = $hasFile ? 'multipart/form-data' : 'application/json';
                        $operation['requestBody'] = [
                            'required' => true,
                            'content' => [$contentType => ['schema' => $schema]],
                        ];
                    }
                }

                $paths[$openApiPath][$lower] = $operation;
            }
        }

        ksort($paths);

        $spec = [
            'openapi' => '3.0.3',
            'info' => [
                'title' => 'Digital Ekub Platform API',
                'version' => '1.0.0',
                'description' => 'REST API for Digital Ekub (Collector & Member workflows). Authenticate via POST /auth/login and click Authorize with your Sanctum Bearer token.',
            ],
            'servers' => [
                ['url' => '/api/v1', 'description' => 'Current Server (/api/v1)'],
            ],
            'components' => [
                'securitySchemes' => [
                    'bearerAuth' => [
                        'type' => 'http',
                        'scheme' => 'bearer',
                        'bearerFormat' => 'Sanctum Token',
                    ],
                ],
            ],
            'paths' => $paths,
        ];

        File::ensureDirectoryExists(public_path('docs'));
        File::put(public_path('docs/openapi.json'), json_encode($spec, JSON_PRETTY_PRINT | JSON_UNESCAPED_SLASHES));

        $this->info('Generated '.public_path('docs/openapi.json').' with '.count($paths).' paths.');
        return self::SUCCESS;
    }

    private function inferTag(string $path): string
    {
        if (str_starts_with($path, '/auth')) return 'Auth';
        if (str_starts_with($path, '/app-version')) return 'Public';
        if (str_starts_with($path, '/notifications')) return 'Notifications';
        if (str_starts_with($path, '/collector/members')) return 'Collector - Members';
        if (str_starts_with($path, '/collector/reports')) return 'Collector - Reports';
        if (str_contains($path, '/draw-rounds')) return 'Collector - Draws';
        if (str_starts_with($path, '/collector/ekubs')) return 'Collector - Ekubs';
        if (str_starts_with($path, '/collector/payments') || str_contains($path, '/cash')) return 'Collector - Payments';
        if (str_starts_with($path, '/collector/claim-requests')) return 'Collector - Claims';
        if (str_starts_with($path, '/collector/credit-requests')) return 'Collector - Credit';
        if (str_starts_with($path, '/collector/payouts') || str_contains($path, '/payouts')) return 'Payouts';
        if (str_starts_with($path, '/member')) return 'Member';
        return 'General';
    }

    private function inferSummary(string $method, string $path): string
    {
        return strtoupper($method).' '.$path;
    }

    private function inferRequestSchema(IlluminateRoute $route, string $path): ?array
    {
        $action = $route->getActionName();
        if (str_contains($action, '@')) {
            [$class, $method] = explode('@', $action);
            if (class_exists($class) && method_exists($class, $method)) {
                $ref = new ReflectionMethod($class, $method);
                foreach ($ref->getParameters() as $param) {
                    $type = $param->getType();
                    if ($type && ! $type->isBuiltin()) {
                        $typeName = $type->getName();
                        if (is_subclass_of($typeName, FormRequest::class)) {
                            /** @var FormRequest $instance */
                            $instance = new $typeName();
                            if (method_exists($instance, 'rules')) {
                                return $this->rulesToSchema($instance->rules());
                            }
                        }
                    }
                }
            }
        }

        // Fallback schemas for inline-validated POST/PUT routes
        return match (true) {
            $path === '/auth/fcm-token' => $this->obj(['fcm_token' => ['type' => 'string']]),
            str_ends_with($path, '/reject') => $this->obj(['reason' => ['type' => 'string']], ['reason']),
            str_ends_with($path, '/cash') => $this->obj(['transaction_ref' => ['type' => 'string']]),
            str_ends_with($path, '/approve-automatic') => $this->obj(['override_unpaid' => ['type' => 'boolean']]),
            str_ends_with($path, '/run-manual') => $this->obj([
                'winner_user_id' => ['type' => 'integer'],
                'override_unpaid' => ['type' => 'boolean'],
                'notes' => ['type' => 'string'],
            ], ['winner_user_id']),
            str_ends_with($path, '/run-draw') => $this->obj([
                'draw_method' => ['type' => 'string', 'enum' => ['AUTOMATIC', 'MANUAL']],
                'override_unpaid' => ['type' => 'boolean'],
                'winner_user_id' => ['type' => 'integer'],
                'notes' => ['type' => 'string'],
            ], ['draw_method']),
            str_ends_with($path, '/dispute') => $this->obj(['reason' => ['type' => 'string']], ['reason']),
            str_ends_with($path, '/resolve') => $this->obj(['resolution' => ['type' => 'string']], ['resolution']),
            str_contains($path, '/credit-requests') && str_starts_with($path, '/collector') && str_ends_with($path, '/credit-requests') => $this->obj([
                'member_user_id' => ['type' => 'integer'],
                'note' => ['type' => 'string'],
            ], ['member_user_id']),
            str_contains($path, '/credit-requests') && str_ends_with($path, '/decision') => $this->obj([
                'decision' => ['type' => 'string', 'enum' => ['APPROVE', 'REJECT']],
                'reason' => ['type' => 'string'],
            ], ['decision']),
            str_contains($path, '/credit-requests') && str_starts_with($path, '/member') => $this->obj(['note' => ['type' => 'string']]),
            default => null,
        };
    }

    private function rulesToSchema(array $rules): array
    {
        $props = [];
        $required = [];
        $isMultipart = false;

        foreach ($rules as $field => $ruleList) {
            if (str_contains($field, '.*')) {
                continue;
            }
            $ruleStr = is_array($ruleList) ? implode('|', array_map(fn ($r) => is_string($r) ? $r : '', $ruleList)) : (string) $ruleList;
            if (str_contains($ruleStr, 'required') && ! str_contains($ruleStr, 'required_if')) {
                $required[] = $field;
            }
            if (str_contains($ruleStr, 'image') || str_contains($ruleStr, 'mimes:')) {
                $isMultipart = true;
                $props[$field] = ['type' => 'string', 'format' => 'binary'];
            } elseif (str_contains($ruleStr, 'boolean')) {
                $props[$field] = ['type' => 'boolean'];
            } elseif (str_contains($ruleStr, 'integer')) {
                $props[$field] = ['type' => 'integer'];
            } elseif (str_contains($ruleStr, 'numeric')) {
                $props[$field] = ['type' => 'number'];
            } elseif (str_contains($ruleStr, 'array')) {
                $props[$field] = ['type' => 'array', 'items' => ['type' => 'integer']];
            } else {
                $props[$field] = ['type' => 'string'];
            }
        }

        $schema = $this->obj($props, $required);
        $schema['is_multipart'] = $isMultipart;
        return $schema;
    }

    private function obj(array $properties, array $required = []): array
    {
        $schema = ['type' => 'object', 'properties' => $properties];
        if (! empty($required)) {
            $schema['required'] = $required;
        }
        return $schema;
    }
}
