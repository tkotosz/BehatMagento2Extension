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
      use Behat\Step\When;
      use Magento\Framework\App\State;
      use Magento\Framework\Exception\LocalizedException;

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

          #[Then('no area is set')]
          public function noAreaIsSet(State $state): void
          {
              try {
                  throw new RuntimeException('The area is ' . $state->getAreaCode());
              } catch (LocalizedException) {
                  // Magento: "Area code is not set"
              }
          }

          #[Then('Magento uses its default cache, not the one of app\\/etc\\/env.php')]
          public function magentoUsesItsDefaultCache(\Magento\Framework\App\DeploymentConfig $deploymentConfig): void
          {
              $backend = $deploymentConfig->get('cache/frontend/default/backend');
              if ($backend !== null) {
                  throw new RuntimeException('Magento uses the cache backend ' . $backend);
              }
          }

          #[When('the code under test sets the area to :area')]
          public function theCodeUnderTestSetsTheArea(string $area, State $state): void
          {
              $state->setAreaCode($area);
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
                  'magento' => [],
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
                      'magento' => [],
                  ]))->withFilter(new TagFilter('@global'))
              )
              ->withSuite(
                  (new Suite('frontend', [
                      'contexts' => ['FeatureContext'],
                      'magento' => ['area' => 'frontend'],
                  ]))->withFilter(new TagFilter('@frontend'))
              )
      );
      """
    When I run Behat
    Then it should pass with "2 scenarios (2 passed)"

  Scenario: No area, like bin/magento, so the code under test can set it
    Given I have the feature:
      """
      Feature: Greeting

        Scenario: Greeting
          Then no area is set
          When the code under test sets the area to "adminhtml"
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
                  'magento' => ['area' => 'none'],
              ]))
      );
      """
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"

  Scenario: With an area, the code under test cannot set it again
    Given I have the feature:
      """
      Feature: Greeting

        Scenario: Greeting
          When the code under test sets the area to "adminhtml"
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
    Then it should fail with "Area code is already set"

  Scenario: Changes to a module's di.xml apply on the next run, without clearing any cache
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
                  'magento' => [],
              ]))
      );
      """
    And I run Behat
    And it should pass with "1 scenario (1 passed)"
    And the "Acme_Shop" module has the DI configuration:
      """
      <?xml version="1.0"?>
      <config xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="urn:magento:framework:ObjectManager/etc/config.xsd">
          <preference for="Acme\Shop\Service\GreeterInterface" type="Acme\Shop\Service\FrontendGreeter"/>
      </config>
      """
    And I have the feature:
      """
      Feature: Greeting

        Scenario: Greeting
          Then the greeting is "frontend" in the "global" area
      """
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"

  Scenario: After Composer installed packages, the application's regeneration flag stays
    # Composer leaves var/.regenerate for the application, which clears its generated folders when it starts next
    Given Composer asked the Magento project to make its generated classes again
    And I have the feature:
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
                  'magento' => [],
              ]))
      );
      """
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"
    And the Magento project still has its var/.regenerate flag

  Scenario: Magento's caches stay apart from the application's, even when it keeps them in Redis
    Given the Magento project has the app/etc/env.php:
      """
      <?php

      return [
          'cache' => [
              'frontend' => [
                  'default' => [
                      'backend' => 'Magento\\Framework\\Cache\\Backend\\Redis',
                      'backend_options' => ['server' => 'redis.invalid', 'port' => '6379', 'connect_retries' => 1],
                  ],
              ],
          ],
          'cache_types' => ['config' => 1, 'compiled_config' => 1, 'reflection' => 1],
      ];
      """
    And I have the feature:
      """
      Feature: Greeting

        Scenario: Greeting
          Then the greeting is "global" in the "global" area
          And Magento uses its default cache, not the one of app/etc/env.php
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
    Then it should pass with "1 scenario (1 passed)"
    And nothing was written to the generated and var folders of the Magento project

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
                  'magento' => ['area' => 'storefront'],
              ]))
      );
      """
    When I run Behat
    Then it should fail with 'The Magento area "storefront" does not exist. The areas of this project are: global, '
    And I should see the message "(or none for no area)."

  Scenario: isSecureArea set in a hook lets Magento delete protected models, in that scenario only
    Given I have the context file "AdminContext.php":
      """
      <?php

      use Behat\Behat\Context\Context;
      use Behat\Hook\BeforeScenario;
      use Magento\Framework\Registry;

      class AdminContext implements Context
      {
          public function __construct(private readonly Registry $registry)
          {
          }

          #[BeforeScenario('@secure')]
          public function allowDeleting(): void
          {
              $this->registry->register('isSecureArea', true);
          }
      }
      """
    And I have the context:
      """
      <?php

      use Behat\Behat\Context\Context;
      use Behat\Step\Then;
      use Magento\Framework\Model\ActionValidator\RemoveAction;
      use Magento\Store\Model\Store;

      class FeatureContext implements Context
      {
          #[Then('Magento :allows deleting a store')]
          public function magentoAllowsDeletingAStore(string $allows, RemoveAction $removeAction): void
          {
              // Magento's check only looks at the class of the model: a store without its dependencies will do
              $store = (new ReflectionClass(Store::class))->newInstanceWithoutConstructor();
              $allowed = $removeAction->isAllowed($store);

              if ($allowed !== ($allows === 'allows')) {
                  throw new RuntimeException('Deleting a store is ' . ($allowed ? 'allowed' : 'forbidden'));
              }
          }
      }
      """
    And I have the feature:
      """
      Feature: Deleting

        @secure
        Scenario: In a secure area
          Then Magento "allows" deleting a store

        Scenario: Not in a secure area
          Then Magento "forbids" deleting a store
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
                  'contexts' => ['AdminContext', 'FeatureContext'],
                  'magento' => [],
              ]))
      );
      """
    When I run Behat
    Then it should pass with "2 scenarios (2 passed)"

  Scenario: In the adminhtml area Magento allows deleting protected models anyway
    Given I have the context:
      """
      <?php

      use Behat\Behat\Context\Context;
      use Behat\Step\Then;
      use Magento\Framework\Model\ActionValidator\RemoveAction;
      use Magento\Store\Model\Store;

      class FeatureContext implements Context
      {
          #[Then('Magento allows deleting a store')]
          public function magentoAllowsDeletingAStore(RemoveAction $removeAction): void
          {
              $store = (new ReflectionClass(Store::class))->newInstanceWithoutConstructor();

              if (!$removeAction->isAllowed($store)) {
                  throw new RuntimeException('Deleting a store is forbidden');
              }
          }
      }
      """
    And I have the feature:
      """
      Feature: Deleting

        Scenario: In the admin area
          Then Magento allows deleting a store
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
                  'magento' => ['area' => 'adminhtml'],
              ]))
      );
      """
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"
