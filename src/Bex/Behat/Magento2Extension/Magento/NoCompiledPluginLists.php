<?php

declare(strict_types=1);

namespace Bex\Behat\Magento2Extension\Magento;

use Magento\Framework\Interception\ConfigLoaderInterface;

/**
 * Plugin list loader that never finds a compiled plugin list
 *
 * Even in the developer DI environment, Magento's plugin list first looks for a compiled list in
 * generated/metadata/<scopes>|plugin-list.php. With this loader the plugins always come from the di.xml files.
 */
final class NoCompiledPluginLists implements ConfigLoaderInterface
{
    /**
     * @return array{}
     */
    public function load(string $cacheId): array
    {
        return [];
    }
}
