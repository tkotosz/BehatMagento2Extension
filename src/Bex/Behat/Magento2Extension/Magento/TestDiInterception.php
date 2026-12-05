<?php

declare(strict_types=1);

namespace Bex\Behat\Magento2Extension\Magento;

use Magento\Framework\Interception\ConfigInterface as InterceptionConfigInterface;
use Magento\Framework\Interception\ObjectManager\ConfigInterface as ObjectManagerConfigInterface;

/**
 * Tells the object manager which classes have plugins: the ones Magento knows about, plus the ones that only have
 * plugins in the suite's DI files
 *
 * Magento only looks for plugins in the modules' di.xml files, so a plugin that only a DI file of the suite declares
 * would never run: the object manager would create the class itself instead of its interceptor.
 */
final class TestDiInterception implements InterceptionConfigInterface
{
    /** @var array<string, bool> */
    private array $knownTypes = [];

    /**
     * @param array<string, true> $testPluginTypes the types that the suite's DI files declare plugins for
     */
    public function __construct(
        private readonly InterceptionConfigInterface $magentoInterception,
        private readonly ObjectManagerConfigInterface $objectManagerConfig,
        private readonly array $testPluginTypes,
    ) {
    }

    /**
     * @param string $type
     */
    public function hasPlugins($type): bool
    {
        return (bool) $this->magentoInterception->hasPlugins($type) || $this->hasTestPlugins(ltrim($type, '\\'));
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
    private function hasTestPlugins(string $type): bool
    {
        if ($this->testPluginTypes === [] || str_ends_with($type, '\Interceptor')) {
            return false;
        }

        if (isset($this->knownTypes[$type])) {
            return $this->knownTypes[$type];
        }

        $this->knownTypes[$type] = isset($this->testPluginTypes[$type]);

        // the class itself, not its interceptor: asking for the interceptor would ask this object again
        $class = ltrim($this->objectManagerConfig->getOriginalInstanceType($type), '\\');
        if (!$this->knownTypes[$type] && $class !== $type) {
            $this->knownTypes[$type] = $this->hasTestPlugins($class);
        }

        if (!$this->knownTypes[$type] && (class_exists($class) || interface_exists($class))) {
            $ancestors = array_merge(class_parents($class) ?: [], class_implements($class) ?: []);
            foreach ($ancestors as $ancestor) {
                if (isset($this->testPluginTypes[$ancestor])) {
                    $this->knownTypes[$type] = true;
                    break;
                }
            }
        }

        return $this->knownTypes[$type];
    }
}
