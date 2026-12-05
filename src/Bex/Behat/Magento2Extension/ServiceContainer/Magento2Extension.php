<?php

declare(strict_types=1);

namespace Bex\Behat\Magento2Extension\ServiceContainer;

use Behat\Behat\HelperContainer\ServiceContainer\HelperContainerExtension;
use Behat\Testwork\EventDispatcher\ServiceContainer\EventDispatcherExtension;
use Behat\Testwork\ServiceContainer\Extension;
use Behat\Testwork\ServiceContainer\ExtensionManager;
use Behat\Testwork\Suite\Exception\SuiteConfigurationException;
use Bex\Behat\Magento2Extension\HelperContainer\MagentoServiceContainer;
use Bex\Behat\Magento2Extension\Listener\ObjectManagerLifecycle;
use Bex\Behat\Magento2Extension\Magento\BehatServices;
use Bex\Behat\Magento2Extension\Magento\ObjectManagerBuilder;
use Bex\Behat\Magento2Extension\Magento\ObjectManagerHolder;
use Bex\Behat\Magento2Extension\Mink\MinkParameters;
use Symfony\Component\Config\Definition\Builder\ArrayNodeDefinition;
use Symfony\Component\DependencyInjection\Compiler\PassConfig;
use Symfony\Component\DependencyInjection\ContainerBuilder;
use Symfony\Component\DependencyInjection\Definition;
use Symfony\Component\DependencyInjection\Reference;

/**
 * Entry point of the extension: its configuration and the services it adds to Behat
 *
 * A suite uses Magento when it has a `magento` setting, which chooses the area and the DI files. The extension
 * then gives the suite its service container (Behat's `services` setting), so the suite's contexts get Magento services,
 * and turns on Behat's autowiring for it, unless the suite turns it off.
 */
final class Magento2Extension implements Extension
{
    public const CONFIG_KEY = 'bex_magento2';

    /**
     * Id of the service container the extension sets as the `services` setting of the suites that use Magento
     */
    public const SERVICE_CONTAINER_ID = 'bex_magento2.service_container';

    private const OBJECT_MANAGER_BUILDER_ID = 'bex_magento2.object_manager_builder';

    private const OBJECT_MANAGER_HOLDER_ID = 'bex_magento2.object_manager_holder';

    private const OBJECT_MANAGER_LIFECYCLE_ID = 'bex_magento2.object_manager_lifecycle';

    private const BEHAT_SERVICES_ID = 'bex_magento2.behat_services';

    private const MINK_PARAMETERS_ID = 'bex_magento2.mink_parameters';


    public function getConfigKey(): string
    {
        return self::CONFIG_KEY;
    }

    public function initialize(ExtensionManager $extensionManager): void
    {
        // nothing to do here
    }

    public function configure(ArrayNodeDefinition $builder): void
    {
        $builder
            ->addDefaultsIfNotSet()
            ->children()
                ->scalarNode('bootstrap')
                    ->info("Path of Magento's app/bootstrap.php, relative to the folder of the Behat configuration")
                    ->defaultValue('app/bootstrap.php')
                    ->cannotBeEmpty()
                ->end()
                ->scalarNode('cache_dir')
                    ->info(
                        'Folder for the files Magento writes while the tests run (generated classes, caches), '
                        . 'relative to the folder of the Behat configuration. Default: behat-magento2-extension in the '
                        . 'system temp folder'
                    )
                    ->defaultNull()
                ->end()
            ->end();
    }

