Feature: Configuring the extension
  In order to use the extension in my project
  As a developer
  I want clear errors when the configuration is wrong

  Background:
    Given I have the feature:
      """
      Feature: Something

        Scenario: Something
          Then it works
      """
    And I have the context:
      """
      <?php

      use Behat\Behat\Context\Context;
      use Behat\Step\Then;
      use Magento\Framework\App\State;

      class FeatureContext implements Context
      {
          #[Then('it works')]
          public function itWorks(): void
          {
          }

          #[Then('Magento runs in the :area area')]
          public function magentoRunsInTheArea(string $area, State $state): void
          {
              if ($state->getAreaCode() !== $area) {
                  throw new RuntimeException('Magento runs in the ' . $state->getAreaCode() . ' area');
              }
          }
      }
      """

  Scenario: The bootstrap file is in a different place
    Given I have the feature:
      """
      Feature: Something

        Scenario: Something
          Then Magento runs in the "global" area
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
              ->withExtension(new Extension(Magento2Extension::class, ['bootstrap' => '%paths.base%/app/../app/bootstrap.php']))
              ->withSuite(new Suite('default', [
                  'contexts' => ['FeatureContext'],
                  'magento' => [],
              ]))
      );
      """
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"

  Scenario: The cache folder is in a different place
    Given the Magento module "Magento_Store" is enabled
    And I have the feature:
      """
      Feature: Something

        Scenario: Something
          Then Magento runs in the "global" area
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
              ->withExtension(new Extension(Magento2Extension::class, ['cache_dir' => 'behat-cache']))
              ->withSuite(new Suite('default', [
                  'contexts' => ['FeatureContext'],
                  'magento' => [],
              ]))
      );
      """
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"
    And Magento wrote its cache into the cache folder "behat-cache"
    And nothing was written to the generated and var folders of the Magento project

  Scenario: Only the cache folder's own old folders are removed
    # the cache folder of a project has a folder per DI fingerprint, and the folders of earlier fingerprints are removed:
    # never anything else in it, and never through a symlink
    Given the Magento module "Magento_Store" is enabled
    And the cache folder "behat-cache" has an old fingerprint folder, another folder, and a symlink to a folder outside it
    And I have the feature:
      """
      Feature: Something

        Scenario: Something
          Then Magento runs in the "global" area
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
              ->withExtension(new Extension(Magento2Extension::class, ['cache_dir' => 'behat-cache']))
              ->withSuite(new Suite('default', [
                  'contexts' => ['FeatureContext'],
                  'magento' => [],
              ]))
      );
      """
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"
    And only the old fingerprint folder was removed from the cache folder "behat-cache"

  Scenario: The bootstrap file does not exist
    Given I have the configuration:
      """
      <?php

      use Behat\Config\Config;
      use Behat\Config\Extension;
      use Behat\Config\Profile;
      use Behat\Config\Suite;
      use Bex\Behat\Magento2Extension\ServiceContainer\Magento2Extension;

      return (new Config())->withProfile(
          (new Profile('default'))
              ->withExtension(new Extension(Magento2Extension::class, ['bootstrap' => 'magento/app/bootstrap.php']))
              ->withSuite(new Suite('default', [
                  'contexts' => ['FeatureContext'],
                  'magento' => [],
              ]))
      );
      """
    When I run Behat
    Then it should fail with "Magento's bootstrap file was not found at"
    And I should see the message "magento/app/bootstrap.php. Set its path in the bootstrap option of the extension."

  Scenario: A suite that does not use Magento doesn't start it
    Given I have the configuration:
      """
      <?php

      use Behat\Config\Config;
      use Behat\Config\Extension;
      use Behat\Config\Profile;
      use Behat\Config\Suite;
      use Bex\Behat\Magento2Extension\ServiceContainer\Magento2Extension;

      return (new Config())->withProfile(
          (new Profile('default'))
              ->withExtension(new Extension(Magento2Extension::class, ['bootstrap' => 'no/magento/here.php']))
              ->withSuite((new Suite('default'))->withContexts('FeatureContext'))
      );
      """
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"

  Scenario: A suite that uses Magento cannot have its own service container
    Given I have the configuration:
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
                  'services' => ['SomeHelper' => null],
                  'magento' => ['area' => 'frontend'],
              ]))
      );
      """
    When I run Behat
    Then it should fail with 'The "default" suite uses Magento (it has a "magento" setting), so its services come from Magento: remove its "services" setting.'

  Scenario Outline: Invalid Magento settings
    Given I have the configuration:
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
                  'magento' => <settings>,
              ]))
      );
      """
    When I run Behat
    Then it should fail with 'Invalid "magento" setting in the "default" suite: '
    And I should see the message "<problem>."

    Examples:
      | settings                       | problem                                                                       |
      | 'frontend'                     | it must be an array, like ['area' => 'frontend', 'di' => ['features/bootstrap/di.xml']] |
      | ['areas' => ['frontend']]      | unknown keys areas (allowed: area, di)                            |
      | ['area' => '']                 | area must be the code of a Magento area, like global, frontend or adminhtml, or none |
      | ['di' => 'di.xml']             | di must be a list of di.xml files, like ['features/bootstrap/di.xml']         |
      | ['di' => [['x']]]              | di must only contain paths of di.xml files, like 'features/bootstrap/di.xml'  |

  Scenario: Without app/etc/env.php, Magento's caches are on
    # without env.php all of Magento's cache types are off, which would make every scenario read the whole DI
    # configuration again: the extension turns them on, without writing an env.php
    Given the Magento module "Magento_Store" is enabled
    And the Magento project has no app/etc/env.php
    And I have the feature:
      """
      Feature: Something

        Scenario: Something
          Then Magento runs in the "global" area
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
              ->withExtension(new Extension(Magento2Extension::class, ['cache_dir' => 'behat-cache']))
              ->withSuite(new Suite('default', [
                  'contexts' => ['FeatureContext'],
                  'magento' => [],
              ]))
      );
      """
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"
    And Magento wrote its cache into the cache folder "behat-cache"
    And nothing was written to the generated and var folders of the Magento project

  Scenario: A warning when app/etc/env.php turns off the caches of the DI configuration
    Given the Magento module "Magento_Store" is enabled
    And the Magento project has the app/etc/env.php:
      """
      <?php

      return ['cache_types' => ['config' => 1, 'reflection' => 0]];
      """
    And I have the feature:
      """
      Feature: Something

        Scenario: Something
          Then Magento runs in the "global" area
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
              ->withExtension(new Extension(Magento2Extension::class, ['cache_dir' => 'behat-cache']))
              ->withSuite(new Suite('default', [
                  'contexts' => ['FeatureContext'],
                  'magento' => [],
              ]))
      );
      """
    When I run Behat
    Then it should pass with "1 scenario (1 passed)"
    And I should see the message "Warning: these Magento cache types are off in app/etc/env.php: reflection, compiled_config."
