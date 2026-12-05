<?php

declare(strict_types=1);

namespace Bex\Behat\Magento2Extension\HelperContainer;

use Bex\Behat\Magento2Extension\Magento\ObjectManagerHolder;
use Psr\Container\ContainerInterface;
use Throwable;

/**
 * The service container of the suites that use Magento (the extension sets it as their `services` setting)
 *
 * Service ids are class and interface names. Magento's object manager of the running scenario creates the services,
 * so they follow the DI configuration of the suite's areas, and one scenario always gets the same instance of a
 * service. Any class works, not just the ones in the DI configuration: the object manager fills in its constructor.
 */
final class MagentoServiceContainer implements ContainerInterface
{
    public function __construct(
        private readonly ObjectManagerHolder $objectManagerHolder,
    ) {
    }

    public function has(string $id): bool
    {
        // class_exists() also lets Magento generate classes like factories and proxies on demand
        return class_exists($id) || interface_exists($id);
    }

    public function get(string $id): object
    {
        if (!$this->has($id)) {
            throw new ServiceNotFound(sprintf('"%s" is not a class or interface, so Magento cannot create it.', $id));
        }

        try {
            $service = $this->objectManagerHolder->get()->get($id);
        } catch (Throwable $exception) {
            throw new ServiceNotCreated(
                sprintf('Magento could not create "%s": %s', $id, $exception->getMessage()),
                0,
                $exception
            );
        }

        if (!is_object($service)) {
            throw new ServiceNotCreated(sprintf('Magento did not return an object for "%s".', $id));
        }

        return $service;
    }
}
