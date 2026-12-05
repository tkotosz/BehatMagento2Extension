<?php

declare(strict_types=1);

namespace Bex\Behat\Magento2Extension\Magento;

use Magento\Framework\App\Area;
use Magento\Framework\App\AreaList;
use Magento\Framework\App\Bootstrap;
use Magento\Framework\App\Cache\Type\Config as ConfigCache;
use Magento\Framework\App\State;
use Magento\Framework\Code\Generator\Autoloader as CodeGeneratorAutoloader;
use Magento\Framework\Config\File\ConfigFilePool;
use Magento\Framework\Interception\Config\Config as InterceptionConfig;
use Magento\Framework\Interception\ObjectManager\ConfigInterface as InterceptionObjectManagerConfig;
use Magento\Framework\Interception\PluginList\PluginList;
use Magento\Framework\ObjectManager\Config\Reader\Dom as DiXmlReader;
use Magento\Framework\ObjectManager\ConfigLoaderInterface;
use Magento\Framework\ObjectManager\ConfigInterface as ObjectManagerConfig;
use Magento\Framework\ObjectManagerInterface;
use Magento\Framework\Serialize\SerializerInterface;
use RuntimeException;

/**
 * Builds Magento object managers for a suite: always from the di.xml files, never from generated/metadata
 *
 * A suite starts with prepare(), which reads the DI configuration of its area and override areas. Then build() makes
 * a new object manager from it, as often as needed: each one starts without any service instances.
 */
final class ObjectManagerBuilder
{
    private bool $bootstrapLoaded = false;

    public function __construct(
        private readonly string $bootstrapPath,
    ) {
    }

    public function prepare(AreaSettings $settings): DiConfiguration
    {
        $this->loadBootstrap();

        // A separate object manager reads the configuration, so the services it creates while reading (like the
        // configuration cache and the XML reader) don't exist yet when the configuration is applied to a new one
        $objectManager = $this->create();

        $areaConfig = [];
        if ($settings->area !== AreaSettings::NO_AREA) {
            $this->assertAreaExists($objectManager, $settings->area);
        }

        if ($settings->area !== Area::AREA_GLOBAL && $settings->area !== AreaSettings::NO_AREA) {
            // the same cached configuration Magento uses for the area in developer mode
            $areaConfig = $this->service($objectManager, ConfigLoaderInterface::class)->load($settings->area);
        }

        $overrideAreaConfigs = [];
        foreach ($settings->overrideAreas as $overrideArea) {
            $overrideAreaConfigs[$overrideArea] = $this->readOverrideArea($objectManager, $overrideArea);
        }

        return new DiConfiguration(
            $settings->area,
            $areaConfig,
            $overrideAreaConfigs,
            $this->pluginTypes($overrideAreaConfigs)
        );
    }

    public function build(DiConfiguration $config): ObjectManagerInterface
    {
        $objectManager = $this->create();

        // first all configuration, then anything that creates services, so those follow the configuration too
        $objectManager->configure([
            PluginList::class => [
                'arguments' => [
                    'configLoader' => ['instance' => NoCompiledPluginLists::class],
                    'scopePriorityScheme' => $this->pluginScopes(array_keys($config->overrideAreaConfigs)),
                ],
            ],
        ]);

        if ($config->areaConfig !== []) {
            $objectManager->configure($config->areaConfig);
        }

        foreach ($config->overrideAreaConfigs as $overrideAreaConfig) {
            $objectManager->configure($overrideAreaConfig);
        }

        $this->useInterceptionFromDiXml($objectManager, $config->overridePluginTypes);

        // without an area, the code under test can set it, as it does under bin/magento
        if ($config->area !== AreaSettings::NO_AREA) {
            $this->service($objectManager, State::class)->setAreaCode($config->area);
        }

        return $objectManager;
    }

    private function create(): ObjectManagerInterface
    {
        $this->unregisterCodeGeneratorAutoloaders();

        $rootDir = $this->rootDir();
        $params = $_SERVER;
        $factory = new DeveloperObjectManagerFactory(
            Bootstrap::createFilesystemDirectoryList($rootDir, $params),
            Bootstrap::createFilesystemDriverPool($params),
            new ConfigFilePool()
        );

        return Bootstrap::create($rootDir, $params, $factory)->getObjectManager();
    }

