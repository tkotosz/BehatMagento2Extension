Feature: A fresh object manager for every scenario
  In order to write scenarios that don't depend on each other
  As a developer
  I want every scenario to start without any service state left by the previous one

  Background:
    Given I have a Magento module called "Acme_Shop"
    And I have the class "Acme\Shop\Service\Basket":
      """
      <?php

      namespace Acme\Shop\Service;

      class Basket
      {
          /** @var list<string> */
          private array $items = [];

          public function add(string $sku): void
          {
              $this->items[] = $sku;
          }

          public function count(): int
          {
              return count($this->items);
          }
      }
      """
    And I have the context:
      """
      <?php

      use Acme\Shop\Service\Basket;
      use Behat\Behat\Context\Context;
      use Behat\Step\Given;
      use Behat\Step\Then;
      use Behat\Step\When;

      class FeatureContext implements Context
      {
          private static array $memoryUsage = [];

          public function __construct(private readonly Basket $basket)
          {
          }

          #[Given('I add :sku to the basket')]
          public function iAddToTheBasket(string $sku, Basket $basket): void
          {
              $basket->add($sku);
          }

          #[Then('the basket has :count item(s)')]
          public function theBasketHasItems(int $count): void
          {
              if ($this->basket->count() !== $count) {
                  throw new RuntimeException('The basket has ' . $this->basket->count() . ' items');
              }
          }

          #[When('I record the memory usage')]
          public function iRecordTheMemoryUsage(): void
          {
              gc_collect_cycles();
              self::$memoryUsage[] = memory_get_usage();

              // from the 20th scenario on, memory has to stay flat: no object manager may be kept from earlier ones
              if (count(self::$memoryUsage) > 20) {
                  $growth = end(self::$memoryUsage) - self::$memoryUsage[19];
                  if ($growth > 5 * 1024 * 1024) {
                      throw new RuntimeException(sprintf('Memory grew by %.1f MB since the 20th scenario', $growth / 1048576));
                  }
              }
          }
      }
      """
    And I have the configuration:
      """
      <?php

      use Behat\Config\Config;
      use Behat\Config\Extension;
      use Behat\Config\Profile;
      use Behat\Config\Suite;
      use Bex\Behat\Magento2Extension\ServiceContainer\Magento2Extension;

      return (new Config())->withProfile(
          (new Profile('default'))
              ->withExtension(new Extension(Magento2Extension::class))
              ->withSuite(new Suite('default', [
                  'contexts' => ['FeatureContext'],
                  'services' => '@bex_magento2.service_container',
                  'autowire' => true,
              ]))
      );
      """

  Scenario: The context and the steps of a scenario get the same service instance
    Given I have the feature:
      """
      Feature: Basket

        Scenario: Adding items
          Given I add "SKU-1" to the basket
          And I add "SKU-2" to the basket
          Then the basket has 2 items
      """
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"

  Scenario: The next scenario starts with new service instances
    Given I have the feature:
      """
      Feature: Basket

        Scenario: Adding an item
          Given I add "SKU-1" to the basket
          Then the basket has 1 item

        Scenario: Adding another item
          Given I add "SKU-2" to the basket
          Then the basket has 1 item
      """
    When I run Behat
    Then it should pass with "2 scenarios (2 passed)"

  Scenario: Every example of a scenario outline starts with new service instances
    Given I have the feature:
      """
      Feature: Basket

        Scenario Outline: Adding an item
          Given I add "<sku>" to the basket
          Then the basket has 1 item

          Examples:
            | sku   |
            | SKU-1 |
            | SKU-2 |
            | SKU-3 |
      """
    When I run Behat
    Then it should pass with "3 scenarios (3 passed)"

  Scenario: Memory stays flat over many scenarios
    Given I have a feature with 200 scenarios
    When I run Behat
    Then it should pass with "200 scenarios (200 passed)"
