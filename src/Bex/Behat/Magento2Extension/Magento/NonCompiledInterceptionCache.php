<?php

declare(strict_types=1);

namespace Bex\Behat\Magento2Extension\Magento;

use Magento\Framework\Cache\FrontendInterface;
use Magento\Framework\Interception\Config\CacheManager;
use Magento\Framework\Serialize\SerializerInterface;

/**
 * Storage of the list of classes that have plugins, like Magento's own, but it never uses the compiled list
 *
 * Magento's version loads generated/metadata/interception.php whenever that file exists, even in the developer DI
 * environment. This one only uses Magento's configuration cache, where the developer environment keeps the list it
 * builds from the di.xml files.
 */
final class NonCompiledInterceptionCache extends CacheManager
{
    /**
     * Doesn't call the parent constructor: it only needs the parts for the compiled list, which this class never uses
     */
    public function __construct(
        private readonly FrontendInterface $configCache,
        private readonly SerializerInterface $serializer,
    ) {
    }

    /**
     * @return array<string, bool>|null
     */
    public function load(string $key): ?array
    {
        $data = $this->configCache->load($key);

        if (!is_string($data) || $data === '') {
            return null;
        }

        $intercepted = $this->serializer->unserialize($data);

        /** @var array<string, bool>|null */
        return is_array($intercepted) ? $intercepted : null;
    }

    /**
     * @param array<mixed> $data
     */
    public function save(string $key, array $data): void
    {
        $this->configCache->save((string) $this->serializer->serialize($data), $key);
    }

    /**
     * Writing the compiled list is the job of setup:di:compile, never of the tests
     *
     * @param array<mixed> $data
     */
    public function saveCompiled(string $key, array $data): void
    {
    }

    public function clean(string $key): void
    {
        $this->configCache->remove($key);
    }
}
