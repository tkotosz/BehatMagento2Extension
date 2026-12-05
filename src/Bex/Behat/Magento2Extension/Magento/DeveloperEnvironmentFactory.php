<?php

declare(strict_types=1);

namespace Bex\Behat\Magento2Extension\Magento;

use Magento\Framework\App\EnvironmentFactory;
use Magento\Framework\App\EnvironmentInterface;
use Magento\Framework\App\ObjectManager\Environment\Developer;

/**
 * Always picks Magento's developer DI environment, which reads the DI configuration from the modules' di.xml files
 *
 * Magento itself picks the compiled environment whenever generated/metadata/global.php exists.
 */
final class DeveloperEnvironmentFactory extends EnvironmentFactory
{
    public function createEnvironment(): EnvironmentInterface
    {
        return new Developer($this);
    }
}
