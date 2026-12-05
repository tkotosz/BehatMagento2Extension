<?php

declare(strict_types=1);

namespace Bex\Behat\Magento2Extension\HelperContainer;

use Psr\Container\NotFoundExceptionInterface;
use RuntimeException;

final class ServiceNotFound extends RuntimeException implements NotFoundExceptionInterface
{
}
