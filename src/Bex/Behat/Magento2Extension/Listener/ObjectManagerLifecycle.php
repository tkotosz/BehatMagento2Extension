<?php

declare(strict_types=1);

namespace Bex\Behat\Magento2Extension\Listener;

use Behat\Behat\EventDispatcher\Event\ExampleTested;
use Behat\Behat\EventDispatcher\Event\ScenarioTested;
use Behat\Testwork\EventDispatcher\Event\SuiteTested;
use Behat\Testwork\Suite\Exception\SuiteConfigurationException;
use Behat\Testwork\Suite\Suite;
use Bex\Behat\Magento2Extension\Magento\AreaSettings;
use Bex\Behat\Magento2Extension\Magento\DiConfiguration;
use Bex\Behat\Magento2Extension\Magento\ObjectManagerBuilder;
use Bex\Behat\Magento2Extension\Magento\ObjectManagerHolder;
use Bex\Behat\Magento2Extension\ServiceContainer\Magento2Extension;
use Symfony\Component\EventDispatcher\EventSubscriberInterface;

/**
 * Gives every scenario of a suite that uses Magento a new object manager, so no service state carries over
 *
 * Behat creates a scenario's contexts before it announces the scenario, so the object manager for the next scenario
 * is built when the previous one has finished (and when the suite starts, for the first one).
 */
final class ObjectManagerLifecycle implements EventSubscriberInterface
{
    private ?DiConfiguration $diConfiguration = null;

    public function __construct(
        private readonly ObjectManagerBuilder $objectManagerBuilder,
        private readonly ObjectManagerHolder $objectManagerHolder,
    ) {
    }

    public static function getSubscribedEvents(): array
    {
        return [
            SuiteTested::BEFORE => 'startSuite',
            // a low priority, so other listeners still see the scenario's services when it has finished
            ScenarioTested::AFTER => ['rebuild', -100],
            ExampleTested::AFTER => ['rebuild', -100],
            SuiteTested::AFTER => 'finishSuite',
        ];
    }

    public function startSuite(SuiteTested $event): void
    {
        $suite = $event->getSuite();

        if (!$this->usesMagento($suite)) {
            $this->finishSuite();

            return;
        }

        $this->diConfiguration = $this->objectManagerBuilder->prepare(AreaSettings::fromSuite($suite));
        $this->rebuild();
    }

    public function rebuild(): void
    {
        if ($this->diConfiguration === null) {
            return;
        }

        $this->objectManagerHolder->set($this->objectManagerBuilder->build($this->diConfiguration));
    }

    public function finishSuite(): void
    {
        $this->diConfiguration = null;
        $this->objectManagerHolder->clear();
    }

    private function usesMagento(Suite $suite): bool
    {
        $containerReference = '@' . Magento2Extension::SERVICE_CONTAINER_ID;
        $usesContainer = $suite->hasSetting('services') && $suite->getSetting('services') === $containerReference;

        if (!$usesContainer && $suite->hasSetting('magento')) {
            throw new SuiteConfigurationException(
                sprintf(
                    'The "%s" suite has a "magento" setting, but does not use Magento: set its "services" setting to "%s".',
                    $suite->getName(),
                    $containerReference
                ),
                $suite->getName()
            );
        }

        return $usesContainer;
    }
}
