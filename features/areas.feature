Feature: Running a suite in a Magento area
  In order to test code that behaves differently per Magento area
  As a developer
  I want to choose the area of a suite, so its di.xml applies on top of the global one

  Background:
    Given I have a Magento module called "Acme_Shop"
    And the Magento module "Magento_Store" is enabled
    And the Magento module "Magento_Backend" is enabled
    And I have the interface "Acme\Shop\Service\GreeterInterface":
      """
      <?php

      namespace Acme\Shop\Service;

      interface GreeterInterface
      {
          public function greet(): string;
      }
      """
    And I have the class "Acme\Shop\Service\GlobalGreeter":
      """
      <?php

      namespace Acme\Shop\Service;

      class GlobalGreeter implements GreeterInterface
      {
          public function greet(): string
          {
              return 'global';
          }
      }
      """
    And I have the class "Acme\Shop\Service\FrontendGreeter":
      """
      <?php

      namespace Acme\Shop\Service;

      class FrontendGreeter implements GreeterInterface
      {
          public function greet(): string
          {
              return 'frontend';
          }
      }
      """
    And the "Acme_Shop" module has the DI configuration:
      """
      <?xml version="1.0"?>
      <config xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="urn:magento:framework:ObjectManager/etc/config.xsd">
          <preference for="Acme\Shop\Service\GreeterInterface" type="Acme\Shop\Service\GlobalGreeter"/>
      </config>
      """
    And the "Acme_Shop" module has the DI configuration for the "frontend" area:
      """
      <?xml version="1.0"?>
      <config xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="urn:magento:framework:ObjectManager/etc/config.xsd">
          <preference for="Acme\Shop\Service\GreeterInterface" type="Acme\Shop\Service\FrontendGreeter"/>
      </config>
      """
    And I have the context:
      """
      <?php

      use Acme\Shop\Service\GreeterInterface;
      use Behat\Behat\Context\Context;
      use Behat\Step\Then;
      use Magento\Framework\App\State;

      class FeatureContext implements Context
      {
          #[Then('the greeting is :greeting in the :area area')]
          public function theGreetingIs(string $greeting, string $area, GreeterInterface $greeter, State $state): void
          {
              if ($greeter->greet() !== $greeting) {
                  throw new RuntimeException('The greeting is ' . $greeter->greet());
              }

              if ($state->getAreaCode() !== $area) {
                  throw new RuntimeException('The area is ' . $state->getAreaCode());
              }
          }
      }
      """

  Scenario: The global area by default
    Given I have the feature:
      """
      Feature: Greeting

        Scenario: Greeting
          Then the greeting is "global" in the "global" area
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
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"

  Scenario: The DI configuration of the area applies on top of the global one
    Given I have the feature:
      """
      Feature: Greeting

        Scenario: Greeting
          Then the greeting is "frontend" in the "frontend" area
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
                  'magento' => ['area' => 'frontend'],
              ]))
      );
      """
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"

  Scenario: An area without its own DI configuration uses the global one
    Given I have the feature:
      """
      Feature: Greeting

        Scenario: Greeting
          Then the greeting is "global" in the "adminhtml" area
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
                  'magento' => ['area' => 'adminhtml'],
              ]))
      );
      """
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"

  Scenario: Suites in different areas
    Given I have the feature:
      """
      Feature: Greeting

        @global
        Scenario: Greeting in the global area
          Then the greeting is "global" in the "global" area

        @frontend
        Scenario: Greeting in the frontend area
          Then the greeting is "frontend" in the "frontend" area
      """
    And I have the configuration:
      """
      <?php

      use Behat\Config\Config;
      use Behat\Config\Extension;
      use Behat\Config\Filter\TagFilter;
      use Behat\Config\Profile;
      use Behat\Config\Suite;
      use Bex\Behat\Magento2Extension\ServiceContainer\Magento2Extension;

      return (new Config())->withProfile(
          (new Profile('default'))
              ->withExtension(new Extension(Magento2Extension::class))
              ->withSuite(
                  (new Suite('global', [
                      'contexts' => ['FeatureContext'],
                      'services' => '@bex_magento2.service_container',
                      'autowire' => true,
                  ]))->withFilter(new TagFilter('@global'))
              )
              ->withSuite(
                  (new Suite('frontend', [
                      'contexts' => ['FeatureContext'],
                      'services' => '@bex_magento2.service_container',
                      'autowire' => true,
                      'magento' => ['area' => 'frontend'],
                  ]))->withFilter(new TagFilter('@frontend'))
              )
      );
      """
    When I run Behat
    Then it should pass with "2 scenarios (2 passed)"

  Scenario: An area that does not exist
    Given I have the feature:
      """
      Feature: Greeting

        Scenario: Greeting
          Then the greeting is "global" in the "storefront" area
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
                  'magento' => ['area' => 'storefront'],
              ]))
      );
      """
    When I run Behat
    Then it should fail with 'The Magento area "storefront" does not exist. The areas of this project are: global, '
