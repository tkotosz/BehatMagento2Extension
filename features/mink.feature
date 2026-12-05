@mink
Feature: Mink
  In order to test my Magento shop through Mink
  As a developer
  I want my contexts, steps and helper classes to get Behat's Mink and the scenario's Mink session

  Background:
    Given I have a Magento module called "Acme_Shop"
    And I have the test class "Acme\Test\BrowserHelper":
      """
      <?php

      namespace Acme\Test;

      use Behat\Mink\Mink;
      use Behat\Mink\Session;

      class BrowserHelper
      {
          public function __construct(public readonly Mink $mink, public readonly Session $session)
          {
          }
      }
      """
    And I have the context:
      """
      <?php

      use Acme\Test\BrowserHelper;
      use Behat\Behat\Context\Context;
      use Behat\Mink\Mink;
      use Behat\Mink\Session;
      use Behat\MinkExtension\Context\MinkAwareContext;
      use Behat\Step\Then;

      class FeatureContext implements Context, MinkAwareContext
      {
          private Mink $minkOfBehat;

          public function __construct(private readonly Mink $mink, private readonly BrowserHelper $helper)
          {
          }

          public function setMink(Mink $mink): void
          {
              $this->minkOfBehat = $mink;
          }

          public function setMinkParameters(array $parameters): void
          {
          }

          #[Then('the context and the helper get Behat\'s Mink')]
          public function theContextAndTheHelperGetBehatsMink(): void
          {
              if ($this->mink !== $this->minkOfBehat || $this->helper->mink !== $this->minkOfBehat) {
                  throw new RuntimeException('Not the Mink of Behat');
              }
          }

          #[Then('the helper and the step get the :name session')]
          public function theHelperAndTheStepGetTheSession(string $name, Session $session): void
          {
              $expected = $this->minkOfBehat->getSession($name)->getDriver();

              if ($this->helper->session->getDriver() !== $expected || $session->getDriver() !== $expected) {
                  throw new RuntimeException('Not the ' . $name . ' session');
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

  Scenario: Mink and the scenario's default session, also when a scenario uses another session
    Given I have the feature:
      """
      Feature: Browsing

        Scenario: Default session
          Then the context and the helper get Behat's Mink
          And the helper and the step get the "default" session

        @mink:other
        Scenario: Another session
          Then the context and the helper get Behat's Mink
          And the helper and the step get the "other" session

        Scenario: Default session again
          Then the helper and the step get the "default" session
      """
    When I run Behat
    Then it should pass with "3 scenarios (3 passed)"

  Scenario: Mink's parameters
    Given I have the test class "Acme\Test\ShopUrls":
      """
      <?php

      namespace Acme\Test;

      use Bex\Behat\Magento2Extension\Mink\MinkParameters;

      class ShopUrls
      {
          public function __construct(private readonly MinkParameters $minkParameters)
          {
          }

          public function cart(): string
          {
              return $this->minkParameters['base_url'] . '/checkout/cart';
          }
      }
      """
    And I have the context:
      """
      <?php

      use Acme\Test\ShopUrls;
      use Behat\Behat\Context\Context;
      use Behat\Mink\Mink;
      use Behat\MinkExtension\Context\MinkAwareContext;
      use Behat\Step\Then;
      use Bex\Behat\Magento2Extension\Mink\MinkParameters;

      class FeatureContext implements Context, MinkAwareContext
      {
          private array $parametersOfBehat;

          public function __construct(private readonly MinkParameters $minkParameters, private readonly ShopUrls $urls)
          {
          }

          public function setMink(Mink $mink): void
          {
          }

          public function setMinkParameters(array $parameters): void
          {
              $this->parametersOfBehat = $parameters;
          }

          #[Then('the context and the helper get Mink\'s parameters')]
          public function theContextAndTheHelperGetMinksParameters(): void
          {
              if ($this->minkParameters->toArray() !== $this->parametersOfBehat) {
                  throw new RuntimeException('Not the Mink parameters of Behat');
              }

              if ($this->minkParameters['base_url'] !== 'http://shop.test' || $this->urls->cart() !== 'http://shop.test/checkout/cart') {
                  throw new RuntimeException('Not the configured base_url');
              }
          }
      }
      """
    And I have the feature:
      """
      Feature: Browsing

        Scenario: Parameters
          Then the context and the helper get Mink's parameters
      """
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"

  Scenario: Behat's other objects are left to Behat
    Given I have the context:
      """
      <?php

      use Behat\Behat\Context\Context;
      use Behat\Mink\Driver\BrowserKitDriver;
      use Behat\Step\Then;

      class FeatureContext implements Context
      {
          public function __construct(private readonly BrowserKitDriver $driver)
          {
          }

          #[Then('the context and the helper get Behat\'s Mink')]
          public function theContextAndTheHelperGetBehatsMink(): void
          {
          }
      }
      """
    And I have the feature:
      """
      Feature: Browsing

        Scenario: Default session
          Then the context and the helper get Behat's Mink
      """
    When I run Behat
    Then it should fail with "Behat\Mink\Driver\BrowserKitDriver belongs to Behat or one of its extensions, but none of them has a service of it, so Magento's object manager does not create it."

  Scenario: Without Behat's MinkExtension, there is no Mink
    Given I have the feature:
      """
      Feature: Browsing

        Scenario: Default session
          Then the context and the helper get Behat's Mink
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
    When I run Behat
    Then it should fail with "Behat\Mink\Mink belongs to Behat or one of its extensions, but none of them has a service of it"
