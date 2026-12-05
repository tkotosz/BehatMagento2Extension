<?php

declare(strict_types=1);

namespace Bex\Behat\Magento2Extension\Magento;

use Magento\Framework\App\ObjectManagerFactory;
use Magento\Framework\Config\File\ConfigFilePool;
use Magento\Framework\Filesystem\DirectoryList;
use Magento\Framework\Filesystem\DriverPool;

/**
 * Magento's object manager factory, set up to always use the developer DI environment, and to make the extension's
 * object manager (which also hands out Behat's Mink)
 *
 * It also adds the extension's own DI configuration to Magento's primary DI configuration (app/etc/di.xml), so it
 * applies from the start: Magento already creates services while it makes the object manager (like the database
 * connection, for its caches), and on a full project some of them have plugins, which creates the plugin list.
 *
 * @see DeveloperEnvironmentFactory
 * @see TestObjectManager
 */
final class DeveloperObjectManagerFactory extends ObjectManagerFactory
{
    /**
     * @var string
     */
    protected $envFactoryClassName = DeveloperEnvironmentFactory::class;

    /**
     * @var string
     */
    protected $_locatorClassName = TestObjectManager::class;

    /**
     * @param array<string, array{arguments: array<string, mixed>}> $primaryConfiguration arguments of types, added to
     *     (and replacing) the ones of Magento's primary DI configuration
     */
    public function __construct(
        DirectoryList $directoryList,
        DriverPool $driverPool,
        ConfigFilePool $configFilePool,
        private readonly array $primaryConfiguration,
    ) {
        parent::__construct($directoryList, $driverPool, $configFilePool);
    }

    /**
     * @param DriverPool $driverPool
     * @param mixed $argumentMapper
     * @param string $appMode
     * @return array<mixed>
     */
    protected function _loadPrimaryConfig(DirectoryList $directoryList, $driverPool, $argumentMapper, $appMode)
    {
        $config = parent::_loadPrimaryConfig($directoryList, $driverPool, $argumentMapper, $appMode);

        foreach ($this->primaryConfiguration as $type => $typeConfig) {
            $current = is_array($config[$type] ?? null) ? $config[$type] : [];
            $currentArguments = is_array($current['arguments'] ?? null) ? $current['arguments'] : [];
            $current['arguments'] = array_replace($currentArguments, $typeConfig['arguments']);
            $config[$type] = $current;
        }

        return $config;
    }
}
