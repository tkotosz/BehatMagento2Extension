<?php

declare(strict_types=1);

namespace Bex\Behat\Magento2Extension\Magento;

use Magento\Framework\App\ObjectManagerFactory;

/**
 * Magento's object manager factory, set up to always use the developer DI environment, and to make the extension's
 * object manager (which also hands out Behat's Mink)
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
}
