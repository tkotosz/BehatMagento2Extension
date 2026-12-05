<?php

declare(strict_types=1);

namespace Bex\Behat\Magento2Extension\Magento;

use Magento\Framework\App\ObjectManager;
use RuntimeException;

/**
 * Magento's object manager, which first looks in Behat's container: the services of Behat and its extensions (like
 * Mink) come from there
 *
 * Every class Magento creates gets its constructor arguments from here, so contexts, steps and the classes Magento
 * creates (like helper classes of the tests) all get the same objects:
 * - a class (or, through a preference, an interface) that a service of Behat or an extension has: that service
 * - Behat\Mink\Session: the default Mink session of the scenario. It's a proxy that asks Mink for the session the first
 *   time it's used, because Mink only picks the scenario's default session (for example for @javascript) after the
 *   contexts were created.
 * - anything else: Magento creates it, except other classes of Behat and its extensions (in the Behat\ and
 *   FriendsOfBehat\ namespaces): those belong to Behat, and Magento would only create empty ones.
 */
final class TestObjectManager extends ObjectManager
{
    private const MINK = 'Behat\Mink\Mink';

    private const MINK_SESSION = 'Behat\Mink\Session';

    /**
     * Id under which the Mink session proxy asks this object manager for the real session
     */
    private const DEFAULT_MINK_SESSION = 'bex_magento2.default_mink_session';

    private ?BehatServices $behatServices = null;

    private ?object $minkSessionProxy = null;

    public function useBehatServices(BehatServices $behatServices): void
    {
        $this->behatServices = $behatServices;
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
        if ($this->behatServices === null) {
            return null;
        }

        $type = ltrim($type, '\\');

        if ($type === self::DEFAULT_MINK_SESSION) {
            $mink = $this->mink();
            assert(method_exists($mink, 'getSession'));
            $session = $mink->getSession();
            assert(is_object($session));

            return $session;
        }

        $class = ltrim($this->_config->getPreference($type), '\\');

        return match (true) {
            $this->behatServices->hasClass($class) => $this->behatServices->getByClass($class),
            $class === self::MINK_SESSION => $this->minkSessionProxy(),
            str_starts_with($class, 'Behat\\'), str_starts_with($class, 'FriendsOfBehat\\') => throw new RuntimeException(sprintf(
                '%s belongs to Behat or one of its extensions, but none of them has a service of it, so Magento\'s '
                . 'object manager does not create it.',
                $class
            )),
            default => null,
        };
    }

    /**
     * Behat's Mink service, for the default Mink session
     */
    private function mink(): object
    {
        if ($this->behatServices === null || !$this->behatServices->hasClass(self::MINK)) {
            throw new RuntimeException(sprintf(
                '%s (the default Mink session of the scenario) is only available when Behat\'s MinkExtension is enabled.',
                self::MINK_SESSION
            ));
        }

        return $this->behatServices->getByClass(self::MINK);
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
}
