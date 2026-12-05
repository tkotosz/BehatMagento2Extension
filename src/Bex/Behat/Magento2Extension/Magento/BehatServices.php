<?php

declare(strict_types=1);

namespace Bex\Behat\Magento2Extension\Magento;

use Psr\Container\ContainerInterface;
use RuntimeException;

/**
 * The services of Behat and its extensions (like Mink), by id and by class, for Magento's object manager and contexts
 *
 * @see \Bex\Behat\Magento2Extension\ServiceContainer\BehatServicesPass which collects them
 */
final class BehatServices
{
    /**
     * @param array<string, string> $serviceIds service id => id to fetch it with from Behat's container
     * @param array<string, list<string>> $serviceIdsByClass class => ids of the services of that class
     */
    public function __construct(
        private readonly ContainerInterface $behatContainer,
        private readonly array $serviceIds = [],
        private readonly array $serviceIdsByClass = [],
    ) {
    }

    public function hasId(string $id): bool
    {
        return isset($this->serviceIds[$id]);
    }

    public function getById(string $id): object
    {
        if (!isset($this->serviceIds[$id])) {
            throw new RuntimeException(sprintf('Behat has no service "%s".', $id));
        }

        $service = $this->behatContainer->get($this->serviceIds[$id]);
        assert(is_object($service));

        return $service;
    }

    public function hasClass(string $class): bool
    {
        return isset($this->serviceIdsByClass[ltrim($class, '\\')]);
    }

    public function getByClass(string $class): object
    {
        $ids = $this->serviceIdsByClass[ltrim($class, '\\')] ?? [];

        if (count($ids) !== 1) {
            throw new RuntimeException(count($ids) === 0
                ? sprintf('Behat has no service of the class %s.', $class)
                : sprintf(
                    'Behat has several services of the class %s (%s): ask for one by its id, like \'@%s\'.',
                    $class,
                    implode(', ', $ids),
                    $ids[0]
                ));
        }

        return $this->getById($ids[0]);
    }
}
