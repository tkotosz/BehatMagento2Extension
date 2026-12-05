<?php

declare(strict_types=1);

namespace Bex\Behat\Magento2Extension\Magento;

use Bex\Behat\Magento2Extension\Mink\MinkParameters;
use Magento\Framework\App\Area;
use Magento\Framework\App\AreaList;
use Magento\Framework\App\Bootstrap;
use Magento\Framework\App\Cache\Type\Config as ConfigCache;
use Magento\Framework\App\ObjectManagerFactory;
use Magento\Framework\App\State;
use Magento\Framework\Code\Generator\Autoloader as CodeGeneratorAutoloader;
use Magento\Framework\Config\File\ConfigFilePool;
use Magento\Framework\Filesystem\DriverPool;
use Magento\Framework\Interception\Config\Config as InterceptionConfig;
use Magento\Framework\Interception\ObjectManager\ConfigInterface as InterceptionObjectManagerConfig;
use Magento\Framework\Interception\PluginList\PluginList;
use Magento\Framework\Interception\PluginListGenerator;
use Magento\Framework\ObjectManager\Config\Reader\Dom as DiXmlReader;
use Magento\Framework\ObjectManager\ConfigLoaderInterface;
use Magento\Framework\ObjectManager\ConfigInterface as ObjectManagerConfig;
use Magento\Framework\ObjectManagerInterface;
use Magento\Framework\Serialize\SerializerInterface;
use RuntimeException;

/**
 * Builds Magento object managers for a suite: always from the di.xml files, never from generated/metadata
 *
 * A suite starts with prepare(), which reads the DI configuration of its area and of its DI files. Then build() makes
 * a new object manager from it, as often as needed: each one starts without any service instances.
 */
final class ObjectManagerBuilder
{
    private bool $bootstrapLoaded = false;

    private ?CacheFolder $cacheFolder = null;

    /**
     * The cache_types setting for a project without app/etc/env.php (false: not worked out yet)
     *
     * @var array<string, int>|null|false
     */
    private array|null|false $cacheTypesWithoutEnvPhp = false;

    private bool $cacheWarningShown = false;

    /**
     * @param string $basePath the folder of the Behat configuration: the DI files of the suites are relative to it
     * @param string $cacheFolderPath the folder for the files Magento writes while the tests run (see CacheFolder)
     * @param BehatServices $behatServices the services of Behat and its extensions (see TestObjectManager)
     */
    public function __construct(
        private readonly string $bootstrapPath,
        private readonly string $basePath,
        private readonly string $cacheFolderPath,
        private readonly BehatServices $behatServices,
    ) {
    }

    public function prepare(SuiteSettings $settings): DiConfiguration
    {
        $this->loadBootstrap();
        $this->warnWhenDiCachesAreOff();

        // A separate object manager reads the configuration, so the services it creates while reading (like the
        // configuration cache and the XML reader) don't exist yet when the configuration is applied to a new one
        $objectManager = $this->create([]);

        $areaConfig = [];
        if ($settings->area !== SuiteSettings::NO_AREA) {
            $this->assertAreaExists($objectManager, $settings->area);
        }

        if ($settings->area !== Area::AREA_GLOBAL && $settings->area !== SuiteSettings::NO_AREA) {
            // the same cached configuration Magento uses for the area in developer mode
            $areaConfig = $this->service($objectManager, ConfigLoaderInterface::class)->load($settings->area);
        }

        $testDiFiles = array_map($this->absolutePath(...), $settings->diFiles);
        $testDiConfig = $this->readDiFiles($objectManager, $testDiFiles);

        return new DiConfiguration(
            $settings->area,
            $areaConfig,
            $testDiFiles,
            $testDiConfig,
            $this->pluginTypes($testDiConfig)
        );
    }

