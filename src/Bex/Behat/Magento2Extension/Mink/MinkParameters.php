<?php

declare(strict_types=1);

namespace Bex\Behat\Magento2Extension\Mink;

use ArrayAccess;
use LogicException;

/**
 * The configuration of Behat's MinkExtension (base_url, sessions, ...), read-only, as a Behat service
 *
 * Available when MinkExtension is enabled, like the other Behat services: for example for the page objects of
 * friends-of-behat/page-object-extension, whose constructor takes the Mink parameters.
 *
 * @implements ArrayAccess<string, mixed>
 */
final class MinkParameters implements ArrayAccess
{
    /**
     * Name under which Magento's object manager gets the Mink parameters at startup, for di.xml arguments of the type
     * init_parameter: <argument name="minkParameters" xsi:type="init_parameter">Bex\Behat\Magento2Extension\Mink\MinkParameters::INIT_PARAMETER</argument>
     */
    public const INIT_PARAMETER = 'bex_magento2_mink_parameters';

    /**
     * @param array<string, mixed> $parameters
     */
    public function __construct(
        private readonly array $parameters,
    ) {
    }

    /**
     * @return array<string, mixed>
     */
    public function toArray(): array
    {
        return $this->parameters;
    }

    public function offsetExists(mixed $offset): bool
    {
        return isset($this->parameters[$offset]);
    }

    public function offsetGet(mixed $offset): mixed
    {
        return $this->parameters[$offset] ?? null;
    }

    public function offsetSet(mixed $offset, mixed $value): void
    {
        throw new LogicException('The Mink parameters are read-only.');
    }

    public function offsetUnset(mixed $offset): void
    {
        throw new LogicException('The Mink parameters are read-only.');
    }
}
