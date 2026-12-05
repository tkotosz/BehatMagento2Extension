Feature: Injecting Magento services into contexts
  In order to test my Magento code with Behat
  As a developer
  I want Magento's object manager to create the services my contexts need

  Background:
    Given I have a Magento module called "Acme_Shop"
    And I have the interface "Acme\Shop\Service\PriceFormatterInterface":
      """
      <?php

      namespace Acme\Shop\Service;

      interface PriceFormatterInterface
      {
          public function format(float $price): string;
      }
      """
    And I have the class "Acme\Shop\Service\PriceFormatter":
      """
      <?php

      namespace Acme\Shop\Service;

      class PriceFormatter implements PriceFormatterInterface
      {
          public function format(float $price): string
          {
              return number_format($price, 2) . ' EUR';
          }
      }
      """
    And the "Acme_Shop" module has the DI configuration:
      """
      <?xml version="1.0"?>
      <config xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="urn:magento:framework:ObjectManager/etc/config.xsd">
          <preference for="Acme\Shop\Service\PriceFormatterInterface" type="Acme\Shop\Service\PriceFormatter"/>
      </config>
      """
    And I have the feature:
      """
      Feature: Prices

        Scenario: Formatting a price
          Then the price 12.5 is shown as "12.50 EUR"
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
                  'magento' => [],
              ]))
      );
      """

  Scenario: Injecting a service into the context constructor
    Given I have the context:
      """
      <?php

      use Acme\Shop\Service\PriceFormatterInterface;
      use Behat\Behat\Context\Context;
      use Behat\Step\Then;

      class FeatureContext implements Context
      {
          public function __construct(private readonly PriceFormatterInterface $priceFormatter)
          {
          }

          #[Then('the price :price is shown as :text')]
          public function thePriceIsShownAs(float $price, string $text): void
          {
              if ($this->priceFormatter->format($price) !== $text) {
                  throw new RuntimeException($this->priceFormatter->format($price));
              }
          }
      }
      """
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"

  Scenario: Injecting a service as a step argument
    Given I have the context:
      """
      <?php

      use Acme\Shop\Service\PriceFormatterInterface;
      use Behat\Behat\Context\Context;
      use Behat\Step\Then;

      class FeatureContext implements Context
      {
          #[Then('the price :price is shown as :text')]
          public function thePriceIsShownAs(float $price, string $text, PriceFormatterInterface $priceFormatter): void
          {
              if ($priceFormatter->format($price) !== $text) {
                  throw new RuntimeException($priceFormatter->format($price));
              }
          }
      }
      """
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"

  Scenario: Injecting a service into a transformation
    Given I have the context:
      """
      <?php

      use Acme\Shop\Service\PriceFormatterInterface;
      use Behat\Behat\Context\Context;
      use Behat\Step\Then;
      use Behat\Transformation\Transform;

      class FeatureContext implements Context
      {
          #[Transform(':text')]
          public function checkedText(string $text, PriceFormatterInterface $priceFormatter): string
          {
              return $priceFormatter->format(12.5) === $text ? $text : 'not formatted by the formatter';
          }

          #[Then('the price :price is shown as :text')]
          public function thePriceIsShownAs(float $price, string $text): void
          {
              if ($text !== '12.50 EUR') {
                  throw new RuntimeException($text);
              }
          }
      }
      """
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"

  Scenario: Listing the services for the context constructor in the configuration, without autowiring
    Given I have the context:
      """
      <?php

      use Acme\Shop\Service\PriceFormatterInterface;
      use Behat\Behat\Context\Context;
      use Behat\Step\Then;

      class FeatureContext implements Context
      {
          public function __construct(private readonly PriceFormatterInterface $priceFormatter)
          {
          }

          #[Then('the price :price is shown as :text')]
          public function thePriceIsShownAs(float $price, string $text): void
          {
              if ($this->priceFormatter->format($price) !== $text) {
                  throw new RuntimeException($this->priceFormatter->format($price));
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
              ->withSuite(
                  (new Suite('default', ['magento' => [], 'autowire' => false]))
                      ->addContext('FeatureContext', ['@Acme\Shop\Service\PriceFormatterInterface'])
              )
      );
      """
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"

  Scenario: Injecting a helper class that is not in the DI configuration
    Given I have the context file "PriceAssertions.php":
      """
      <?php

      use Acme\Shop\Service\PriceFormatterInterface;

      class PriceAssertions
      {
          public function __construct(private readonly PriceFormatterInterface $priceFormatter)
          {
          }

          public function assertShownAs(float $price, string $text): void
          {
              if ($this->priceFormatter->format($price) !== $text) {
                  throw new RuntimeException($this->priceFormatter->format($price));
              }
          }
      }
      """
    And I have the context:
      """
      <?php

      use Behat\Behat\Context\Context;
      use Behat\Step\Then;

      class FeatureContext implements Context
      {
          public function __construct(private readonly PriceAssertions $priceAssertions)
          {
          }

          #[Then('the price :price is shown as :text')]
          public function thePriceIsShownAs(float $price, string $text): void
          {
              $this->priceAssertions->assertShownAs($price, $text);
          }
      }
      """
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"

  Scenario: Injecting a helper class with an HTTP client from a Composer package
    # like the GraphQL client of the docs: Magento creates Guzzle's client, which no DI configuration mentions
    Given the Magento module "Magento_Store" is enabled
    And I have the context file "GraphQlClient.php":
      """
      <?php

      use GuzzleHttp\Client;
      use Magento\Store\Model\StoreManagerInterface;

      class GraphQlClient
      {
          public function __construct(
              public readonly Client $http,
              public readonly StoreManagerInterface $storeManager,
          ) {
          }
      }
      """
    And I have the context:
      """
      <?php

      use Behat\Behat\Context\Context;
      use Behat\Step\Then;
      use GuzzleHttp\Client;
      use Magento\Store\Model\StoreManagerInterface;

      class FeatureContext implements Context
      {
          public function __construct(private readonly GraphQlClient $graphQl)
          {
          }

          #[Then('the GraphQL client is set up')]
          public function theGraphQlClientIsSetUp(): void
          {
              if (!$this->graphQl->http instanceof Client || !$this->graphQl->storeManager instanceof StoreManagerInterface) {
                  throw new RuntimeException('The GraphQL client is not set up');
              }
          }
      }
      """
    And I have the feature:
      """
      Feature: GraphQL client

        Scenario: Client
          Then the GraphQL client is set up
      """
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"

  Scenario: Injecting a factory that Magento generates
    Given I have the context:
      """
      <?php

      use Acme\Shop\Service\PriceFormatterFactory;
      use Behat\Behat\Context\Context;
      use Behat\Step\Then;

      class FeatureContext implements Context
      {
          public function __construct(private readonly PriceFormatterFactory $priceFormatterFactory)
          {
          }

          #[Then('the price :price is shown as :text')]
          public function thePriceIsShownAs(float $price, string $text): void
          {
              $priceFormatter = $this->priceFormatterFactory->create();

              if ($priceFormatter->format($price) !== $text) {
                  throw new RuntimeException($priceFormatter->format($price));
              }
          }
      }
      """
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"
    And nothing was written to the generated and var folders of the Magento project

  Scenario: Injecting an interface that has no implementation configured
    Given I have the interface "Acme\Shop\Service\TaxCalculatorInterface":
      """
      <?php

      namespace Acme\Shop\Service;

      interface TaxCalculatorInterface
      {
      }
      """
    And I have the context:
      """
      <?php

      use Acme\Shop\Service\TaxCalculatorInterface;
      use Behat\Behat\Context\Context;
      use Behat\Step\Then;

      class FeatureContext implements Context
      {
          public function __construct(private readonly TaxCalculatorInterface $taxCalculator)
          {
          }

          #[Then('the price :price is shown as :text')]
          public function thePriceIsShownAs(float $price, string $text): void
          {
          }
      }
      """
    When I run Behat
    Then it should fail with 'Magento could not create "Acme\Shop\Service\TaxCalculatorInterface"'

  Scenario: Without autowiring, context constructors are not filled in
    Given I have the context:
      """
      <?php

      use Acme\Shop\Service\PriceFormatterInterface;
      use Behat\Behat\Context\Context;
      use Behat\Step\Then;

      class FeatureContext implements Context
      {
          public function __construct(private readonly PriceFormatterInterface $priceFormatter)
          {
          }

          #[Then('the price :price is shown as :text')]
          public function thePriceIsShownAs(float $price, string $text): void
          {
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
                  'magento' => [],
                  'autowire' => false,
              ]))
      );
      """
    When I run Behat
    Then it should fail with "Can not find a matching value for an argument `$priceFormatter` of the method `FeatureContext::__construct()`."