    public function build(DiConfiguration $config): ObjectManagerInterface
    {
        $objectManager = $this->create($config->testDiFiles);

        // first all configuration, then anything that creates services, so those follow the configuration too
        if ($config->areaConfig !== []) {
            $objectManager->configure($config->areaConfig);
        }

        if ($config->testDiConfig !== []) {
            $objectManager->configure($config->testDiConfig);
        }

        $this->useInterceptionFromDiXml($objectManager, $config->testPluginTypes);

        // without an area, the code under test can set it, as it does under bin/magento
        if ($config->area !== SuiteSettings::NO_AREA) {
            $this->service($objectManager, State::class)->setAreaCode($config->area);
        }

        return $objectManager;
    }

    /**
     * @param list<string> $testDiFiles
     */
    private function create(array $testDiFiles): ObjectManagerInterface
    {
        $this->unregisterCodeGeneratorAutoloaders();

        $rootDir = $this->rootDir();
        $params = $_SERVER;
        // folders the project itself configures (MAGE_DIRS) win over the cache folder
        $params[Bootstrap::INIT_PARAM_FILESYSTEM_DIR_PATHS] = array_replace(
            $this->cacheFolder()->magentoDirectories(),
            is_array($params[Bootstrap::INIT_PARAM_FILESYSTEM_DIR_PATHS] ?? null) ? $params[Bootstrap::INIT_PARAM_FILESYSTEM_DIR_PATHS] : []
        );
        // the project's var/.regenerate flag belongs to the application: Magento would remove it and clear the
        // generated folders when it makes the object manager (unless the project has its own file driver)
        $params[Bootstrap::INIT_PARAM_FILESYSTEM_DRIVERS] = is_array($params[Bootstrap::INIT_PARAM_FILESYSTEM_DRIVERS] ?? null)
            ? $params[Bootstrap::INIT_PARAM_FILESYSTEM_DRIVERS]
            : [];
        $params[Bootstrap::INIT_PARAM_FILESYSTEM_DRIVERS][DriverPool::FILE] ??= RegenerationFlagHidingFileDriver::class;
        // with Behat's MinkExtension, its configuration, for di.xml arguments of the type init_parameter
        if ($this->behatServices->hasClass(MinkParameters::class)) {
            $minkParameters = $this->behatServices->getByClass(MinkParameters::class);
            assert($minkParameters instanceof MinkParameters);
            $params[MinkParameters::INIT_PARAMETER] = $minkParameters->toArray();
        }
        // Magento's caches in files, in the cache folder, even when app/etc/env.php puts them elsewhere (like Redis):
        // the tests' cache entries never mix with the application's. Which cache types are on still comes from env.php;
        // without env.php, all of them are on (see CacheTypes).
        $cacheTypes = $this->cacheTypesWithoutEnvPhp();
        $params[ObjectManagerFactory::INIT_PARAM_DEPLOYMENT_CONFIG] = array_replace(
            ['cache' => ['frontend' => []]],
            $cacheTypes !== null ? ['cache_types' => $cacheTypes] : [],
            is_array($params[ObjectManagerFactory::INIT_PARAM_DEPLOYMENT_CONFIG] ?? null) ? $params[ObjectManagerFactory::INIT_PARAM_DEPLOYMENT_CONFIG] : []
        );
        $factory = new DeveloperObjectManagerFactory(
            Bootstrap::createFilesystemDirectoryList($rootDir, $params),
            Bootstrap::createFilesystemDriverPool($params),
            new ConfigFilePool(),
            $this->pluginListConfiguration($testDiFiles)
        );

        $objectManager = Bootstrap::create($rootDir, $params, $factory)->getObjectManager();
        assert($objectManager instanceof TestObjectManager);
        $objectManager->useBehatServices($this->behatServices);

        return $objectManager;
    }

