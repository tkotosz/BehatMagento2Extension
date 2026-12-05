<?php

declare(strict_types=1);

namespace Bex\Behat\Magento2Extension\Magento;

use Magento\Framework\App\ObjectManagerFactory;

/**
 * Magento's object manager factory, set up to always use the developer DI environment
 *
 * @see DeveloperEnvironmentFactory
 */
final class DeveloperObjectManagerFactory extends ObjectManagerFactory
{
    /**
     * @var string
     */
    protected $envFactoryClassName = DeveloperEnvironmentFactory::class;
}
