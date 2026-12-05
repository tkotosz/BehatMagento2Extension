<?php

declare(strict_types=1);

namespace Bex\Behat\Magento2Extension\Magento;

use LogicException;
use Magento\Framework\ObjectManagerInterface;

/**
 * Holds the object manager of the running scenario
 */
final class ObjectManagerHolder
{
    private ?ObjectManagerInterface $objectManager = null;

    public function get(): ObjectManagerInterface
    {
        if ($this->objectManager === null) {
            throw new LogicException('Magento is not running: the current suite does not use the Magento service container.');
        }

        return $this->objectManager;
    }

    public function set(ObjectManagerInterface $objectManager): void
    {
        $this->objectManager = $objectManager;
    }

    public function clear(): void
    {
        $this->objectManager = null;
    }
}