    /**
     * How the plugin list reads the plugins: never from generated/metadata, and also from the suite's DI files
     *
     * It's part of Magento's primary DI configuration (see DeveloperObjectManagerFactory): Magento may already create
     * the plugin list while it makes the object manager, before any configuration added later applies.
     *
     * @param list<string> $testDiFiles
     * @return array<string, array{arguments: array<string, mixed>}>
     */
    private function pluginListConfiguration(array $testDiFiles): array
    {
        return [
            PluginList::class => [
                'arguments' => [
                    'configLoader' => ['instance' => NoCompiledPluginLists::class],
                    'scopePriorityScheme' => $this->pluginScopes($testDiFiles !== []),
                ],
            ],
            // the plugin list reads the plugins of the suite's DI files through this reader
            PluginListGenerator::class => [
                'arguments' => ['reader' => ['instance' => TestDiReader::class]],
            ],
            TestDiReader::class => [
                'arguments' => [
                    'reader' => ['instance' => DiXmlReader::class],
                    'files' => $testDiFiles,
                ],
            ],
        ];
    }

    /**
     * Replaces the object manager's list of classes that have plugins with one that comes from the di.xml files (never
     * from generated/metadata/interception.php) and also includes the classes with plugins in the suite's DI files
     *
     * @param array<string, true> $testPluginTypes
     */
    private function useInterceptionFromDiXml(ObjectManagerInterface $objectManager, array $testPluginTypes): void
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
            new TestDiInterception($magentoInterception, $objectManagerConfig, $testPluginTypes)
        );
    }

    /**
     * The types that have plugins in the given DI configuration
     *
     * @param array<mixed> $config
     * @return array<string, true>
     */
    private function pluginTypes(array $config): array
    {
        $types = [];

        foreach ($config as $type => $typeConfig) {
            if (is_array($typeConfig) && !empty($typeConfig['plugins'])) {
                $types[ltrim((string) $type, '\\')] = true;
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
     * Reads the suite's DI files with Magento's DI XML reader (which also validates them), without Magento's cache, so
     * changes apply right away
     *
     * @param list<string> $files
     * @return array<mixed>
     */
    private function readDiFiles(ObjectManagerInterface $objectManager, array $files): array
    {
        if ($files === []) {
            return [];
        }

        $reader = $objectManager->create(DiXmlReader::class, ['fileResolver' => new DiFileList($files)]);
        assert($reader instanceof DiXmlReader);

        return $reader->read(TestDiReader::SCOPE);
    }

    private function absolutePath(string $path): string
    {
        return str_starts_with($path, '/') ? $path : $this->basePath . '/' . $path;
    }

    /**
     * The scopes the plugin list reads plugins from, in order. Magento adds the current area at the end.
     *
     * @return array<string, string>
     */
    private function pluginScopes(bool $withTestDi): array
    {
        $scopes = ['primary' => 'primary', 'first' => Area::AREA_GLOBAL];

        if ($withTestDi) {
            $scopes['test_di'] = TestDiReader::SCOPE;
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
                SuiteSettings::NO_AREA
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
     * @return array<string, int>|null
     */
    private function cacheTypesWithoutEnvPhp(): ?array
    {
        if ($this->cacheTypesWithoutEnvPhp === false) {
            $this->cacheTypesWithoutEnvPhp = (new CacheTypes($this->rootDir()))->forProjectWithoutEnvPhp();
        }

        return $this->cacheTypesWithoutEnvPhp;
    }

    /**
     * Once per run: a warning when the project's app/etc/env.php turns off the cache types that keep the DI
     * configuration, which makes every scenario slow
     */
    private function warnWhenDiCachesAreOff(): void
    {
        if ($this->cacheWarningShown) {
            return;
        }

        $this->cacheWarningShown = true;
        $off = (new CacheTypes($this->rootDir()))->diCacheTypesOffInEnvPhp();
        if ($off === []) {
            return;
        }

        fwrite(STDERR, sprintf(
            "Warning: these Magento cache types are off in app/etc/env.php: %s. Every scenario then reads the whole DI "
            . "configuration again, so the tests are slow. Turn them on in app/etc/env.php (cache_types), for example "
            . "with: bin/magento cache:enable %s\n",
            implode(', ', $off),
            implode(' ', $off)
        ));
    }

    private function cacheFolder(): CacheFolder
    {
        return $this->cacheFolder ??= new CacheFolder($this->rootDir(), $this->cacheFolderPath);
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