    /**
     * Replaces the object manager's list of classes that have plugins with one that comes from the di.xml files (never
     * from generated/metadata/interception.php) and also includes the classes with plugins in the override areas
     *
     * @param array<string, true> $overridePluginTypes
     */
    private function useInterceptionFromDiXml(ObjectManagerInterface $objectManager, array $overridePluginTypes): void
    {
        $objectManagerConfig = $this->service($objectManager, ObjectManagerConfig::class);
        assert($objectManagerConfig instanceof InterceptionObjectManagerConfig);

        $magentoInterception = $objectManager->create(InterceptionConfig::class, [
            'cacheManager' => new NonCompiledInterceptionCache(
                $this->service($objectManager, ConfigCache::class),
                $this->service($objectManager, SerializerInterface::class)
            ),
        ]);
        assert($magentoInterception instanceof InterceptionConfig);

        $objectManagerConfig->setInterceptionConfig(
            new OverrideAreaInterception($magentoInterception, $objectManagerConfig, $overridePluginTypes)
        );
    }

    /**
     * The types that have plugins in the given DI configurations
     *
     * @param array<string, array<mixed>> $configs
     * @return array<string, true>
     */
    private function pluginTypes(array $configs): array
    {
        $types = [];

        foreach ($configs as $config) {
            foreach ($config as $type => $typeConfig) {
                if (is_array($typeConfig) && !empty($typeConfig['plugins'])) {
                    $types[ltrim((string) $type, '\\')] = true;
                }
            }
        }

        return $types;
    }

    /**
     * Each object manager registers an autoloader for Magento's generated classes (factories, proxies, interceptors)
     * which holds on to that object manager. Without removing the previous ones, every object manager ever built would
     * stay in memory.
     */
    private function unregisterCodeGeneratorAutoloaders(): void
    {
        foreach (spl_autoload_functions() as $autoloader) {
            if (is_array($autoloader) && $autoloader[0] instanceof CodeGeneratorAutoloader) {
                spl_autoload_unregister($autoloader);
            }
        }
    }

    /**
     * Reads the etc/<area>/di.xml files of the enabled modules, without Magento's cache, so changes apply right away
     *
     * @return array<mixed>
     */
    private function readOverrideArea(ObjectManagerInterface $objectManager, string $overrideArea): array
    {
        $reader = $objectManager->create(DiXmlReader::class);
        assert($reader instanceof DiXmlReader);
        $config = $reader->read($overrideArea);

        if ($config === []) {
            throw new RuntimeException(sprintf(
                'The override area "%s" has no DI configuration: no enabled module has an etc/%s/di.xml file.',
                $overrideArea,
                $overrideArea
            ));
        }

        return $config;
    }

    /**
     * The scopes the plugin list reads plugins from, in order. Magento adds the current area at the end.
     *
     * @param list<string> $overrideAreas
     * @return array<string, string>
     */
    private function pluginScopes(array $overrideAreas): array
    {
        $scopes = ['primary' => 'primary', 'first' => Area::AREA_GLOBAL];

        foreach ($overrideAreas as $overrideArea) {
            $scopes['override_' . $overrideArea] = $overrideArea;
        }

        return $scopes;
    }

    private function assertAreaExists(ObjectManagerInterface $objectManager, string $area): void
    {
        $areas = array_merge([Area::AREA_GLOBAL], $this->service($objectManager, AreaList::class)->getCodes());

        if (!in_array($area, $areas, true)) {
            throw new RuntimeException(sprintf(
                'The Magento area "%s" does not exist. The areas of this project are: %s (or %s for no area).',
                $area,
                implode(', ', $areas),
                AreaSettings::NO_AREA
            ));
        }
    }

    /**
     * A shared service from the object manager, checked to be of the given class (Magento's get() has no return type)
     *
     * @template T of object
     * @param class-string<T> $class
     * @return T
     */
    private function service(ObjectManagerInterface $objectManager, string $class): object
    {
        $service = $objectManager->get($class);
        assert($service instanceof $class);

        return $service;
    }

    private function loadBootstrap(): void
    {
        if ($this->bootstrapLoaded) {
            return;
        }

        if (!is_file($this->bootstrapPath)) {
            throw new RuntimeException(sprintf(
                "Magento's bootstrap file was not found at %s. Set its path in the bootstrap option of the extension.",
                $this->bootstrapPath
            ));
        }

        // a closure, so the variables of the bootstrap file don't mix with the ones here
        (static function (string $path): void {
            require_once $path;
        })($this->bootstrapPath);

        $this->bootstrapLoaded = true;
    }

    /**
     * The Magento root folder: app/bootstrap.php is in its app folder
     */
    private function rootDir(): string
    {
        $bootstrapPath = realpath($this->bootstrapPath);
        assert($bootstrapPath !== false);

        return dirname($bootstrapPath, 2);
    }
}
