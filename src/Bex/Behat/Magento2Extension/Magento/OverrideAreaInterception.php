<?php

declare(strict_types=1);

namespace Bex\Behat\Magento2Extension\Magento;

use Magento\Framework\Interception\ConfigInterface as InterceptionConfigInterface;
use Magento\Framework\Interception\ObjectManager\ConfigInterface as ObjectManagerConfigInterface;

/**
 * Tells the object manager which classes have plugins: the ones Magento knows about, plus the ones that only have
 * plugins in an override area
 *
 * Magento only looks for plugins in the areas it knows (the ones in its area list), so a plugin that only an override
 * area declares would never run: the object manager would create the class itself instead of its interceptor.
 */
final class OverrideAreaInterception implements InterceptionConfigInterface
{
    /** @var array<string, bool> */
    private array $knownTypes = [];

    /**
     * @param array<string, true> $overridePluginTypes the types that override areas declare plugins for
     */
    public function __construct(
        private readonly InterceptionConfigInterface $magentoInterception,
        private readonly ObjectManagerConfigInterface $objectManagerConfig,
        private readonly array $overridePluginTypes,
    ) {
    }

    /**
     * @param string $type
     */
    public function hasPlugins($type): bool
    {
        return (bool) $this->magentoInterception->hasPlugins($type) || $this->hasOverridePlugins(ltrim($type, '\\'));
    }

    /**
     * @param array<string> $classDefinitions
     */
    public function initialize($classDefinitions = []): void
    {
        $this->magentoInterception->initialize($classDefinitions);
    }

    /**
     * The type, the class behind it when it's a virtual type, its parent classes or its interfaces have plugins
     */
    private function hasOverridePlugins(string $type): bool
    {
        if ($this->overridePluginTypes === [] || str_ends_with($type, '\Interceptor')) {
            return false;
        }

        if (isset($this->knownTypes[$type])) {
            return $this->knownTypes[$type];
        }

        $this->knownTypes[$type] = isset($this->overridePluginTypes[$type]);

        // the class itself, not its interceptor: asking for the interceptor would ask this object again
        $class = ltrim($this->objectManagerConfig->getOriginalInstanceType($type), '\\');
        if (!$this->knownTypes[$type] && $class !== $type) {
            $this->knownTypes[$type] = $this->hasOverridePlugins($class);
        }

        if (!$this->knownTypes[$type] && (class_exists($class) || interface_exists($class))) {
            $ancestors = array_merge(class_parents($class) ?: [], class_implements($class) ?: []);
            foreach ($ancestors as $ancestor) {
                if (isset($this->overridePluginTypes[$ancestor])) {
                    $this->knownTypes[$type] = true;
                    break;
                }
            }
        }

        return $this->knownTypes[$type];
    }
}
