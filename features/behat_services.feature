Feature: Services of Behat and its extensions
  In order to use what Behat extensions provide in my tests
  As a developer
  I want my contexts, steps and the classes Magento creates to get the services of Behat and its extensions

  Background:
    Given I have a Magento module called "Acme_Shop"
    And I have the context file "AcmeBehatExtension.php":
      """
      <?php

      namespace Acme\Test;

      use Behat\Testwork\ServiceContainer\Extension;
      use Behat\Testwork\ServiceContainer\ExtensionManager;
      use Symfony\Component\Config\Definition\Builder\ArrayNodeDefinition;
      use Symfony\Component\DependencyInjection\ContainerBuilder;
      use Symfony\Component\DependencyInjection\Definition;

      interface ClockInterface
      {
          public function today(): string;
      }

      final class Clock implements ClockInterface
      {
          public function __construct(private readonly string $today)
          {
          }

          public function today(): string
          {
              return $this->today;
          }
      }

      final class Greeting
      {
          public function __construct(public readonly string $text)
          {
          }
      }

      /**
       * A Behat extension with a private service (acme.clock) and two services of the same class
       */
      final class AcmeBehatExtension implements Extension
      {
          public function getConfigKey(): string
          {
              return 'acme';
          }

          public function initialize(ExtensionManager $extensionManager): void
          {
          }

          public function configure(ArrayNodeDefinition $builder): void
          {
              $builder->children()->scalarNode('today')->defaultValue('2026-01-01')->end()->end();
          }

          public function load(ContainerBuilder $container, array $config): void
          {
              $container->setDefinition('acme.clock', new Definition(Clock::class, [$config['today']]));
              $container->setDefinition('acme.greeting.formal', (new Definition(Greeting::class, ['Good morning']))->setPublic(true));
              $container->setDefinition('acme.greeting.casual', (new Definition(Greeting::class, ['Hi']))->setPublic(true));
          }

          public function process(ContainerBuilder $container): void
          {
          }
      }
      """
    And I have the test class "Acme\Test\ShopCalendar":
      """
      <?php

      namespace Acme\Test;

      class ShopCalendar
      {
          public function __construct(public readonly Clock $clock)
          {
          }
      }
      """

  Scenario: A Behat service by its class, in a context, a step and a class Magento creates
    Given I have the context:
      """
      <?php

      use Acme\Test\Clock;
      use Acme\Test\ShopCalendar;
      use Behat\Behat\Context\Context;
      use Behat\Step\Then;

      class FeatureContext implements Context
      {
          public function __construct(private readonly Clock $clock)
          {
          }

          #[Then('today is :date everywhere')]
          public function todayIsEverywhere(string $date, Clock $clock, ShopCalendar $calendar): void
          {
              if ($this->clock->today() !== $date || $clock !== $this->clock || $calendar->clock !== $this->clock) {
                  throw new RuntimeException('Not the clock of the Behat extension');
              }
          }
      }
      """
    And I have the feature:
      """
      Feature: Calendar

        Scenario: Today
          Then today is "2026-12-24" everywhere
      """
    And I have the configuration:
      """
      <?php

      require_once __DIR__ . '/features/bootstrap/AcmeBehatExtension.php';

      use Acme\Test\AcmeBehatExtension;
      use Behat\Config\Config;
      use Behat\Config\Extension;
      use Behat\Config\Profile;
      use Behat\Config\Suite;
      use Bex\Behat\Magento2Extension\ServiceContainer\Magento2Extension;

      return (new Config())->withProfile(
          (new Profile('default'))
              ->withExtension(new Extension(AcmeBehatExtension::class, ['today' => '2026-12-24']))
              ->withExtension(new Extension(Magento2Extension::class))
              ->withSuite(new Suite('default', [
                  'contexts' => ['FeatureContext'],
                  'magento' => [],
              ]))
      );
      """
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"

  Scenario: A Behat service by its id
    Given I have the context:
      """
      <?php

      use Acme\Test\Greeting;
      use Behat\Behat\Context\Context;
      use Behat\Step\Then;

      class FeatureContext implements Context
      {
          public function __construct(private readonly Greeting $greeting)
          {
          }

          #[Then('the greeting is :text')]
          public function theGreetingIs(string $text): void
          {
              if ($this->greeting->text !== $text) {
                  throw new RuntimeException('The greeting is ' . $this->greeting->text);
              }
          }
      }
      """
    And I have the feature:
      """
      Feature: Greeting

        Scenario: Formal
          Then the greeting is "Good morning"
      """
    And I have the configuration:
      """
      <?php

      require_once __DIR__ . '/features/bootstrap/AcmeBehatExtension.php';

      use Acme\Test\AcmeBehatExtension;
      use Behat\Config\Config;
      use Behat\Config\Extension;
      use Behat\Config\Profile;
      use Behat\Config\Suite;
      use Bex\Behat\Magento2Extension\ServiceContainer\Magento2Extension;

      return (new Config())->withProfile(
          (new Profile('default'))
              ->withExtension(new Extension(AcmeBehatExtension::class))
              ->withExtension(new Extension(Magento2Extension::class))
              ->withSuite(
                  (new Suite('default', ['magento' => []]))->addContext('FeatureContext', ['@acme.greeting.formal'])
              )
      );
      """
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"

  Scenario: Several Behat services of the same class
    Given I have the context:
      """
      <?php

      use Acme\Test\Greeting;
      use Behat\Behat\Context\Context;
      use Behat\Step\Then;

      class FeatureContext implements Context
      {
          #[Then('the greeting is :text')]
          public function theGreetingIs(string $text, Greeting $greeting): void
          {
          }
      }
      """
    And I have the feature:
      """
      Feature: Greeting

        Scenario: Formal
          Then the greeting is "Good morning"
      """
    And I have the configuration:
      """
      <?php

      require_once __DIR__ . '/features/bootstrap/AcmeBehatExtension.php';

      use Acme\Test\AcmeBehatExtension;
      use Behat\Config\Config;
      use Behat\Config\Extension;
      use Behat\Config\Profile;
      use Behat\Config\Suite;
      use Bex\Behat\Magento2Extension\ServiceContainer\Magento2Extension;

      return (new Config())->withProfile(
          (new Profile('default'))
              ->withExtension(new Extension(AcmeBehatExtension::class))
              ->withExtension(new Extension(Magento2Extension::class))
              ->withSuite(new Suite('default', ['contexts' => ['FeatureContext'], 'magento' => []]))
      );
      """
    When I run Behat
    Then it should fail with "Behat has several services of the class Acme\Test\Greeting (acme.greeting.formal, acme.greeting.casual): ask for one by its id, like '@acme.greeting.formal'."

  Scenario: A Behat service by an interface, through a preference in the suite's DI file
    Given I have the test class "Acme\Test\ShopClock":
      """
      <?php

      namespace Acme\Test;

      class ShopClock
      {
          public function __construct(public readonly ClockInterface $clock)
          {
          }
      }
      """
    And I have the DI file "features/bootstrap/di/test.xml":
      """
      <?xml version="1.0"?>
      <config xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="urn:magento:framework:ObjectManager/etc/config.xsd">
          <preference for="Acme\Test\ClockInterface" type="Acme\Test\Clock"/>
      </config>
      """
    And I have the context:
      """
      <?php

      use Acme\Test\ShopClock;
      use Behat\Behat\Context\Context;
      use Behat\Step\Then;

      class FeatureContext implements Context
      {
          #[Then('today is :date in the shop')]
          public function todayIsInTheShop(string $date, ShopClock $shopClock): void
          {
              if ($shopClock->clock->today() !== $date) {
                  throw new RuntimeException('Today is ' . $shopClock->clock->today());
              }
          }
      }
      """
    And I have the feature:
      """
      Feature: Calendar

        Scenario: Today
          Then today is "2026-12-24" in the shop
      """
    And I have the configuration:
      """
      <?php

      require_once __DIR__ . '/features/bootstrap/AcmeBehatExtension.php';

      use Acme\Test\AcmeBehatExtension;
      use Behat\Config\Config;
      use Behat\Config\Extension;
      use Behat\Config\Profile;
      use Behat\Config\Suite;
      use Bex\Behat\Magento2Extension\ServiceContainer\Magento2Extension;

      return (new Config())->withProfile(
          (new Profile('default'))
              ->withExtension(new Extension(AcmeBehatExtension::class, ['today' => '2026-12-24']))
              ->withExtension(new Extension(Magento2Extension::class))
              ->withSuite(new Suite('default', [
                  'contexts' => ['FeatureContext'],
                  'magento' => ['di' => ['features/bootstrap/di/test.xml']],
              ]))
      );
      """
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"
