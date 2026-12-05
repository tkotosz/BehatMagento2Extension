@mink
Feature: Page objects
  In order to keep my scenarios readable
  As a developer
  I want to use the page objects of friends-of-behat/page-object-extension, with Mink and Magento services

  Scenario: Page and element objects through a base class of the project
    Given I have a Magento module called "Acme_Shop"
    And I have the test class "Acme\Test\ShopPage":
      """
      <?php

      namespace Acme\Test;

      use Behat\Mink\Session;
      use Bex\Behat\Magento2Extension\Mink\MinkParameters;
      use FriendsOfBehat\PageObjectExtension\Page\Page;

      abstract class ShopPage extends Page
      {
          public function __construct(Session $session, MinkParameters $minkParameters)
          {
              parent::__construct($session, $minkParameters);
          }
      }
      """
    And I have the test class "Acme\Test\ShopElement":
      """
      <?php

      namespace Acme\Test;

      use Behat\Mink\Session;
      use Bex\Behat\Magento2Extension\Mink\MinkParameters;
      use FriendsOfBehat\PageObjectExtension\Element\Element;

      abstract class ShopElement extends Element
      {
          public function __construct(Session $session, MinkParameters $minkParameters)
          {
              parent::__construct($session, $minkParameters);
          }
      }
      """
    And I have the test class "Acme\Test\ProductPage":
      """
      <?php

      namespace Acme\Test;

      class ProductPage extends ShopPage
      {
          public function url(string $sku): string
          {
              return $this->getUrl(['sku' => $sku]);
          }

          public function driver(): object
          {
              return $this->getDriver();
          }

          protected function getUrl(array $urlParameters = []): string
          {
              return $this->getParameter('base_url') . '/catalog/product/' . $urlParameters['sku'];
          }
      }
      """
    And I have the test class "Acme\Test\PriceElement":
      """
      <?php

      namespace Acme\Test;

      class PriceElement extends ShopElement
      {
          public function baseUrl(): string
          {
              return $this->getParameter('base_url');
          }
      }
      """
    And I have the context:
      """
      <?php

      use Acme\Test\PriceElement;
      use Acme\Test\ProductPage;
      use Behat\Behat\Context\Context;
      use Behat\Mink\Mink;
      use Behat\Step\Then;

      class FeatureContext implements Context
      {
          public function __construct(private readonly Mink $mink, private readonly ProductPage $productPage)
          {
          }

          #[Then('the product page of :sku is at :url')]
          public function theProductPageIsAt(string $sku, string $url): void
          {
              if ($this->productPage->url($sku) !== $url) {
                  throw new RuntimeException('The product page is at ' . $this->productPage->url($sku));
              }
          }

          #[Then('the product page uses the :name session')]
          public function theProductPageUsesTheSession(string $name): void
          {
              if ($this->productPage->driver() !== $this->mink->getSession($name)->getDriver()) {
                  throw new RuntimeException('The product page does not use the ' . $name . ' session');
              }
          }

          #[Then('the price element knows the base URL :url')]
          public function thePriceElementKnowsTheBaseUrl(string $url, PriceElement $priceElement): void
          {
              if ($priceElement->baseUrl() !== $url) {
                  throw new RuntimeException('The base URL is ' . $priceElement->baseUrl());
              }
          }
      }
      """
    And I have the feature:
      """
      Feature: Product page

        Scenario: Product page
          Then the product page of "SKU-1" is at "http://shop.test/catalog/product/SKU-1"
          And the product page uses the "default" session
          And the price element knows the base URL "http://shop.test"

        @mink:other
        Scenario: Product page in another session
          Then the product page uses the "other" session
      """
    And I have the configuration:
      """
      <?php

      use Behat\Config\Config;
      use Behat\Config\Extension;
      use Behat\Config\Profile;
      use Behat\Config\Suite;
      use Behat\MinkExtension\ServiceContainer\MinkExtension;
      use Bex\Behat\Magento2Extension\ServiceContainer\Magento2Extension;

      return (new Config())->withProfile(
          (new Profile('default'))
              ->withExtension(new Extension(MinkExtension::class, [
                  'base_url' => 'http://shop.test',
                  'sessions' => ['default' => ['browserkit_http' => []], 'other' => ['browserkit_http' => []]],
              ]))
              ->withExtension(new Extension(Magento2Extension::class))
              ->withSuite(new Suite('default', [
                  'contexts' => ['FeatureContext'],
                  'magento' => [],
              ]))
      );
      """
    When I run Behat
    Then it should pass with "2 scenarios (2 passed)"

  Scenario: Page and element objects through the suite's DI file, without a base class
    Given I have a Magento module called "Acme_Shop"
    And I have the test class "Acme\Test\ProductPage":
      """
      <?php

      namespace Acme\Test;

      use FriendsOfBehat\PageObjectExtension\Page\Page;

      class ProductPage extends Page
      {
          public function url(string $sku): string
          {
              return $this->getUrl(['sku' => $sku]);
          }

          public function driver(): object
          {
              return $this->getDriver();
          }

          protected function getUrl(array $urlParameters = []): string
          {
              return $this->getParameter('base_url') . '/catalog/product/' . $urlParameters['sku'];
          }
      }
      """
    And I have the test class "Acme\Test\PriceElement":
      """
      <?php

      namespace Acme\Test;

      use FriendsOfBehat\PageObjectExtension\Element\Element;

      class PriceElement extends Element
      {
          public function baseUrl(): string
          {
              return $this->getParameter('base_url');
          }
      }
      """
    And I have the DI file "features/bootstrap/di/test.xml":
      """
      <?xml version="1.0"?>
      <config xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="urn:magento:framework:ObjectManager/etc/config.xsd">
          <type name="FriendsOfBehat\PageObjectExtension\Page\Page">
              <arguments>
                  <argument name="minkParameters" xsi:type="init_parameter">Bex\Behat\Magento2Extension\Mink\MinkParameters::INIT_PARAMETER</argument>
              </arguments>
          </type>
          <type name="FriendsOfBehat\PageObjectExtension\Element\Element">
              <arguments>
                  <argument name="minkParameters" xsi:type="init_parameter">Bex\Behat\Magento2Extension\Mink\MinkParameters::INIT_PARAMETER</argument>
              </arguments>
          </type>
      </config>
      """
    And I have the context:
      """
      <?php

      use Acme\Test\PriceElement;
      use Acme\Test\ProductPage;
      use Behat\Behat\Context\Context;
      use Behat\Mink\Mink;
      use Behat\Step\Then;

      class FeatureContext implements Context
      {
          public function __construct(private readonly Mink $mink, private readonly ProductPage $productPage)
          {
          }

          #[Then('the product page of :sku is at :url')]
          public function theProductPageIsAt(string $sku, string $url): void
          {
              if ($this->productPage->url($sku) !== $url) {
                  throw new RuntimeException('The product page is at ' . $this->productPage->url($sku));
              }
          }

          #[Then('the product page uses the :name session')]
          public function theProductPageUsesTheSession(string $name): void
          {
              if ($this->productPage->driver() !== $this->mink->getSession($name)->getDriver()) {
                  throw new RuntimeException('The product page does not use the ' . $name . ' session');
              }
          }

          #[Then('the price element knows the base URL :url')]
          public function thePriceElementKnowsTheBaseUrl(string $url, PriceElement $priceElement): void
          {
              if ($priceElement->baseUrl() !== $url) {
                  throw new RuntimeException('The base URL is ' . $priceElement->baseUrl());
              }
          }
      }
      """
    And I have the feature:
      """
      Feature: Product page

        Scenario: Product page
          Then the product page of "SKU-1" is at "http://shop.test/catalog/product/SKU-1"
          And the product page uses the "default" session
          And the price element knows the base URL "http://shop.test"

        @mink:other
        Scenario: Product page in another session
          Then the product page uses the "other" session
      """
    And I have the configuration:
      """
      <?php

      use Behat\Config\Config;
      use Behat\Config\Extension;
      use Behat\Config\Profile;
      use Behat\Config\Suite;
      use Behat\MinkExtension\ServiceContainer\MinkExtension;
      use Bex\Behat\Magento2Extension\ServiceContainer\Magento2Extension;

      return (new Config())->withProfile(
          (new Profile('default'))
              ->withExtension(new Extension(MinkExtension::class, [
                  'base_url' => 'http://shop.test',
                  'sessions' => ['default' => ['browserkit_http' => []], 'other' => ['browserkit_http' => []]],
              ]))
              ->withExtension(new Extension(Magento2Extension::class))
              ->withSuite(new Suite('default', [
                  'contexts' => ['FeatureContext'],
                  'magento' => ['di' => ['features/bootstrap/di/test.xml']],
              ]))
      );
      """
    When I run Behat
    Then it should pass with "2 scenarios (2 passed)"
