<?php

declare(strict_types=1);

namespace Bex\Behat\Magento2Extension\Magento;

use Magento\Framework\Component\ComponentRegistrar;

/**
 * Which of Magento's cache types are on for the tests
 *
 * Magento turns its cache types on and off in app/etc/env.php (cache_types). Without that file all of them are off, so
 * every scenario reads and merges the whole DI configuration again: a suite then takes minutes instead of seconds. So
 * for a project without env.php, the extension turns all of them on (without writing the file). A project with env.php
 * keeps its settings, with a warning when the cache types the DI configuration is kept in are off.
 */
final class CacheTypes
{
    /**
     * The cache types that keep the DI configuration: the tests are slow when one of them is off
     */
    public const DI_CACHE_TYPES = ['config', 'reflection', 'compiled_config'];

    public function __construct(
        private readonly string $projectRoot,
    ) {
    }

    /**
     * The cache_types setting for the tests when the project has no app/etc/env.php: every type the modules declare
     * (in their etc/cache.xml), on. Null when the project has an env.php: its own setting applies.
     *
     * Needs Magento's components to be registered: call it after Magento's app/bootstrap.php was loaded.
     *
     * @return array<string, int>|null
     */
    public function forProjectWithoutEnvPhp(): ?array
    {
        if (is_file($this->envPhp())) {
            return null;
        }

        $types = self::DI_CACHE_TYPES;
        foreach ((new ComponentRegistrar())->getPaths(ComponentRegistrar::MODULE) as $modulePath) {
            if (is_string($modulePath)) {
                array_push($types, ...$this->typesDeclaredIn($modulePath . '/etc/cache.xml'));
            }
        }

        return array_fill_keys(array_unique($types), 1);
    }

    /**
     * The cache types that keep the DI configuration and that the project's app/etc/env.php turns off (or doesn't
     * turn on)
     *
     * @return list<string>
     */
    public function diCacheTypesOffInEnvPhp(): array
    {
        if (!is_file($this->envPhp())) {
            return [];
        }

        $deploymentConfig = (static fn (string $file): mixed => require $file)($this->envPhp());
        $cacheTypes = is_array($deploymentConfig) && is_array($deploymentConfig['cache_types'] ?? null)
            ? $deploymentConfig['cache_types']
            : [];

        return array_values(array_filter(
            self::DI_CACHE_TYPES,
            static fn (string $type): bool => empty($cacheTypes[$type])
        ));
    }

    /**
     * @return list<string>
     */
    private function typesDeclaredIn(string $cacheXml): array
    {
        if (!is_file($cacheXml)) {
            return [];
        }

        $xml = simplexml_load_file($cacheXml);
        if ($xml === false) {
            return [];
        }

        $types = [];
        foreach ($xml->xpath('/config/type') ?: [] as $type) {
            $types[] = (string) $type['name'];
        }

        return array_values(array_filter($types, static fn (string $type): bool => $type !== ''));
    }

    private function envPhp(): string
    {
        return $this->projectRoot . '/app/etc/env.php';
    }
}
