<?php

declare(strict_types=1);

namespace Bex\Behat\Magento2Extension\Magento;

use Magento\Framework\App\ObjectManager;
use RuntimeException;

/**
 * Magento's object manager, which also hands out Behat's Mink, and leaves Behat's other objects to Behat
 *
 * Every class Magento creates gets its constructor arguments from here, so contexts, steps and the classes Magento
 * creates (like helper classes of the tests) all get the same objects:
 * - Behat\Mink\Mink: Behat's Mink (when Behat's MinkExtension is enabled)
 * - Behat\Mink\Session: the default Mink session of the scenario. It's a proxy that asks Mink for the session the first
 *   time it's used, because Mink only picks the scenario's default session (for example for @javascript) after the
 *   contexts were created.
 * Other objects of Behat and its extensions (classes in the Behat\ and FriendsOfBehat\ namespaces) belong to Behat, so
 * this object manager doesn't create them: Magento would create empty ones, not the ones Behat set up. Plain Behat and
 * Symfony's container don't create them either: they only hand out services that were registered.
 */
final class TestObjectManager extends ObjectManager
{
    private const MINK = 'Behat\Mink\Mink';

    private const MINK_SESSION = 'Behat\Mink\Session';

    /**
     * Id under which the Mink session proxy asks this object manager for the real session
     */
    private const DEFAULT_MINK_SESSION = 'bex_magento2.default_mink_session';

    private ?object $mink = null;

    private ?object $minkSessionProxy = null;

    /**
     * Behat's Mink service, or null when Behat's MinkExtension is not enabled
     */
    public function useMink(?object $mink): void
    {
        $this->mink = $mink;
    }

    /**
     * @param string $type
     */
    public function get($type)
    {
        return $this->behatObject($type) ?? parent::get($type);
    }

    /**
     * @param string $type
     * @param array<mixed> $arguments
     */
    public function create($type, array $arguments = [])
    {
        return $this->behatObject($type) ?? parent::create($type, $arguments);
    }

    private function behatObject(string $type): ?object
    {
        $type = ltrim($type, '\\');

        if ($type === self::DEFAULT_MINK_SESSION) {
            return $this->callMink('getSession');
        }

        $class = ltrim($this->_config->getPreference($type), '\\');

        return match (true) {
            $class === self::MINK => $this->mink(),
            $class === self::MINK_SESSION => $this->minkSessionProxy(),
            str_starts_with($class, 'Behat\\'), str_starts_with($class, 'FriendsOfBehat\\') => throw new RuntimeException(sprintf(
                '%s belongs to Behat or one of its extensions, so Magento\'s object manager does not create it. Of '
                . 'Behat\'s objects, the Magento extension provides %s and %s (the default Mink session of the scenario).',
                $class,
                self::MINK,
                self::MINK_SESSION
            )),
            default => null,
        };
    }

    private function mink(): object
    {
        if ($this->mink === null) {
            throw new RuntimeException(sprintf('%s is only available when Behat\'s MinkExtension is enabled.', self::MINK));
        }

        return $this->mink;
    }

    /**
     * A Magento-generated proxy of the session (Behat\Mink\Session\Proxy, a subclass of it), which gets the real session
     * from this object manager the first time one of its methods is called
     */
    private function minkSessionProxy(): object
    {
        $this->mink();

        if ($this->minkSessionProxy === null) {
            $proxy = parent::create(self::MINK_SESSION . '\Proxy', ['instanceName' => self::DEFAULT_MINK_SESSION]);
            assert(is_object($proxy));
            $this->minkSessionProxy = $proxy;
        }

        return $this->minkSessionProxy;
    }

    private function callMink(string $method): object
    {
        $result = $this->mink()->{$method}();
        assert(is_object($result));

        return $result;
    }
}