    public function load(ContainerBuilder $container, array $config): void
    {
        // Behat has already validated the configuration against the tree in configure(), which gives it this shape
        /** @var array{bootstrap: string, cache_dir: string|null} $config */
        $basePath = $container->getParameter('paths.base');
        assert(is_string($basePath));

        // the paths may also use Behat's parameters, like %paths.base%/app/bootstrap.php
        $bootstrapPath = $container->getParameterBag()->resolveValue($config['bootstrap']);
        assert(is_string($bootstrapPath));

        $cacheFolder = $config['cache_dir'] !== null
            ? $container->getParameterBag()->resolveValue($config['cache_dir'])
            : sys_get_temp_dir() . '/behat-magento2-extension';
        assert(is_string($cacheFolder));

        // the services of Behat and its extensions, collected after all extensions have defined theirs
        $container->setDefinition(
            self::BEHAT_SERVICES_ID,
            new Definition(BehatServices::class, [new Reference('service_container')])
        );
        $container->addCompilerPass(
            new BehatServicesPass(self::BEHAT_SERVICES_ID),
            PassConfig::TYPE_BEFORE_OPTIMIZATION,
            -1000
        );

        $container->setDefinition(
            self::OBJECT_MANAGER_BUILDER_ID,
            new Definition(ObjectManagerBuilder::class, [
                $this->absolutePath($bootstrapPath, $basePath),
                $basePath,
                $this->absolutePath($cacheFolder, $basePath),
                new Reference(self::BEHAT_SERVICES_ID),
            ])
        );

        $container->setDefinition(self::OBJECT_MANAGER_HOLDER_ID, new Definition(ObjectManagerHolder::class));

        $lifecycle = new Definition(ObjectManagerLifecycle::class, [
            new Reference(self::OBJECT_MANAGER_BUILDER_ID),
            new Reference(self::OBJECT_MANAGER_HOLDER_ID),
        ]);
        $lifecycle->addTag(EventDispatcherExtension::SUBSCRIBER_TAG);
        $container->setDefinition(self::OBJECT_MANAGER_LIFECYCLE_ID, $lifecycle);

        // Behat requires helper containers not to be shared: it asks for one each time it builds a scenario's contexts
        $serviceContainer = new Definition(MagentoServiceContainer::class, [
            new Reference(self::OBJECT_MANAGER_HOLDER_ID),
            new Reference(self::BEHAT_SERVICES_ID),
        ]);
        $serviceContainer->setShared(false);
        $serviceContainer->setPublic(true);
        $serviceContainer->addTag(HelperContainerExtension::HELPER_CONTAINER_TAG);
        $container->setDefinition(self::SERVICE_CONTAINER_ID, $serviceContainer);
    }

    public function process(ContainerBuilder $container): void
    {
        $this->setUpMagentoSuites($container);
        $this->addMinkParameters($container);
    }

    /**
     * With Behat's MinkExtension, its configuration as a service, like FriendsOfBehat's SymfonyExtension has it
     */
    private function addMinkParameters(ContainerBuilder $container): void
    {
        if ($container->hasParameter('mink.parameters')) {
            $container->setDefinition(self::MINK_PARAMETERS_ID, new Definition(MinkParameters::class, ['%mink.parameters%']));
        }
    }

    /**
     * Gives every suite that has a `magento` setting this extension's container as its `services`, and autowiring
     * (Behat's `autowire` setting) unless the suite sets it itself
     *
     * Behat keeps the configured suites in the suite.configurations parameter until it builds them, so they can still
     * be changed here.
     */
    private function setUpMagentoSuites(ContainerBuilder $container): void
    {
        $suites = $container->getParameter('suite.configurations');
        assert(is_array($suites));
        $containerReference = '@' . self::SERVICE_CONTAINER_ID;

        foreach ($suites as $name => $suite) {
            if (!is_array($suite) || !is_array($suite['settings'] ?? null) || !array_key_exists('magento', $suite['settings'])) {
                continue;
            }

            $services = $suite['settings']['services'] ?? null;
            if ($services !== null && $services !== $containerReference) {
                throw new SuiteConfigurationException(
                    sprintf(
                        'The "%s" suite uses Magento (it has a "magento" setting), so its services come from Magento: '
                        . 'remove its "services" setting.',
                        $name
                    ),
                    (string) $name
                );
            }

            $suite['settings']['services'] = $containerReference;
            $suite['settings']['autowire'] ??= true;
            $suites[$name] = $suite;
        }

        $container->setParameter('suite.configurations', $suites);
    }

    private function absolutePath(string $path, string $basePath): string
    {
        if (str_starts_with($path, '/')) {
            return $path;
        }

        return $basePath . '/' . $path;
    }
}
