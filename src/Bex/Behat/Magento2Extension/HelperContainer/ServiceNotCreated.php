<?php

declare(strict_types=1);

namespace Bex\Behat\Magento2Extension\HelperContainer;

use Psr\Container\ContainerExceptionInterface;
use RuntimeException;

final class ServiceNotCreated extends RuntimeException implements ContainerExceptionInterface
{
}
