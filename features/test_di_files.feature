Feature: Replacing services with the suite's DI files
  In order to test my code without its real dependencies
  As a developer
  I want a suite to apply di.xml files of the tests on top of its area

  Background:
    Given I have a Magento module called "Acme_Shop"
    And the Magento module "Magento_Store" is enabled
    And I have the interface "Acme\Shop\Service\StockSourceInterface":
      """
      <?php

      namespace Acme\Shop\Service;

      interface StockSourceInterface
      {
          public function quantity(string $sku): int;
      }
      """
    And I have the class "Acme\Shop\Service\WarehouseStockSource":
      """
      <?php

      namespace Acme\Shop\Service;

      class WarehouseStockSource implements StockSourceInterface
      {
          public function quantity(string $sku): int
          {
              throw new \RuntimeException('The warehouse is not reachable from the tests');
          }
      }
      """
    And I have the test class "Acme\Shop\Test\FakeStockSource":
      """
      <?php

      namespace Acme\Shop\Test;

      use Acme\Shop\Service\StockSourceInterface;

      class FakeStockSource implements StockSourceInterface
      {
          public function __construct(private readonly int $quantity = 5)
          {
          }

          public function quantity(string $sku): int
          {
              return $this->quantity;
          }
      }
      """
    And I have the class "Acme\Shop\Service\StockIndicator":
      """
      <?php

      namespace Acme\Shop\Service;

      class StockIndicator
      {
          public function __construct(
              private readonly StockSourceInterface $stockSource,
              private readonly int $lowStockLimit = 10,
          ) {
          }

          public function indicator(string $sku): string
          {
              $quantity = $this->stockSource->quantity($sku);

              if ($quantity === 0) {
                  return 'red';
              }

              return $quantity <= $this->lowStockLimit ? 'yellow' : 'green';
          }
      }
      """
    And the "Acme_Shop" module has the DI configuration:
      """
      <?xml version="1.0"?>
      <config xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="urn:magento:framework:ObjectManager/etc/config.xsd">
          <preference for="Acme\Shop\Service\StockSourceInterface" type="Acme\Shop\Service\WarehouseStockSource"/>
      </config>
      """
    And I have the context:
      """
      <?php

      use Acme\Shop\Service\StockIndicator;
      use Behat\Behat\Context\Context;
      use Behat\Step\Then;

      class FeatureContext implements Context
      {
          #[Then('the stock indicator of :sku is :indicator')]
          public function theStockIndicatorIs(string $sku, string $indicator, StockIndicator $stockIndicator): void
          {
              if ($stockIndicator->indicator($sku) !== $indicator) {
                  throw new RuntimeException('The stock indicator is ' . $stockIndicator->indicator($sku));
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
                  'magento' => ['di' => ['features/bootstrap/di/test.xml']],
              ]))
      );
      """

  Scenario: Replacing a service with a preference
    Given I have the DI file "features/bootstrap/di/test.xml":
      """
      <?xml version="1.0"?>
      <config xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="urn:magento:framework:ObjectManager/etc/config.xsd">
          <preference for="Acme\Shop\Service\StockSourceInterface" type="Acme\Shop\Test\FakeStockSource"/>
      </config>
      """
    And I have the feature:
      """
      Feature: Stock indicator

        Scenario: Low stock
          Then the stock indicator of "SKU-1" is "yellow"
      """
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"

  Scenario: Replacing one constructor argument and keeping the others
    Given the "Acme_Shop" module has the DI configuration:
      """
      <?xml version="1.0"?>
      <config xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="urn:magento:framework:ObjectManager/etc/config.xsd">
          <preference for="Acme\Shop\Service\StockSourceInterface" type="Acme\Shop\Service\WarehouseStockSource"/>
          <type name="Acme\Shop\Service\StockIndicator">
              <arguments>
                  <argument name="lowStockLimit" xsi:type="number">3</argument>
              </arguments>
          </type>
      </config>
      """
    And I have the DI file "features/bootstrap/di/test.xml":
      """
      <?xml version="1.0"?>
      <config xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="urn:magento:framework:ObjectManager/etc/config.xsd">
          <type name="Acme\Shop\Service\StockIndicator">
              <arguments>
                  <argument name="stockSource" xsi:type="object">Acme\Shop\Test\FakeStockSource</argument>
              </arguments>
          </type>
      </config>
      """
    And I have the feature:
      """
      Feature: Stock indicator

        Scenario: Enough stock above the configured limit
          Then the stock indicator of "SKU-1" is "green"
      """
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"

  Scenario: Replacing a service with a virtual type
    Given I have the DI file "features/bootstrap/di/test.xml":
      """
      <?xml version="1.0"?>
      <config xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="urn:magento:framework:ObjectManager/etc/config.xsd">
          <virtualType name="Acme\Shop\Test\EmptyStockSource" type="Acme\Shop\Test\FakeStockSource">
              <arguments>
                  <argument name="quantity" xsi:type="number">0</argument>
              </arguments>
          </virtualType>
          <preference for="Acme\Shop\Service\StockSourceInterface" type="Acme\Shop\Test\EmptyStockSource"/>
      </config>
      """
    And I have the feature:
      """
      Feature: Stock indicator

        Scenario: No stock
          Then the stock indicator of "SKU-1" is "red"
      """
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"

  Scenario: Adding a plugin
    Given I have the test class "Acme\Shop\Test\OutOfStockPlugin":
      """
      <?php

      namespace Acme\Shop\Test;

      use Acme\Shop\Service\StockSourceInterface;

      class OutOfStockPlugin
      {
          public function aroundQuantity(StockSourceInterface $subject, callable $proceed, string $sku): int
          {
              return 0;
          }
      }
      """
    And I have the DI file "features/bootstrap/di/test.xml":
      """
      <?xml version="1.0"?>
      <config xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="urn:magento:framework:ObjectManager/etc/config.xsd">
          <type name="Acme\Shop\Service\StockSourceInterface">
              <plugin name="acme_out_of_stock" type="Acme\Shop\Test\OutOfStockPlugin"/>
          </type>
      </config>
      """
    And I have the feature:
      """
      Feature: Stock indicator

        Scenario: No stock
          Then the stock indicator of "SKU-1" is "red"
      """
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"

  Scenario: Adding a plugin, also when Magento creates classes with plugins while it starts
    # Magento creates the database connection while it starts (for its caches), and Magento_Catalog has plugins on it:
    # the plugins of the suite's DI files still apply
    Given the "Acme_Shop" module has the DI configuration for the "frontend" area:
      """
      <?xml version="1.0"?>
      <config xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="urn:magento:framework:ObjectManager/etc/config.xsd">
          <type name="Magento\Framework\App\ResourceConnection">
              <plugin name="acme_table_names" type="Acme\Shop\Plugin\TableNamePlugin"/>
          </type>
      </config>
      """
    And I have the class "Acme\Shop\Plugin\TableNamePlugin":
      """
      <?php

      namespace Acme\Shop\Plugin;

      use Magento\Framework\App\ResourceConnection;

      class TableNamePlugin
      {
          public function afterGetTableName(ResourceConnection $subject, string $tableName): string
          {
              return $tableName;
          }
      }
      """
    And I have the test class "Acme\Shop\Test\OutOfStockPlugin":
      """
      <?php

      namespace Acme\Shop\Test;

      use Acme\Shop\Service\StockSourceInterface;

      class OutOfStockPlugin
      {
          public function aroundQuantity(StockSourceInterface $subject, callable $proceed, string $sku): int
          {
              return 0;
          }
      }
      """
    And I have the DI file "features/bootstrap/di/test.xml":
      """
      <?xml version="1.0"?>
      <config xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="urn:magento:framework:ObjectManager/etc/config.xsd">
          <type name="Acme\Shop\Service\StockSourceInterface">
              <plugin name="acme_out_of_stock" type="Acme\Shop\Test\OutOfStockPlugin"/>
          </type>
      </config>
      """
    And I have the feature:
      """
      Feature: Stock indicator

        Scenario: No stock
          Then the stock indicator of "SKU-1" is "red"
      """
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"

  Scenario: Disabling a plugin
    Given I have the class "Acme\Shop\Plugin\WarehouseOfflinePlugin":
      """
      <?php

      namespace Acme\Shop\Plugin;

      use Acme\Shop\Service\StockSourceInterface;

      class WarehouseOfflinePlugin
      {
          public function aroundQuantity(StockSourceInterface $subject, callable $proceed, string $sku): int
          {
              throw new \RuntimeException('The warehouse is offline');
          }
      }
      """
    And the "Acme_Shop" module has the DI configuration:
      """
      <?xml version="1.0"?>
      <config xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="urn:magento:framework:ObjectManager/etc/config.xsd">
          <preference for="Acme\Shop\Service\StockSourceInterface" type="Acme\Shop\Test\FakeStockSource"/>
          <type name="Acme\Shop\Service\StockSourceInterface">
              <plugin name="acme_warehouse_offline" type="Acme\Shop\Plugin\WarehouseOfflinePlugin"/>
          </type>
      </config>
      """
    And I have the DI file "features/bootstrap/di/test.xml":
      """
      <?xml version="1.0"?>
      <config xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="urn:magento:framework:ObjectManager/etc/config.xsd">
          <type name="Acme\Shop\Service\StockSourceInterface">
              <plugin name="acme_warehouse_offline" disabled="true"/>
          </type>
      </config>
      """
    And I have the feature:
      """
      Feature: Stock indicator

        Scenario: Low stock
          Then the stock indicator of "SKU-1" is "yellow"
      """
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"

  Scenario: DI files apply in the listed order
    Given I have the DI file "features/bootstrap/di/test.xml":
      """
      <?xml version="1.0"?>
      <config xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="urn:magento:framework:ObjectManager/etc/config.xsd">
          <preference for="Acme\Shop\Service\StockSourceInterface" type="Acme\Shop\Test\FakeStockSource"/>
      </config>
      """
    And I have the DI file "features/bootstrap/di/out_of_stock.xml":
      """
      <?xml version="1.0"?>
      <config xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="urn:magento:framework:ObjectManager/etc/config.xsd">
          <type name="Acme\Shop\Test\FakeStockSource">
              <arguments>
                  <argument name="quantity" xsi:type="number">0</argument>
              </arguments>
          </type>
      </config>
      """
    And I have the feature:
      """
      Feature: Stock indicator

        Scenario: No stock
          Then the stock indicator of "SKU-1" is "red"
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
                  'magento' => ['di' => ['features/bootstrap/di/test.xml', 'features/bootstrap/di/out_of_stock.xml']],
              ]))
      );
      """
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"

  Scenario: DI files on top of the frontend area
    Given the "Acme_Shop" module has the DI configuration for the "frontend" area:
      """
      <?xml version="1.0"?>
      <config xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="urn:magento:framework:ObjectManager/etc/config.xsd">
          <type name="Acme\Shop\Service\StockIndicator">
              <arguments>
                  <argument name="lowStockLimit" xsi:type="number">3</argument>
              </arguments>
          </type>
      </config>
      """
    And I have the DI file "features/bootstrap/di/test.xml":
      """
      <?xml version="1.0"?>
      <config xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="urn:magento:framework:ObjectManager/etc/config.xsd">
          <preference for="Acme\Shop\Service\StockSourceInterface" type="Acme\Shop\Test\FakeStockSource"/>
      </config>
      """
    And I have the feature:
      """
      Feature: Stock indicator

        Scenario: Enough stock above the frontend limit
          Then the stock indicator of "SKU-1" is "green"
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
                  'magento' => ['area' => 'frontend', 'di' => ['features/bootstrap/di/test.xml']],
              ]))
      );
      """
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"

  Scenario: Changes to a DI file apply on the next run, without clearing Magento's cache
    Given I have the DI file "features/bootstrap/di/test.xml":
      """
      <?xml version="1.0"?>
      <config xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="urn:magento:framework:ObjectManager/etc/config.xsd">
          <preference for="Acme\Shop\Service\StockSourceInterface" type="Acme\Shop\Test\FakeStockSource"/>
      </config>
      """
    And I have the feature:
      """
      Feature: Stock indicator

        Scenario: Low stock
          Then the stock indicator of "SKU-1" is "yellow"
      """
    And I run Behat
    And it should pass with "1 scenario (1 passed)"
    And I have the DI file "features/bootstrap/di/test.xml":
      """
      <?xml version="1.0"?>
      <config xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="urn:magento:framework:ObjectManager/etc/config.xsd">
          <preference for="Acme\Shop\Service\StockSourceInterface" type="Acme\Shop\Test\FakeStockSource"/>
          <type name="Acme\Shop\Test\FakeStockSource">
              <arguments>
                  <argument name="quantity" xsi:type="number">0</argument>
              </arguments>
          </type>
      </config>
      """
    And I have the feature:
      """
      Feature: Stock indicator

        Scenario: No stock
          Then the stock indicator of "SKU-1" is "red"
      """
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"

  Scenario: A DI file that does not exist
    Given I have the feature:
      """
      Feature: Stock indicator

        Scenario: Low stock
          Then the stock indicator of "SKU-1" is "yellow"
      """
    When I run Behat
    Then it should fail with "/features/bootstrap/di/test.xml does not exist."

  Scenario: The context sets up the test double the code under test uses
    Given I have the test class "Acme\Shop\Test\ConfigurableStockSource":
      """
      <?php

      namespace Acme\Shop\Test;

      use Acme\Shop\Service\StockSourceInterface;

      class ConfigurableStockSource implements StockSourceInterface
      {
          /** @var array<string, int> */
          private array $quantities = [];

          public function setQuantity(string $sku, int $quantity): void
          {
              $this->quantities[$sku] = $quantity;
          }

          public function quantity(string $sku): int
          {
              return $this->quantities[$sku] ?? 0;
          }
      }
      """
    And I have the DI file "features/bootstrap/di/test.xml":
      """
      <?xml version="1.0"?>
      <config xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="urn:magento:framework:ObjectManager/etc/config.xsd">
          <preference for="Acme\Shop\Service\StockSourceInterface" type="Acme\Shop\Test\ConfigurableStockSource"/>
      </config>
      """
    And I have the context:
      """
      <?php

      use Acme\Shop\Service\StockIndicator;
      use Acme\Shop\Test\ConfigurableStockSource;
      use Behat\Behat\Context\Context;
      use Behat\Step\Given;
      use Behat\Step\Then;

      class FeatureContext implements Context
      {
          public function __construct(private readonly StockIndicator $stockIndicator)
          {
          }

          #[Given('the warehouse has :quantity of :sku')]
          public function theWarehouseHas(int $quantity, string $sku, ConfigurableStockSource $stockSource): void
          {
              $stockSource->setQuantity($sku, $quantity);
          }

          #[Then('the stock indicator of :sku is :indicator')]
          public function theStockIndicatorIs(string $sku, string $indicator): void
          {
              if ($this->stockIndicator->indicator($sku) !== $indicator) {
                  throw new RuntimeException('The stock indicator is ' . $this->stockIndicator->indicator($sku));
              }
          }
      }
      """
    And I have the feature:
      """
      Feature: Stock indicator

        Scenario: Plenty of stock
          Given the warehouse has 50 of "SKU-1"
          Then the stock indicator of "SKU-1" is "green"

        Scenario: The next scenario starts with an empty warehouse
          Then the stock indicator of "SKU-1" is "red"
      """
    When I run Behat
    Then it should pass with "2 scenarios (2 passed)"
