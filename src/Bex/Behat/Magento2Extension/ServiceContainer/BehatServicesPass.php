<?php

declare(strict_types=1);

namespace Bex\Behat\Magento2Extension\ServiceContainer;

use Symfony\Component\DependencyInjection\Alias;
use Symfony\Component\DependencyInjection\Compiler\CompilerPassInterface;
use Symfony\Component\DependencyInjection\ContainerBuilder;

/**
 * Makes the services of Behat and its extensions available to Magento (see BehatServices)
 *
 * Runs after the extensions have defined their services, before Behat's container is compiled: every service gets a
 * public alias, so it can be fetched later even when it's private, and the classes of the services are mapped to them.
 */
final class BehatServicesPass implements CompilerPassInterface
{
    private const ALIAS_PREFIX = 'bex_magento2.behat_service.';

    public function __construct(
        private readonly string $behatServicesId,
    ) {
    }

    public function process(ContainerBuilder $container): void
    {
        /** @var array<string, string> $serviceIds service id => id to fetch it with */
        $serviceIds = [];
        /** @var array<string, list<string>> $serviceIdsByClass class => service ids */
        $serviceIdsByClass = [];

        foreach ($container->getDefinitions() as $id => $definition) {
            if ($definition->isAbstract() || str_starts_with($id, self::ALIAS_PREFIX) || str_starts_with($id, '.')) {
                continue;
            }

            if ($definition->isSynthetic()) {
                // set at runtime, like Behat's console output: public, so reachable by its id
                $serviceIds[$id] = $id;
                continue;
            }

            $container->setAlias(self::ALIAS_PREFIX . $id, (new Alias($id))->setPublic(true));
            $serviceIds[$id] = self::ALIAS_PREFIX . $id;

            $class = $container->getParameterBag()->resolveValue($definition->getClass());
            // Behat's autoloader is a Composer class loader: Magento code asking for one must not get Behat's
            if (is_string($class) && !str_starts_with(ltrim($class, '\\'), 'Composer\\')
                && (class_exists($class) || interface_exists($class))) {
                $serviceIdsByClass[ltrim($class, '\\')][] = $id;
            }
        }

        foreach ($container->getAliases() as $id => $alias) {
            $target = (string) $alias;
            if (!str_starts_with($id, self::ALIAS_PREFIX) && !str_starts_with($id, '.') && isset($serviceIds[$target])) {
                $serviceIds[$id] = $serviceIds[$target];
            }
        }

        $container->getDefinition($this->behatServicesId)
            ->setArgument('$serviceIds', $serviceIds)
            ->setArgument('$serviceIdsByClass', $serviceIdsByClass);
    }
}
